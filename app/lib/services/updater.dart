/// Downloads new versions from the GitHub releases of this repository.
library;

import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import '../data/json.dart';
import '../version.dart';
import 'system.dart';

class UpdateException implements Exception {
  UpdateException(this.message);
  final String message;
  @override
  String toString() => message;
}

class Release {
  const Release({required this.version, required this.notes, required this.url, required this.asset});
  final String version, notes;
  final Uri url;

  /// Null when the release has nothing for this device.
  final Asset? asset;
}

class Asset {
  const Asset(this.name, this.url, this.size, this.sha256);
  final String name, sha256;
  final Uri url;
  final int size;
}

/// Compares `1.2.3` style versions. Positive when [a] is newer.
int compareVersions(String a, String b) {
  List<int> parts(String v) => [for (final p in v.replaceFirst('v', '').split('+').first.split('.')) int.tryParse(p) ?? 0];
  final x = parts(a), y = parts(b);
  for (var i = 0; i < 3; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d;
  }
  return 0;
}

/// The file name CI gives this platform's download.
String assetName(String platform, List<String> abis) => switch (platform) {
      'windows' => 'radar-locked-windows-x64.zip',
      'linux' => 'radar-locked-linux-x64.tar.gz',
      _ => 'radar-locked-android-${abis.firstWhere(
          (a) => const ['arm64-v8a', 'armeabi-v7a', 'x86_64'].contains(a),
          orElse: () => 'arm64-v8a',
        )}.apk',
    };

/// Newest stable `vX.Y.Z` release later than [current], if any.
Release? newestRelease(List<Map<String, dynamic>> releases, String current, String wanted) {
  Release? best;
  for (final r in releases) {
    final tag = asString(r['tag_name']);
    if (asBool(r['draft']) || asBool(r['prerelease']) || !RegExp(r'^v\d+\.\d+\.\d+$').hasMatch(tag)) continue;
    final version = tag.substring(1);
    if (compareVersions(version, best?.version ?? current) <= 0) continue;
    Asset? asset;
    for (final a in asRows(r['assets'])) {
      final url = Uri.tryParse(asString(a['browser_download_url']));
      final digest = asString(a['digest']);
      if (a['name'] == wanted &&
          url != null &&
          url.scheme == 'https' &&
          url.host == 'github.com' &&
          url.path.startsWith('/$repoSlug/') &&
          digest.startsWith('sha256:')) {
        asset = Asset(wanted, url, asInt(a['size']), digest.substring(7));
      }
    }
    best = Release(
        version: version,
        notes: asString(r['body']),
        url: Uri.https('github.com', '/$repoSlug/releases/tag/$tag'),
        asset: asset);
  }
  return best;
}

class Updater {
  Future<Release?> check() async {
    final http.Response response;
    try {
      response = await http.get(Uri.https('api.github.com', '/repos/$repoSlug/releases', {'per_page': '20'}), headers: {
        'Accept': 'application/vnd.github+json'
      }).timeout(const Duration(seconds: 20));
    } catch (_) {
      throw UpdateException('Could not reach GitHub.');
    }
    if (response.statusCode != 200) throw UpdateException('GitHub returned error ${response.statusCode}.');
    final abis = Platform.isAndroid ? await AndroidSystem.abis() : const <String>[];
    return newestRelease(
        asRows(jsonDecode(utf8.decode(response.bodyBytes))), appVersion, assetName(Platform.operatingSystem, abis));
  }

  /// Downloads and verifies the file. [progress] runs from 0 to 1.
  Future<File> download(Asset asset, void Function(double) progress) async {
    final base = Platform.isAndroid ? await AndroidSystem.cacheDir() : Directory.systemTemp;
    final folder = Platform.isAndroid
        ? await Directory('${base.path}/updates').create(recursive: true)
        : await base.createTemp('rl-update');
    final file = File('${folder.path}${Platform.pathSeparator}${asset.name}');
    final client = http.Client();
    try {
      final response = await client.send(http.Request('GET', asset.url)).timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) throw UpdateException('Download failed (${response.statusCode}).');
      final sink = file.openWrite();
      var got = 0;
      try {
        await for (final chunk in response.stream.timeout(const Duration(seconds: 60))) {
          sink.add(chunk);
          got += chunk.length;
          if (asset.size > 0) progress((got / asset.size).clamp(0, 1).toDouble());
        }
      } finally {
        await sink.close();
      }
      final digest = await sha256.bind(file.openRead()).first;
      if ('$digest' != asset.sha256) {
        await file.delete();
        throw UpdateException('The download was damaged. Please try again.');
      }
      return file;
    } on UpdateException {
      rethrow;
    } catch (_) {
      throw UpdateException('The download was interrupted.');
    } finally {
      client.close();
    }
  }

  /// Installs a verified download. On desktop the app closes and reopens.
  /// Returns a message when the user has something left to do.
  Future<String?> install(File file) async {
    if (Platform.isAndroid) {
      return await AndroidSystem.install(file.path)
          ? null
          : 'Allow Radar Locked to install apps, then tap Update again.';
    }
    final exe = Platform.resolvedExecutable;
    final target = File(exe).parent.path;
    try {
      final probe = File('$target${Platform.pathSeparator}.rl-write-test');
      await probe.writeAsString('');
      await probe.delete();
    } on FileSystemException {
      throw UpdateException('This folder is read-only. Download the update from the release page.');
    }
    final work = file.parent.path;
    if (Platform.isWindows) {
      String q(String s) => "'${s.replaceAll("'", "''")}'";
      final script = File('$work\\update.ps1');
      await script.writeAsString('\$ErrorActionPreference = "Stop"\n'
          'Wait-Process -Id $pid -ErrorAction SilentlyContinue\n'
          'Expand-Archive -LiteralPath ${q(file.path)} -DestinationPath ${q('$work\\new')} -Force\n'
          'Copy-Item -Path (Join-Path ${q('$work\\new')} "*") -Destination ${q(target)} -Recurse -Force\n'
          'Start-Process -FilePath ${q(exe)}\n');
      await Process.start('powershell', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', script.path],
          mode: ProcessStartMode.detached);
    } else {
      final script = File('$work/update.sh');
      // Paths are passed as arguments, never pasted into the script.
      await script.writeAsString('set -e\n'
          'while kill -0 "\$1" 2>/dev/null; do sleep 0.5; done\n'
          'mkdir -p "\$3/new"\n'
          'tar -xzf "\$2" -C "\$3/new"\n'
          'cp -a --remove-destination "\$3/new/." "\$4/"\n'
          'exec "\$5"\n');
      await Process.start('sh', [script.path, '$pid', file.path, work, target, exe], mode: ProcessStartMode.detached);
    }
    exit(0);
  }
}

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

class Alert {
  const Alert({required this.id, required this.atMs, required this.title, required this.body, required this.loud});
  final int id, atMs;
  final String title, body;
  final bool loud;
}

/// Android: exact alarms handled by the OS, so they ring with the app closed.
/// Windows and Linux: a one-second wall-clock tick while the app is running.
class Alerts {
  Alerts(this._nowMs);
  final int Function() _nowMs;
  final _plugin = FlutterLocalNotificationsPlugin();
  final _queue = <int, Alert>{};
  Timer? _tick;
  bool ready = false;

  /// File name, without extension, of the loud alarm.
  String sound = 'radar_alarm';

  static const sounds = {
    'radar_alarm': 'Radar ping',
    'sonar_alarm': 'Sonar',
    'siren_alarm': 'Klaxon',
    'chime_alarm': 'Chime',
  };

  Future<void> init() async {
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          linux: LinuxInitializationSettings(defaultActionName: 'Open'),
          windows: WindowsInitializationSettings(
            appName: 'Radar Locked',
            appUserModelId: 'RadarLocked.App',
            guid: 'b7a1f0c4-3e52-4d8a-9c1f-6a2e5d0f7b31',
          ),
        ),
      );
      ready = true;
    } catch (_) {
      ready = false;
    }
    if (!Platform.isAndroid) _tick = Timer.periodic(const Duration(seconds: 1), (_) => _drain());
  }

  Future<void> requestPermissions() async {
    if (!Platform.isAndroid) return;
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    await android?.requestNotificationsPermission();
    await android?.requestExactAlarmsPermission();
    await android?.requestFullScreenIntentPermission();
  }

  NotificationDetails _details(bool loud, {bool preview = false}) => NotificationDetails(
        android: loud
            // Android fixes a channel's sound when it is created: one channel per sound.
            ? AndroidNotificationDetails(
                sound == 'radar_alarm' ? 'rl_loud' : 'rl_loud_$sound',
                'Big loot alarm (${sounds[sound] ?? sound})',
                importance: Importance.max,
                priority: Priority.max,
                sound: RawResourceAndroidNotificationSound(sound),
                audioAttributesUsage: AudioAttributesUsage.alarm,
                category: AndroidNotificationCategory.alarm,
                fullScreenIntent: !preview,
                additionalFlags: preview ? null : Int32List.fromList(<int>[4]), // repeat until dismissed
                timeoutAfter: preview ? 5000 : 60000,
              )
            : const AndroidNotificationDetails('rl_alert', 'Snipe reminders',
                importance: Importance.high, priority: Priority.high),
        linux: const LinuxNotificationDetails(),
        windows: const WindowsNotificationDetails(),
      );

  /// Replace everything scheduled with [alerts].
  Future<void> schedule(List<Alert> alerts) async {
    final due = {
      for (final a in alerts)
        if (a.atMs > _nowMs() + 2000) a.id: a,
    };
    if (!Platform.isAndroid) {
      // Keep alarms that are about to ring and are still wanted.
      final soon = {
        for (final a in alerts)
          if (_queue.containsKey(a.id) && _queue[a.id]!.atMs <= _nowMs() + 2000) a.id: _queue[a.id]!,
      };
      _queue
        ..clear()
        ..addAll(due)
        ..addAll(soon);
      return;
    }
    if (!ready) return;
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if (!due.containsKey(pending.id)) await _plugin.cancel(id: pending.id);
    }
    // The OS alarm runs on the device clock, so convert from network time.
    final skew = DateTime.now().millisecondsSinceEpoch - _nowMs();
    for (final a in due.values) {
      try {
        await _plugin.zonedSchedule(
          id: a.id,
          title: a.title,
          body: a.body,
          scheduledDate: tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, a.atMs + skew),
          notificationDetails: _details(a.loud),
          androidScheduleMode: AndroidScheduleMode.alarmClock,
        );
      } catch (_) {
        // Permission refused; the settings screen offers to ask again.
      }
    }
  }

  Future<void> show(Alert a) async {
    if (ready) {
      await _plugin.show(id: a.id, title: a.title, body: a.body, notificationDetails: _details(a.loud));
    }
    if (a.loud) await _playDesktop();
  }

  /// Play the chosen sound once, from the settings screen.
  Future<void> preview() async {
    if (Platform.isAndroid) {
      await requestPermissions();
      if (ready) {
        await _plugin.show(
            id: 999999999,
            title: 'Radar Locked',
            body: '${sounds[sound]} alarm',
            notificationDetails: _details(true, preview: true));
      }
    } else {
      await _playDesktop();
    }
  }

  void _drain() {
    final now = _nowMs();
    for (final a in _queue.values.where((a) => a.atMs <= now).toList()) {
      _queue.remove(a.id);
      // Skip stale alerts after the computer was asleep.
      if (now - a.atMs < 60000) unawaited(show(a));
    }
  }

  Future<void> _playDesktop() async {
    if (Platform.isAndroid) return;
    try {
      final data = await rootBundle.load('assets/brand/$sound.wav');
      final file = File('${Directory.systemTemp.createTempSync('rl').path}${Platform.pathSeparator}alarm.wav');
      await file.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      if (Platform.isWindows) {
        final path = file.path.replaceAll("'", "''");
        await Process.run(
            'powershell', ['-NoProfile', '-Command', "(New-Object Media.SoundPlayer '$path').PlaySync()"]);
      } else {
        final played = await Process.run('paplay', [file.path]);
        if (played.exitCode != 0) await Process.run('aplay', [file.path]);
      }
      await file.parent.delete(recursive: true);
    } catch (_) {
      // No audio player available: the notification still appears.
    }
  }

  void dispose() => _tick?.cancel();
}

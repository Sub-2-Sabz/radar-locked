import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'data/api.dart';
import 'data/dnr.dart';
import 'data/json.dart';
import 'data/models.dart';
import 'data/scanner.dart';
import 'data/settings.dart';
import 'data/store.dart';
import 'services/alerts.dart';
import 'services/clock.dart';
import 'services/discord.dart';
import 'ui/format.dart';

class AppState extends ChangeNotifier {
  AppState(this.store);
  final Store store;
  final clock = Clock();
  late final alerts = Alerts(clock.nowMs);

  Settings settings = Settings();
  Me? me;
  final _scanner = Scanner();
  int apiUsed = 0;
  int apiLimit = 0;
  List<Target> targets = [];
  final Map<int, Target> watch = {};
  String apiKey = '';
  String webhook = '';
  String localDnr = '';
  bool loading = false;
  bool scannedOnce = false;
  double progress = 0;
  String? error;
  DateTime? updated;
  bool _again = false;
  bool _disposed = false;
  Timer? _auto, _tick;
  final _posted = <String>{};

  DnrList get dnr => DnrList.parse('$localDnr\n${store.text('dnrSynced')}');
  bool get hasKey => apiKey.isNotEmpty;

  Future<void> init() async {
    settings = Settings.fromJson(asMap(store.json('settings')));
    apiKey = await store.secret('apiKey');
    webhook = await store.secret('webhook');
    localDnr = store.text('dnrLocal');
    for (final row in asRows(store.json('watch'))) {
      final t = Target.fromJson(row);
      watch[t.id] = t;
    }
    await alerts.init();
    _auto = Timer.periodic(const Duration(minutes: 10), (_) => refresh());
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => _discordTick());
    await clock.sync();
    await _reschedule();
    if (hasKey) unawaited(refresh());
  }

  Future<void> setKey(String key) async {
    apiKey = key.trim();
    me = null;
    targets = [];
    scannedOnce = false;
    await store.setSecret('apiKey', apiKey);
    _notify();
    if (hasKey) {
      await alerts.requestPermissions();
      await refresh();
    }
  }

  Future<void> saveSettings(Settings next, {String? newWebhook}) async {
    settings = next;
    await store.setJson('settings', next.toJson());
    if (newWebhook != null) {
      webhook = newWebhook.trim();
      await store.setSecret('webhook', webhook);
    }
    _notify();
    await _reschedule();
    await refresh();
  }

  Future<void> saveDnr(String text) async {
    localDnr = text;
    await store.setText('dnrLocal', text);
    _dropBlocked();
    _notify();
    await _reschedule();
    await refresh();
  }

  Future<void> _syncDnr() async {
    final url = Uri.tryParse(settings.dnrUrl.trim());
    if (settings.dnrUrl.trim().isEmpty) {
      await store.setText('dnrSynced', '');
      await store.setText('dnrSyncedFrom', '');
      return;
    }
    final sameSource = store.text('dnrSyncedFrom') == settings.dnrUrl.trim();
    try {
      if (url == null || url.scheme != 'https') throw const FormatException();
      final response = await http.get(url).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) throw const FormatException();
      final body = utf8.decode(response.bodyBytes);
      // A web page (not the raw file) would parse as an empty list.
      if (body.trimLeft().startsWith('<')) throw const FormatException();
      await store.setText('dnrSynced', body);
      await store.setText('dnrSyncedFrom', settings.dnrUrl.trim());
    } catch (_) {
      // A cached copy is fine. With none, fail closed rather than show protected nations.
      if (!sameSource) throw ApiException('Could not load the shared do-not-raid list. Check its link.');
    }
  }

  /// Everything counts as blocked until the current shared list has loaded once.
  bool isBlocked(Target t) {
    final url = settings.dnrUrl.trim();
    if (url.isNotEmpty && store.text('dnrSyncedFrom') != url) return true;
    return dnr.blocks(nationId: t.id, nation: t.name, allianceId: t.allianceId, alliance: t.alliance);
  }

  void _dropBlocked() => targets = targets.where((t) => !isBlocked(t)).toList();

  Future<void> refresh() async {
    if (!hasKey) return;
    if (loading) {
      _again = true;
      return;
    }
    loading = true;
    error = null;
    progress = 0;
    _notify();
    final api = PnwApi(apiKey);
    try {
      await _syncDnr();
      final data = await api.query('me');
      final account = asMap(data['me']);
      apiUsed = asInt(account['requests']);
      apiLimit = asInt(account['max_requests']);
      final nation = asMap(account['nation']);
      if (nation.isEmpty) throw ApiException('That API key has no nation.');
      final mine = Me.fromJson(nation);
      me = mine;
      final found = await _scanner.scan(
        api: api,
        me: mine,
        settings: settings,
        dnr: dnr,
        now: clock.now(),
        knownExits: {for (final t in targets) t.id: t.exitUnix, for (final t in watch.values) t.id: t.exitUnix},
        onProgress: (p) {
          progress = p;
          _notify();
        },
      );
      targets = found;
      _dropBlocked(); // the list may have changed during the scan
      await _refreshWatch(api);
      scannedOnce = true;
      updated = clock.now();
    } on ApiException catch (e) {
      _dropBlocked();
      error = e.message;
    } catch (_) {
      error = 'Something went wrong while scanning.';
    } finally {
      api.close();
      loading = false;
      _notify();
    }
    await _reschedule();
    if (_again) {
      _again = false;
      await refresh();
    }
  }

  Future<void> _refreshWatch(PnwApi api) async {
    final now = clock.nowMs();
    watch.removeWhere((_, t) => now - t.declareMs > const Duration(hours: 2).inMilliseconds);
    if (watch.isEmpty) return _saveWatch();
    final data = await api.query('status', {'ids': watch.keys.toList()});
    final fresh = {for (final t in targets) t.id: t};
    for (final row in asRows(asMap(data['nations'])['data'])) {
      final id = asInt(row['id']);
      final old = watch[id];
      if (old == null) continue;
      final turns = asInt(row['beige_turns']);
      if (asInt(row['vacation_mode_turns']) > 0) {
        watch.remove(id); // cannot be declared on
        continue;
      }
      final current = fresh[id];
      // They may have joined a protected alliance since they were watched.
      final alliance = asMap(row['alliance']);
      old
        ..allianceId = asInt(row['alliance_id'])
        ..alliance = asString(alliance['name'])
        ..allianceRank = asInt(alliance['rank'])
        ..position = asString(row['alliance_position']);
      if (current != null) {
        watch[id] = current;
      } else if (turns > 0) {
        final (exit, unsure) = exitTime(now ~/ 1000, turns, old.exitUnix);
        old
          ..exitUnix = exit
          ..unconfirmed = unsure;
      } else if (old.exitUnix > now ~/ 1000 + 60) {
        // Left beige early (for example by declaring a war).
        old.exitUnix = now ~/ 1000 - 30;
        if (isBlocked(old)) continue;
        await alerts.show(Alert(
            id: _alertId(id, 3), atMs: now, title: '${old.name} left beige early', body: 'Open now.', loud: true));
      }
    }
    await _saveWatch();
  }

  Future<void> _saveWatch() => store.setJson('watch', [for (final t in watch.values) t.toJson()]);

  Future<void> toggleWatch(Target t) async {
    if (watch.remove(t.id) == null) {
      watch[t.id] = t;
      await alerts.requestPermissions();
    }
    _notify();
    await _saveWatch();
    await _reschedule();
  }

  static int _alertId(int nationId, int kind) => (nationId % 100000000) * 10 + kind;

  Future<void> _reschedule() {
    final lead = (settings.leadMinutes * 60000).round();
    final list = <Alert>[];
    for (final t in watch.values) {
      if (isBlocked(t)) continue;
      final at = t.declareMs;
      final loot = t.lootFor(me);
      final big = (loot ?? 0) >= settings.loudLoot;
      list
        ..add(Alert(
            id: _alertId(t.id, 1),
            atMs: at - lead,
            title: '${t.name} opens in ${settings.leadMinutes.round()} min',
            body: '${money(loot)} · open the app and get ready',
            loud: big))
        ..add(Alert(
            id: _alertId(t.id, 2),
            atMs: at - 30000,
            title: 'CAPTCHA time: ${t.name}',
            body: 'Complete it about 20 seconds before you declare.',
            loud: false));
    }
    return alerts.schedule(list);
  }

  Future<void> _discordTick() async {
    if (!settings.discordAlerts || webhook.isEmpty) return;
    final now = clock.nowMs();
    for (final t in watch.values.toList()) {
      final due = t.declareMs - (settings.leadMinutes * 60000).round();
      final key = '${t.id}:${t.exitUnix}';
      if (now >= due && now < t.declareMs && !isBlocked(t) && _posted.add(key)) {
        if (!await postTarget(webhook, t, t.lootFor(me))) _posted.remove(key);
      }
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _auto?.cancel();
    _tick?.cancel();
    alerts.dispose();
    super.dispose();
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'data/api.dart';
import 'data/attack_plan.dart';
import 'data/defence.dart';
import 'data/library.dart';
import 'data/dnr.dart';
import 'data/insights.dart';
import 'data/json.dart';
import 'data/models.dart';
import 'data/scanner.dart';
import 'data/settings.dart';
import 'data/store.dart';
import 'services/alerts.dart';
import 'services/clock.dart';
import 'services/discord.dart';
import 'services/updater.dart';
import 'services/warco.dart';
import 'ui/format.dart';
import 'ui/theme.dart';

class AppState extends ChangeNotifier {
  AppState(this.store);
  final Store store;
  final clock = Clock();
  late final alerts = Alerts(clock.nowMs);
  late final warco = Warco(this);
  final updater = Updater();

  Defence? defence;
  List<WarPlan> plans = [];
  List<Alert> _attackAlerts = [];

  /// Targets you added yourself, by nation ID.
  List<int> customIds = [];
  List<Target> custom = [];
  Map<int, Note> notes = {};
  Map<String, Map<String, dynamic>> presets = {};
  Release? update;
  double? updateProgress;
  String? updateStatus;
  String _dnrText = '';
  DnrList? _dnr;

  Settings settings = Settings();
  Me? me;

  /// Selected tab. Kept here so a theme change does not reset it.
  int tab = 0;
  final _profiles = <int, (DateTime, Profile)>{};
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

  /// Parsed once per change: it is checked for every card on every rebuild.
  DnrList get dnr {
    final text = '$localDnr\n${store.text('dnrSynced')}';
    if (_dnr == null || text != _dnrText) {
      _dnrText = text;
      _dnr = DnrList.parse(text);
    }
    return _dnr!;
  }
  bool get hasKey => apiKey.isNotEmpty;

  Future<void> init() async {
    settings = Settings.fromJson(asMap(store.json('settings')));
    apiKey = await store.secret('apiKey');
    webhook = await store.secret('webhook');
    localDnr = store.text('dnrLocal');
    applyLook(settings);
    alerts.sound = settings.sound;
    for (final row in asRows(store.json('watch'))) {
      final t = Target.fromJson(row);
      watch[t.id] = t;
    }
    notes = {
      for (final e in asMap(store.json('notes')).entries)
        if (int.tryParse(e.key) case final id?) id: Note.fromJson(asMap(e.value)),
    };
    presets = {for (final e in asMap(store.json('presets') ?? starterPresets).entries) e.key: asMap(e.value)};
    customIds = [for (final id in (store.json('customIds') as List?) ?? const []) asInt(id)];
    custom = [for (final row in asRows(store.json('custom'))) Target.fromJson(row)];
    // Keep attack reminders alive even if the first refresh fails.
    _attackAlerts = [
      for (final row in asRows(store.json('attackAlerts')))
        Alert(
            id: asInt(row['id']),
            atMs: asInt(row['at']),
            title: asString(row['title']),
            body: asString(row['body']),
            loud: false),
    ];
    await warco.init();
    await alerts.init();
    _auto = Timer.periodic(const Duration(minutes: 10), (_) => refresh());
    _tick = Timer.periodic(const Duration(seconds: 5), (_) => _discordTick());
    await clock.sync();
    await _reschedule();
    if (hasKey) unawaited(refresh());
    if (settings.autoUpdate) unawaited(checkForUpdate(quiet: true));
  }

  /// Lets screens rebuild after a change made elsewhere.
  void touch() => _notify();

  Future<void> setKey(String key) async {
    apiKey = key.trim();
    me = null;
    targets = [];
    defence = null;
    plans = [];
    _attackAlerts = [];
    await store.setJson('attackAlerts', []);
    _profiles.clear();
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
    applyLook(next);
    alerts.sound = next.sound;
    await store.setJson('settings', next.toJson());
    if (newWebhook != null) {
      webhook = newWebhook.trim();
      await store.setSecret('webhook', webhook);
    }
    _notify();
    await _reschedule();
    await refresh();
  }

  /// Look and sound changes apply at once, without a rescan.
  Future<void> setAppearance({
    String? accent,
    String? sound,
    double? customHue,
    bool? amoled,
    String? animation,
    double? textScale,
    double? corners,
    bool? compact,
    bool? mono,
    List<String>? home,
  }) async {
    settings
      ..accent = accent ?? settings.accent
      ..sound = sound ?? settings.sound
      ..customHue = customHue ?? settings.customHue
      ..amoled = amoled ?? settings.amoled
      ..animation = animation ?? settings.animation
      ..textScale = textScale ?? settings.textScale
      ..corners = corners ?? settings.corners
      ..compact = compact ?? settings.compact
      ..mono = mono ?? settings.mono
      ..home = home ?? settings.home;
    applyLook(settings);
    alerts.sound = settings.sound;
    _notify();
    await store.setJson('settings', settings.toJson());
    if (sound != null) await _reschedule();
  }

  /// Saves options that need no rescan, such as Warco's model.
  Future<void> saveQuietly() async {
    await store.setJson('settings', settings.toJson());
    _notify();
  }

  Future<void> setNote(int nationId, {String? text, List<String>? tags}) async {
    final old = notes[nationId] ?? const Note('', []);
    final next = Note(text ?? old.text, tags ?? old.tags);
    if (next.isEmpty) {
      notes.remove(nationId);
    } else {
      notes[nationId] = next;
    }
    _notify();
    await store.setJson('notes', {for (final e in notes.entries) '${e.key}': e.value.toJson()});
  }

  Future<void> savePreset(String name, [Map<String, dynamic>? values]) async {
    presets[name] = values ?? presetOf(settings);
    _notify();
    await store.setJson('presets', presets);
  }

  Future<void> deletePreset(String name) async {
    presets.remove(name);
    _notify();
    await store.setJson('presets', presets);
  }

  String backup() => encodeBackup(settings: settings, dnr: localDnr, notes: notes, presets: presets);

  /// Throws [FormatException] for anything that is not a backup.
  Future<void> restore(String text) async {
    final b = Backup.parse(text);
    notes = b.notes;
    presets = b.presets;
    localDnr = b.dnr;
    await store.setText('dnrLocal', localDnr);
    await store.setJson('notes', {for (final e in notes.entries) '${e.key}': e.value.toJson()});
    await store.setJson('presets', presets);
    _dropBlocked();
    await saveSettings(b.settings);
  }

  Future<void> checkForUpdate({bool quiet = false}) async {
    if (updateProgress != null) return;
    updateStatus = quiet ? null : 'Checking…';
    _notify();
    try {
      update = await updater.check();
      if (!quiet) updateStatus = update == null ? 'You have the latest version.' : null;
    } on UpdateException catch (e) {
      if (!quiet) updateStatus = e.message;
    } catch (_) {
      if (!quiet) updateStatus = 'Could not check for updates.';
    }
    _notify();
  }

  Future<void> installUpdate() async {
    final asset = update?.asset;
    if (asset == null || updateProgress != null) return;
    updateProgress = 0;
    updateStatus = null;
    _notify();
    try {
      var shown = 0.0;
      final file = await updater.download(asset, (p) {
        updateProgress = p;
        if (p - shown >= 0.01 || p == 1) {
          shown = p;
          _notify();
        }
      });
      updateStatus = await updater.install(file);
    } on UpdateException catch (e) {
      updateStatus = e.message;
    } catch (_) {
      updateStatus = 'The update could not be installed.';
    }
    updateProgress = null;
    _notify();
  }

  /// Incoming wars and hostile nations that could hit me.
  Future<void> _refreshDefence(PnwApi api, Me mine) async {
    final data = await api.query('defence', {
      'ids': [mine.id]
    });
    final rows = asRows(asMap(data['nations'])['data']);
    if (rows.isEmpty) return;
    await _planAttacks(rows.first, mine); // first, so a later failure cannot lose reminders
    final wars = incomingWars(rows.first, mine.id);

    final hostile = settings.enemyIds.toSet();
    if (mine.allianceId != 0) {
      final result = await api.query('hostiles', {
        'ids': [mine.allianceId]
      });
      final alliances = asRows(asMap(result['alliances'])['data']);
      if (alliances.isNotEmpty) hostile.addAll(hostileAlliances(alliances.first['wars'], mine.allianceId));
    }
    hostile.remove(mine.allianceId);
    var threats = <Threat>[];
    if (hostile.isNotEmpty) {
      // They can attack me when my score is inside their war range.
      final found = await api.query('threats', {
        'alliances': hostile.toList(),
        'min': mine.score / 2.5,
        'max': mine.score / 0.75,
      });
      threats = [
        for (final n in asRows(asMap(found['nations'])['data']))
          if (n['alliance_position'] != 'APPLICANT') Threat(asInt(n['id']), Force.fromJson(n)),
      ]..sort((a, b) => (b.force.aircraft + b.force.ships * 10).compareTo(a.force.aircraft + a.force.ships * 10));
    }
    defence = Defence(wars: wars, threats: threats, beigeTurns: asInt(rows.first['beige_turns']), checked: clock.now());

    final seen = {for (final id in (store.json('warsSeen') as List?) ?? const []) asInt(id)};
    if (settings.defenceAlerts) {
      for (final w in wars) {
        if (!seen.contains(w.id)) {
          await alerts.show(Alert(
              id: _alertId(w.attackerId, 4),
              atMs: clock.nowMs(),
              title: 'You are under attack',
              body: '${w.attacker.name} declared war on you.',
              loud: true));
        }
      }
    }
    await store.setJson('warsSeen', [for (final w in wars) w.id]);
  }

  /// Full nation and alliance details, cached for five minutes.
  Future<Profile> profile(int id) async {
    final cached = _profiles[id];
    if (cached != null && clock.now().difference(cached.$1).inMinutes < 5) return cached.$2;
    final api = PnwApi(apiKey);
    try {
      final prices = await _scanner.prices(api);
      final data = await api.query('profile', {
        'ids': [id]
      });
      final rows = asRows(asMap(data['nations'])['data']);
      if (rows.isEmpty) throw ApiException('That nation no longer exists.');
      final result = Profile(rows.first, prices);
      _profiles[id] = (clock.now(), result);
      return result;
    } finally {
      api.close();
    }
  }

  /// My own wars, for the stats tab.
  Future<RaidStats> raidStats() async {
    final api = PnwApi(apiKey);
    try {
      var mine = me;
      if (mine == null) {
        final account = asMap((await api.query('me'))['me']);
        mine = Me.fromJson(asMap(account['nation']));
      }
      final prices = await _scanner.prices(api);
      final data = await api.query('mine', {
        'ids': [mine.id]
      });
      final rows = asRows(asMap(data['nations'])['data']);
      return RaidStats(rows.isEmpty ? [] : warEntries(rows.first['wars'], mine.id, prices));
    } finally {
      api.close();
    }
  }

  /// One fresh look at a single target. Updates its units, alliance and exit
  /// time, and rings if it left beige early. Null if the nation is gone.
  Future<Intel?> liveCheck(Target t) async {
    final api = PnwApi(apiKey);
    try {
      final data = await api.query('live', {
        'ids': [t.id]
      });
      final rows = asRows(asMap(data['nations'])['data']);
      if (rows.isEmpty) return null;
      final intel = Intel.fromApi(rows.first);
      final now = clock.nowMs() ~/ 1000;
      t
        ..soldiers = intel.soldiers
        ..tanks = intel.tanks
        ..aircraft = intel.aircraft
        ..ships = intel.ships
        ..slots = intel.slots
        ..allianceId = intel.allianceId
        ..alliance = intel.alliance
        ..allianceRank = asInt(asMap(rows.first['alliance'])['rank'])
        ..position = asString(rows.first['alliance_position'])
        ..lastActive = intel.lastActive ?? t.lastActive;
      final before = t.exitUnix;
      var leftEarly = false;
      if (intel.turns > 0) {
        final (exit, unsure) = exitTime(now, intel.turns, t.exitUnix);
        t
          ..exitUnix = exit
          ..unconfirmed = unsure;
      } else if (t.exitUnix > now + 60) {
        t.exitUnix = now - 30;
        leftEarly = true;
      }
      if (watch.containsKey(t.id)) {
        watch[t.id] = t;
        await _saveWatch();
      }
      if (t.exitUnix != before) await _reschedule();
      if (leftEarly && !intel.vacation && !isBlocked(t)) {
        await alerts.show(Alert(
            id: _alertId(t.id, 3), atMs: now * 1000, title: '${t.name} left beige early', body: 'Open now.', loud: true));
      }
      _notify();
      return intel;
    } finally {
      api.close();
    }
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
      try {
        await _refreshDefence(api, mine);
        await _reschedule();
      } on ApiException catch (e) {
        error = 'War data did not load: ${e.message}';
      }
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
      try {
        await _refreshCustom(api);
      } on ApiException catch (e) {
        error = 'Your own targets did not load: ${e.message}';
      }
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

  /// Schedules a reminder for every attack in every offensive war.
  Future<void> _planAttacks(Map<String, dynamic> nation, Me mine) async {
    final now = clock.nowMs();
    plans = planWars(nation, mine, now);
    final list = <Alert>[];
    final shown = {for (final k in (store.json('readyShown') as List?) ?? const []) '$k'};
    final ready = <String>[];
    for (final plan in settings.attackReminders ? plans : const <WarPlan>[]) {
      final base = 1100000000 + (plan.warId % 10000000) * 20;
      for (final (i, step) in plan.steps.indexed) {
        final title = '${attackNames[step.kind]}: ${plan.name}';
        if (step.turns == 0) continue;
        if (step.turns >= plan.turnsLeft) break;
        list.add(Alert(
            id: base + i,
            atMs: step.atMs,
            title: title,
            body: 'Attack ${i + 1} of ${plan.steps.length}: you have the ${attackCosts[step.kind]} MAPs for it.',
            loud: false));
      }
      if (plan.steps.isNotEmpty && plan.steps.first.turns == 0) {
        final key = '${plan.warId}:${plan.resistance}';
        ready.add(key);
        if (!shown.contains(key)) {
          await alerts.show(Alert(
              id: base + 19,
              atMs: now,
              title: '${attackNames[plan.steps.first.kind]}: ${plan.name}',
              body: 'You have enough MAPs now.',
              loud: false));
        }
      }
    }
    _attackAlerts = list;
    await store.setJson('readyShown', ready);
    await store.setJson('attackAlerts', [
      for (final a in list) {'id': a.id, 'at': a.atMs, 'title': a.title, 'body': a.body},
    ]);
  }

  Future<void> _refreshCustom(PnwApi api) async {
    if (customIds.isEmpty) {
      custom = [];
      return;
    }
    final data = await api.query('find_id', {'ids': customIds});
    final now = clock.now();
    final nowUnix = now.millisecondsSinceEpoch ~/ 1000;
    final previous = {for (final t in custom) t.id: t.exitUnix};
    final list = <Target>[];
    for (final row in asRows(asMap(data['nations'])['data'])) {
      final turns = asInt(row['beige_turns']);
      final (exit, unsure) = turns > 0 ? exitTime(nowUnix, turns, previous[asInt(row['id'])]) : (0, false);
      list.add(Target.fromApi(row, exitUnix: exit, unconfirmed: unsure));
    }
    await _scanner.lookUp(api, list, now);
    final prices = await _scanner.prices(api);
    for (final t in list) {
      _scanner.applyLoot(t, prices, now);
    }
    custom = list;
    await store.setJson('custom', [for (final t in custom) t.toJson()]);
  }

  /// Nations matching a name, leader name or ID, for adding to your list.
  Future<List<Target>> findNations(String query, {required bool byLeader}) async {
    final text = query.trim();
    if (text.isEmpty) return const [];
    final id = int.tryParse(text.replaceFirst(RegExp(r'^.*nation/id='), ''));
    final api = PnwApi(apiKey);
    try {
      final data = id != null
          ? await api.query('find_id', {
              'ids': [id]
            })
          : await api.query(byLeader ? 'find_leader' : 'find_name', {
              'names': [text]
            });
      return [
        for (final row in asRows(asMap(data['nations'])['data'])) Target.fromApi(row, exitUnix: 0),
      ];
    } finally {
      api.close();
    }
  }

  /// False if the nation is protected by your do-not-raid list.
  Future<bool> addCustom(Target t) async {
    if (isBlocked(t)) return false;
    if (!customIds.contains(t.id)) {
      customIds.add(t.id);
      await store.setJson('customIds', customIds);
    }
    await refresh();
    return true;
  }

  Future<void> removeCustom(int id) async {
    customIds.remove(id);
    custom.removeWhere((t) => t.id == id);
    _notify();
    await store.setJson('customIds', customIds);
    await store.setJson('custom', [for (final t in custom) t.toJson()]);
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
      if (current != null && !current.isOpen) {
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
    if (t.isOpen && !watch.containsKey(t.id)) return; // nothing to wait for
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
    if (settings.attackReminders) list.addAll(_attackAlerts);
    return alerts.schedule(list);
  }

  Future<void> _discordTick() async {
    if (!settings.discordAlerts || webhook.isEmpty) return;
    final now = clock.nowMs();
    for (final t in watch.values.toList()) {
      final due = t.declareMs - (settings.leadMinutes * 60000).round();
      final key = '${t.id}:${t.exitUnix}';
      if (now >= due && now < t.declareMs && !isBlocked(t) && _posted.add(key)) {
        if (!await sendToDiscord(t)) _posted.remove(key);
      }
    }
  }

  Future<bool> sendToDiscord(Target t) =>
      postTarget(webhook, t, t.lootFor(me), odds: me == null ? null : t.oddsAgainst(me!), now: clock.now());

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _auto?.cancel();
    _tick?.cancel();
    alerts.dispose();
    warco.dispose();
    super.dispose();
  }
}

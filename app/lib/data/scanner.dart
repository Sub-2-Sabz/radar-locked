import '../core/native.dart';
import 'api.dart';
import 'dnr.dart';
import 'json.dart';
import 'models.dart';
import 'settings.dart';

const resources = [
  'money', 'coal', 'oil', 'uranium', 'iron', 'bauxite', 'lead', //
  'gasoline', 'munitions', 'steel', 'aluminum', 'food',
];

List<double> priceVector(Map<String, dynamic> data) {
  final rows = asRows(asMap(data['tradeprices'])['data']);
  final row = rows.isEmpty ? <String, dynamic>{} : rows.first;
  return [1, for (final r in resources.skip(1)) asDouble(row[r])];
}

/// Plain-raid value of what was taken in the nation's latest defeat.
double? lastLoot(Map<String, dynamic> nation, List<double> prices) {
  final core = Core.instance;
  final me = asString(nation['id']);
  String when(Map<String, dynamic> w) => asString(w['end_date'] ?? w['date']);
  final wars = asRows(nation['recent'])..sort((a, b) => when(b).compareTo(when(a)));
  for (final war in wars) {
    final winner = asString(war['winner_id'] ?? '0');
    if (winner == me) continue;
    final attacker = asString(war['def_id']) == me; // did the looter attack?
    Map<String, dynamic>? victory;
    for (final a in asRows(war['attacks']).reversed) {
      if (a['type'] == 'VICTORY' && asString(a['victor']) != me) {
        victory = a;
        break;
      }
    }
    if (victory == null && (winner == '0' || winner.isEmpty)) continue;
    final value = victory != null
        ? core.marketValue([for (final r in resources) asDouble(victory['${r}_looted'])], prices)
        : asDouble(war[attacker ? 'att_money_looted' : 'def_money_looted']);
    final looter = asMap(war[attacker ? 'attacker' : 'defender']);
    final warType = switch (war['war_type']) { 'ORDINARY' => 0, 'ATTRITION' => 1, _ => 2 };
    return core.lootBaseline(
        value, warPolicyCode(looter['war_policy']), asBool(looter['advanced_pirate_economy']), warType, attacker);
  }
  return null;
}

bool passesFilters(Map<String, dynamic> n, Settings s, DnrList dnr, Me me, Set<int> treaties, DateTime now) {
  final alliance = asMap(n['alliance']);
  final allianceId = asInt(n['alliance_id']);
  final id = asInt(n['id']);
  if (id == me.id || (allianceId != 0 && allianceId == me.allianceId)) return false;
  if (s.skipTreaties && treaties.contains(allianceId)) return false;
  if (dnr.blocks(
      nationId: id, nation: asString(n['nation_name']), allianceId: allianceId, alliance: asString(alliance['name']))) {
    return false;
  }
  if (!Core.instance.inRange(me.score, asDouble(n['score']), s.lowRange, s.highRange)) return false;
  if (allianceId != 0 && n['alliance_position'] != 'APPLICANT') {
    if (!s.includeMembers) return false;
    final rank = asInt(alliance['rank']);
    if (rank > 0 && rank <= s.skipTopAlliances) return false;
    final seen = DateTime.tryParse(asString(n['last_active']));
    if (seen == null || now.difference(seen).inHours < s.memberIdleDays * 24) return false;
  }
  return true;
}

/// Exit time for a nation with [turns] of beige left. Right after a turn change
/// the API may lag, so a previously known time wins.
(int, bool) exitTime(int nowUnix, int turns, int? previous) {
  final core = Core.instance;
  final fresh = core.exitUnix(nowUnix, turns);
  if (!core.isProvisional(nowUnix)) return (fresh, false);
  if (previous != null && (fresh - previous).abs() <= 7200) return (previous, false);
  return (fresh, true);
}

class _Wars {
  _Wars(this.exit, this.at, this.loot, this.defending);
  final int exit, defending;
  final DateTime at;
  final double? loot;
}

/// Keeps what rarely changes between scans, to stay within the daily API limit.
class Scanner {
  static const _ttl = Duration(hours: 1);
  final _wars = <int, _Wars>{};
  List<double>? _prices;
  Set<int>? _treaties;
  int _treatyAlliance = -1;
  DateTime? _slowAt;

  /// Market prices, cached with the rest of the slow-moving data.
  Future<List<double>> prices(PnwApi api) async => _prices ??= priceVector(await api.query('prices'));

  Future<Set<int>> _treatyPartners(PnwApi api, int allianceId) async {
    if (allianceId == 0) return {};
    final data = await api.query('treaties', {
      'ids': [allianceId]
    });
    final rows = asRows(asMap(data['alliances'])['data']);
    if (rows.isEmpty) return {};
    return {
      for (final t in asRows(rows.first['treaties']))
        if (t['approved'] != false)
          asInt(t['alliance1_id']) == allianceId ? asInt(t['alliance2_id']) : asInt(t['alliance1_id']),
    };
  }

  Future<List<Target>> scan({
    required PnwApi api,
    required Me me,
    required Settings settings,
    required DnrList dnr,
    required DateTime now,
    required Map<int, int> knownExits,
    void Function(double progress)? onProgress,
  }) async {
    final nowUnix = now.millisecondsSinceEpoch ~/ 1000;
    if (_slowAt == null || now.difference(_slowAt!) > _ttl || _treatyAlliance != me.allianceId) {
      _prices = priceVector(await api.query('prices'));
      _treaties = await _treatyPartners(api, me.allianceId);
      _treatyAlliance = me.allianceId;
      _slowAt = now;
    }
    final prices = _prices!;
    final treaties = _treaties!;
    onProgress?.call(0.1);

    final found = <int, Target>{};
    for (var page = 1; page <= 20; page++) {
      final data = asMap((await api.query('beige', {
        'min': me.score * settings.lowRange,
        'max': me.score * settings.highRange,
        'page': page,
      }))['nations']);
      for (final n in asRows(data['data'])) {
        final turns = asInt(n['beige_turns']);
        if (turns <= 0 || !passesFilters(n, settings, dnr, me, treaties, now)) continue;
        final (exit, unsure) = exitTime(nowUnix, turns, knownExits[asInt(n['id'])]);
        if (exit - nowUnix > settings.hoursAhead * 3600) continue;
        found[asInt(n['id'])] = Target.fromApi(n, exitUnix: exit, unconfirmed: unsure);
      }
      if (asMap(data['paginatorInfo'])['hasMorePages'] != true) break;
    }
    onProgress?.call(0.25);

    final ids = [
      for (final t in found.values)
        if (_wars[t.id] case final c? when c.exit == t.exitUnix && now.difference(c.at) < _ttl) ...[] else t.id,
    ];
    for (var start = 0; start < ids.length; start += 25) {
      final batch = ids.skip(start).take(25).toList();
      final data = await api.query('wars', {'ids': batch});
      for (final row in asRows(asMap(data['nations'])['data'])) {
        final target = found[asInt(row['id'])];
        if (target == null) continue;
        final defending = asRows(row['active'])
            .where((w) => asInt(w['def_id']) == target.id && asInt(w['turns_left']) > 0)
            .length;
        _wars[target.id] = _Wars(target.exitUnix, now, lastLoot(row, prices), defending);
      }
      onProgress?.call(0.25 + 0.75 * (start + batch.length) / ids.length);
    }

    final keep = <Target>[];
    for (final target in found.values) {
      final wars = _wars[target.id];
      if (wars == null || wars.defending >= 3) continue;
      target
        ..loot = wars.loot
        ..slots = wars.defending;
      if (settings.minLoot > 0 && (target.lootFor(me) ?? 0) < settings.minLoot) continue;
      keep.add(target);
    }
    keep.sort((a, b) {
      final byTime = a.exitUnix.compareTo(b.exitUnix);
      return byTime != 0 ? byTime : (b.loot ?? 0).compareTo(a.loot ?? 0);
    });
    return keep;
  }
}

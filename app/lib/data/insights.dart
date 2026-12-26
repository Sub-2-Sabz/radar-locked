/// Nation profiles, war history and raid statistics, built from API rows.
library;

import '../core/native.dart';
import 'json.dart';
import 'models.dart';
import 'scanner.dart' show resources;

class WarEntry {
  const WarEntry({
    required this.date,
    required this.attacker,
    required this.won,
    required this.opponent,
    required this.opponentFlag,
    required this.gained,
    required this.lost,
  });

  final DateTime date;

  /// Did the nation in question declare this war?
  final bool attacker;

  /// Null while active, or when it expired or ended in peace.
  final bool? won;
  final String opponent, opponentFlag;

  /// Market value looted by and from the nation in question.
  final double gained, lost;
}

/// War history of [nationId], newest first, from a list of API war rows.
List<WarEntry> warEntries(Object? wars, int nationId, List<double> prices) {
  final core = Core.instance;
  final list = <WarEntry>[];
  for (final war in asRows(wars)) {
    final attacker = asInt(war['att_id']) == nationId;
    var gained = 0.0, lost = 0.0;
    for (final a in asRows(war['attacks'])) {
      final value = core.marketValue([for (final r in resources) asDouble(a['${r}_looted'])], prices);
      if (asInt(a['victor']) == nationId) {
        gained += value;
      } else {
        lost += value;
      }
    }
    final other = asMap(war[attacker ? 'defender' : 'attacker']);
    final winner = asInt(war['winner_id']);
    list.add(WarEntry(
      date: DateTime.tryParse(asString(war['date'])) ?? DateTime.utc(1970),
      attacker: attacker,
      won: winner == 0 ? null : winner == nationId,
      opponent: asString(other['nation_name']).isEmpty ? 'Deleted nation' : asString(other['nation_name']),
      opponentFlag: asString(other['flag']),
      gained: gained,
      lost: lost,
    ));
  }
  return list..sort((a, b) => b.date.compareTo(a.date));
}

class RaidStats {
  RaidStats(this.entries) {
    for (final e in entries) {
      looted += e.gained;
      lost += e.lost;
      if (e.attacker) raids++;
      if (e.won == true) wins++;
      if (e.won == false) losses++;
      if (e.gained > (best?.gained ?? 0)) best = e;
    }
  }

  final List<WarEntry> entries;
  double looted = 0, lost = 0;
  int raids = 0, wins = 0, losses = 0;
  WarEntry? best;

  double get net => looted - lost;
  double? get winRate => wins + losses == 0 ? null : wins / (wins + losses);

  /// Loot per UTC day for the [days] days ending at [now], oldest first.
  List<(DateTime, double)> daily(DateTime now, {int days = 7}) {
    final today = DateTime.utc(now.year, now.month, now.day);
    return [
      for (var back = days - 1; back >= 0; back--)
        () {
          final day = today.subtract(Duration(days: back));
          var sum = 0.0;
          for (final e in entries) {
            final d = e.date.toUtc();
            if (d.year == day.year && d.month == day.month && d.day == day.day) sum += e.gained;
          }
          return (day, sum);
        }(),
    ];
  }
}

class Treaty {
  const Treaty(this.type, this.partner);
  final String type, partner;
}

class Profile {
  Profile(Map<String, dynamic> n, List<double> prices)
      : id = asInt(n['id']),
        raw = n,
        wars = warEntries(n['wars'], asInt(n['id']), prices);

  final int id;
  final Map<String, dynamic> raw;
  final List<WarEntry> wars;

  Map<String, dynamic> get alliance => asMap(raw['alliance']);
  int get allianceId => asInt(raw['alliance_id']);
  String text(String key) => asString(raw[key]);
  int number(String key) => asInt(raw[key]);
  String allianceText(String key) => asString(alliance[key]);

  /// `ABSOLUTE_MONARCHY` becomes `Absolute monarchy`.
  String label(String key) {
    final v = text(key).replaceAll('_', ' ').toLowerCase();
    return v.isEmpty ? '–' : v[0].toUpperCase() + v.substring(1);
  }

  List<Treaty> get treaties => [
        for (final t in asRows(alliance['treaties']))
          if (t['approved'] != false)
            Treaty(
              asString(t['treaty_type']),
              asString(asMap(t[asInt(t['alliance1_id']) == allianceId ? 'alliance2' : 'alliance1'])['name']),
            ),
      ];
}

/// What can change while you stalk a target.
class Intel {
  const Intel({
    required this.turns,
    required this.vacation,
    required this.soldiers,
    required this.tanks,
    required this.aircraft,
    required this.ships,
    required this.slots,
    required this.allianceId,
    required this.alliance,
    required this.lastActive,
  });

  factory Intel.fromApi(Map<String, dynamic> j) {
    final id = asInt(j['id']);
    return Intel(
      turns: asInt(j['beige_turns']),
      vacation: asInt(j['vacation_mode_turns']) > 0,
      soldiers: asInt(j['soldiers']),
      tanks: asInt(j['tanks']),
      aircraft: asInt(j['aircraft']),
      ships: asInt(j['ships']),
      slots: asRows(j['wars']).where((w) => asInt(w['def_id']) == id && asInt(w['turns_left']) > 0).length,
      allianceId: asInt(j['alliance_id']),
      alliance: asString(asMap(j['alliance'])['name']),
      lastActive: DateTime.tryParse(asString(j['last_active'])),
    );
  }

  final int turns, soldiers, tanks, aircraft, ships, slots, allianceId;
  final bool vacation;
  final String alliance;
  final DateTime? lastActive;

  static Intel of(Target t) => Intel(
        turns: 0,
        vacation: false,
        soldiers: t.soldiers,
        tanks: t.tanks,
        aircraft: t.aircraft,
        ships: t.ships,
        slots: t.slots,
        allianceId: t.allianceId,
        alliance: t.alliance,
        lastActive: t.lastActive,
      );

  /// Plain-language list of what differs from [before].
  List<String> changesSince(Intel before) {
    final out = <String>[];
    void units(String name, int was, int now) {
      if (now != was) out.add('$name ${now > was ? '▲' : '▼'} ${(now - was).abs()} (now $now)');
    }

    units('Soldiers', before.soldiers, soldiers);
    units('Tanks', before.tanks, tanks);
    units('Aircraft', before.aircraft, aircraft);
    units('Ships', before.ships, ships);
    if (slots != before.slots) out.add('Defensive slots now $slots of 3');
    if (allianceId != before.allianceId) out.add(alliance.isEmpty ? 'Left their alliance' : 'Joined $alliance');
    if (vacation && !before.vacation) out.add('Entered vacation mode');
    final seen = lastActive, old = before.lastActive;
    if (seen != null && old != null && seen.isAfter(old)) out.add('They were just online');
    return out;
  }
}

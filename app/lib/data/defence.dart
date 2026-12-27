/// Who is attacking me, and who could.
library;

import '../core/native.dart';
import 'json.dart';
import 'models.dart';

class Force {
  Force.fromJson(Map<String, dynamic> n)
      : name = asString(n['nation_name']),
        alliance = asString(asMap(n['alliance'])['name']),
        flag = asString(n['flag']),
        score = asDouble(n['score']),
        soldiers = asDouble(n['soldiers']),
        tanks = asDouble(n['tanks']),
        aircraft = asDouble(n['aircraft']),
        ships = asDouble(n['ships']);

  final String name, alliance, flag;
  final double score, soldiers, tanks, aircraft, ships;

  /// Their chance of winning a roll against [me]: ground, air, naval.
  Odds oddsOn(Me me) {
    final c = Core.instance;
    return Odds(
      c.winChance(c.groundStrength(soldiers, tanks, 0), c.groundStrength(me.soldiers, me.tanks, 0)),
      c.winChance(c.airStrength(aircraft), c.airStrength(me.aircraft)),
      c.winChance(c.navalStrength(ships), c.navalStrength(me.ships)),
    );
  }
}

class IncomingWar {
  IncomingWar.fromJson(Map<String, dynamic> w)
      : id = asInt(w['id']),
        attackerId = asInt(w['att_id']),
        turnsLeft = asInt(w['turns_left']),
        myResistance = asInt(w['def_resistance']),
        theirResistance = asInt(w['att_resistance']),
        theirMaps = asInt(w['att_points']),
        myMaps = asInt(w['def_points']),
        attacker = Force.fromJson(asMap(w['attacker']));

  final int id, attackerId, turnsLeft, myResistance, theirResistance, theirMaps, myMaps;
  final Force attacker;
}

class Threat {
  Threat(this.id, this.force);
  final int id;
  final Force force;
}

class Defence {
  const Defence({this.wars = const [], this.threats = const [], this.beigeTurns = 0, required this.checked});
  final List<IncomingWar> wars;
  final List<Threat> threats;
  final int beigeTurns;
  final DateTime checked;

  int get openSlots => (3 - wars.length).clamp(0, 3);
}

List<IncomingWar> incomingWars(Map<String, dynamic> nation, int myId) => [
      for (final w in asRows(nation['wars']))
        if (asInt(w['def_id']) == myId && asInt(w['turns_left']) > 0) IncomingWar.fromJson(w),
    ];

/// Alliances currently at war with [allianceId].
Set<int> hostileAlliances(Object? wars, int allianceId) {
  final out = <int>{};
  for (final w in asRows(wars)) {
    if (asInt(w['turns_left']) <= 0) continue;
    final att = asInt(w['att_alliance_id']), def = asInt(w['def_alliance_id']);
    if (att == allianceId && def != 0) out.add(def);
    if (def == allianceId && att != 0) out.add(att);
  }
  return out..remove(allianceId);
}

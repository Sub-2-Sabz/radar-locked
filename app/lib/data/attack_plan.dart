/// The cheapest way to beige each nation you are attacking.
library;

import 'dart:math' as math;

import '../core/native.dart';
import 'json.dart';
import 'models.dart';

const attackNames = ['Ground attack', 'Airstrike', 'Naval attack'];
const attackCosts = [3, 4, 4];
const _damage = [
  [0, 4, 7, 10],
  [0, 6, 9, 12],
  [0, 8, 11, 14],
];

class PlannedAttack {
  const PlannedAttack({required this.kind, required this.resistanceAfter, required this.turns, required this.atMs});

  /// 0 ground, 1 air, 2 naval.
  final int kind;
  final int resistanceAfter;

  /// Turn changes to wait before there are enough MAPs. 0 means now.
  final int turns;
  final int atMs;
}

class WarPlan {
  const WarPlan({
    required this.warId,
    required this.targetId,
    required this.name,
    required this.flag,
    required this.maps,
    required this.resistance,
    required this.turnsLeft,
    required this.steps,
    required this.averageMaps,
  });

  final int warId, targetId, maps, resistance, turnsLeft;
  final String name, flag;
  final List<PlannedAttack> steps;

  /// MAPs needed on average, counting weak and failed rolls.
  final double averageMaps;

  bool get finishes => steps.isNotEmpty && steps.last.resistanceAfter == 0 && steps.last.turns < turnsLeft;
}

/// Plan one war row (from the `defence` query) where [me] is the attacker.
WarPlan planWar(Map<String, dynamic> war, Me me, int nowMs) {
  final core = Core.instance;
  final them = asMap(war['defender']);
  final targetId = asInt(war['def_id']);
  final superiority = asInt(war['air_superiority']);
  // Air superiority halves the other side's tanks.
  final myTanks = me.tanks * (superiority == targetId ? 0.5 : 1);
  final theirTanks = asDouble(them['tanks']) * (superiority == me.id ? 0.5 : 1);
  final odds = [
    core.winChance(core.groundStrength(me.soldiers, myTanks, 0),
        core.groundStrength(asDouble(them['soldiers']), theirTanks, asDouble(them['population']))),
    core.winChance(core.airStrength(me.aircraft), core.airStrength(asDouble(them['aircraft']))),
    core.winChance(core.navalStrength(me.ships), core.navalStrength(asDouble(them['ships']))),
  ];

  final maps = asInt(war['att_points']);
  final start = asInt(war['def_resistance']);
  var resistance = start, spent = 0;
  final steps = <PlannedAttack>[];
  while (resistance > 0 && steps.length < 20) {
    final kind = core.fastMove(odds[0], odds[1], odds[2], resistance);
    if (kind > 2) break;
    // Assume the likeliest roll that does damage; the plan is redone after each attack.
    var wins = 3;
    for (var w = 2; w >= 1; w--) {
      if (core.outcome(odds[kind], w) > core.outcome(odds[kind], wins)) wins = w;
    }
    spent += attackCosts[kind];
    resistance = math.max(0, resistance - _damage[kind][wins]);
    final turns = math.max(0, spent - maps); // one MAP per turn
    steps.add(PlannedAttack(
      kind: kind,
      resistanceAfter: resistance,
      turns: turns,
      atMs: turns == 0 ? nowMs : core.declareMs(core.exitUnix(nowMs ~/ 1000, turns)),
    ));
  }
  return WarPlan(
    warId: asInt(war['id']),
    targetId: targetId,
    name: asString(them['nation_name']),
    flag: asString(them['flag']),
    maps: maps,
    resistance: start,
    turnsLeft: asInt(war['turns_left']),
    steps: steps,
    averageMaps: core.fastMaps(odds[0], odds[1], odds[2], start),
  );
}

List<WarPlan> planWars(Map<String, dynamic> nation, Me me, int nowMs) => [
      for (final w in asRows(nation['wars']))
        if (asInt(w['att_id']) == me.id && asInt(w['turns_left']) > 0) planWar(w, me, nowMs),
    ];

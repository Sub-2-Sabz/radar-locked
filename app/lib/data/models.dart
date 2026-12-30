import '../core/native.dart';
import 'json.dart';

int warPolicyCode(Object? policy) => switch (policy) { 'ATTRITION' => 1, 'PIRATE' => 2, _ => 0 };

class Me {
  Me.fromJson(Map<String, dynamic> j)
      : id = asInt(j['id']),
        name = asString(j['nation_name']),
        score = asDouble(j['score']),
        allianceId = asInt(j['alliance_id']),
        soldiers = asDouble(j['soldiers']),
        tanks = asDouble(j['tanks']),
        aircraft = asDouble(j['aircraft']),
        ships = asDouble(j['ships']),
        policy = warPolicyCode(j['war_policy']),
        advancedPirateEconomy = asBool(j['advanced_pirate_economy']);

  final int id, allianceId, policy;
  final String name;
  final double score, soldiers, tanks, aircraft, ships;
  final bool advancedPirateEconomy;
}

class Odds {
  const Odds(this.ground, this.air, this.naval);
  final double ground, air, naval;
  double get average => (ground + air + naval) / 3;
}

class Target {
  Target({
    required this.id,
    required this.name,
    required this.leader,
    required this.alliance,
    required this.allianceId,
    required this.position,
    required this.allianceRank,
    required this.score,
    required this.cities,
    required this.soldiers,
    required this.tanks,
    required this.aircraft,
    required this.ships,
    required this.population,
    required this.lastActive,
    required this.exitUnix,
    this.loot,
    this.unconfirmed = false,
    this.flag = '',
    this.continent = '',
    this.allianceFlag = '',
    this.allianceAcronym = '',
    this.warsWon = 0,
    this.warsLost = 0,
    this.slots = 0,
    this.vacation = false,
    this.confidence = 0,
  });

  factory Target.fromApi(Map<String, dynamic> j, {required int exitUnix, bool unconfirmed = false}) {
    final alliance = asMap(j['alliance']);
    return Target(
      id: asInt(j['id']),
      name: asString(j['nation_name']),
      leader: asString(j['leader_name']),
      alliance: asString(alliance['name']),
      allianceId: asInt(j['alliance_id']),
      position: asString(j['alliance_position']),
      allianceRank: asInt(alliance['rank']),
      score: asDouble(j['score']),
      cities: asInt(j['num_cities']),
      soldiers: asInt(j['soldiers']),
      tanks: asInt(j['tanks']),
      aircraft: asInt(j['aircraft']),
      ships: asInt(j['ships']),
      population: asInt(j['population']),
      lastActive: DateTime.tryParse(asString(j['last_active'])),
      exitUnix: exitUnix,
      unconfirmed: unconfirmed,
      flag: asString(j['flag']),
      continent: asString(j['continent']),
      allianceFlag: asString(alliance['flag']),
      allianceAcronym: asString(alliance['acronym']),
      warsWon: asInt(j['wars_won']),
      warsLost: asInt(j['wars_lost']),
      slots: asInt(j['slots'] ?? j['defensive_wars_count']),
      vacation: asInt(j['vacation_mode_turns']) > 0,
      confidence: asInt(j['confidence']),
    );
  }

  factory Target.fromJson(Map<String, dynamic> j) => Target.fromApi(j,
      exitUnix: asInt(j['exit_unix']), unconfirmed: asBool(j['unconfirmed']))
    ..loot = j['loot'] == null ? null : asDouble(j['loot']);

  Map<String, dynamic> toJson() => {
        'id': id,
        'nation_name': name,
        'leader_name': leader,
        'alliance': {'name': alliance, 'rank': allianceRank, 'flag': allianceFlag, 'acronym': allianceAcronym},
        'flag': flag,
        'continent': continent,
        'wars_won': warsWon,
        'wars_lost': warsLost,
        'slots': slots,
        'vacation_mode_turns': vacation ? 1 : 0,
        'confidence': confidence,
        'alliance_id': allianceId,
        'alliance_position': position,
        'score': score,
        'num_cities': cities,
        'soldiers': soldiers,
        'tanks': tanks,
        'aircraft': aircraft,
        'ships': ships,
        'population': population,
        'last_active': lastActive?.toIso8601String(),
        'exit_unix': exitUnix,
        'unconfirmed': unconfirmed,
        'loot': loot,
      };

  final int id, cities, population, warsWon, warsLost;
  int soldiers, tanks, aircraft, ships, allianceId, allianceRank;

  /// Defensive war slots in use, out of three.
  int slots;
  final String name, leader, flag, continent, allianceFlag, allianceAcronym;
  String alliance, position;
  final double score;
  DateTime? lastActive;
  int exitUnix;
  double? loot;
  bool unconfirmed;
  bool vacation;

  /// How far to trust [loot]: 0 low, 1 medium, 2 high.
  int confidence;

  /// Not on beige: can be attacked now if a slot is free.
  bool get isOpen => exitUnix == 0;
  String get confidenceLabel => const ['low', 'medium', 'high'][confidence.clamp(0, 2)];

  int get declareMs => Core.instance.declareMs(exitUnix);
  String get allianceLabel => alliance.isEmpty ? 'No alliance' : alliance;
  Uri get nationUrl => Uri.parse('https://politicsandwar.com/nation/id=$id');
  Uri get allianceUrl => Uri.parse('https://politicsandwar.com/alliance/id=$allianceId');
  Uri get declareUrl => Uri.parse('https://politicsandwar.com/nation/war/declare/id=$id');

  double inactiveDays(DateTime now) {
    final seen = lastActive;
    if (seen == null) return 0;
    final days = now.difference(seen).inMinutes / 1440;
    return days < 0 ? 0 : days;
  }

  Odds oddsAgainst(Me me) {
    final core = Core.instance;
    return Odds(
      core.winChance(core.groundStrength(me.soldiers, me.tanks, 0),
          core.groundStrength(soldiers.toDouble(), tanks.toDouble(), population.toDouble())),
      core.winChance(core.airStrength(me.aircraft), core.airStrength(aircraft.toDouble())),
      core.winChance(core.navalStrength(me.ships), core.navalStrength(ships.toDouble())),
    );
  }

  /// Loot for a raid war declared by [me], or the plain baseline.
  double? lootFor(Me? me) {
    final base = loot;
    if (base == null || me == null) return base;
    return Core.instance.lootProject(base, me.policy, me.advancedPirateEconomy, 2);
  }
}

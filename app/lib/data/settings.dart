import 'json.dart';

/// Home screen cards, in their default order.
const homeCards = {
  'radar': 'Radar',
  'next': 'Next snipe',
  'defence': 'Defence status',
  'warco': 'Warco tip',
  'targets': 'Target list',
};

class Settings {
  Settings();

  Settings.fromJson(Map<String, dynamic> j) {
    double d(String k, double fallback) => j[k] == null ? fallback : asDouble(j[k]);
    bool b(String k, bool fallback) => j[k] == null ? fallback : asBool(j[k]);
    String s(String k, String fallback) => j[k] == null ? fallback : asString(j[k]);
    minLoot = d('minLoot', minLoot);
    lowRange = d('lowRange', lowRange);
    highRange = d('highRange', highRange);
    hoursAhead = d('hoursAhead', hoursAhead);
    includeMembers = b('includeMembers', includeMembers);
    memberIdleDays = d('memberIdleDays', memberIdleDays);
    skipTopAlliances = d('skipTopAlliances', skipTopAlliances);
    leadMinutes = d('leadMinutes', leadMinutes);
    loudLoot = d('loudLoot', loudLoot);
    skipTreaties = b('skipTreaties', skipTreaties);
    discordAlerts = b('discordAlerts', discordAlerts);
    accent = s('accent', accent);
    sound = s('sound', sound);
    dnrUrl = asString(j['dnrUrl']);
    note = s('note', note);
    customHue = d('customHue', customHue);
    amoled = b('amoled', amoled);
    animation = s('animation', animation);
    textScale = d('textScale', textScale).clamp(0.85, 1.3).toDouble();
    corners = d('corners', corners).clamp(4, 30).toDouble();
    compact = b('compact', compact);
    mono = b('mono', mono);
    final saved = [
      if (j['home'] is List)
        for (final card in j['home'] as List)
          if (homeCards.containsKey(card)) '$card',
    ];
    if (j['home'] is List) home = saved;
    autoUpdate = b('autoUpdate', autoUpdate);
    provider = s('provider', provider);
    model = s('model', model);
    baseUrl = s('baseUrl', baseUrl);
    warcoTips = b('warcoTips', warcoTips);
    defenceAlerts = b('defenceAlerts', defenceAlerts);
    enemies = s('enemies', enemies);
    openTargets = b('openTargets', openTargets);
    attackReminders = b('attackReminders', attackReminders);
    // Settings saved before 3.1 had a narrow radar: widen it once.
    if (j.isNotEmpty && asInt(j['version']) < 2) {
      hoursAhead = 144;
      if (minLoot == 8e6) minLoot = 3e6;
    }
  }

  bool openTargets = true;
  bool attackReminders = true;

  double minLoot = 3e6;
  double lowRange = 0.75;
  double highRange = 2.5;
  double hoursAhead = 144;
  bool includeMembers = false;
  double memberIdleDays = 7;
  double skipTopAlliances = 30;
  double leadMinutes = 5;
  double loudLoot = 20e6;
  bool skipTreaties = true;
  bool discordAlerts = false;
  String dnrUrl = '';
  String note = 'Inactivity raid, DM for peace';
  String accent = 'radar';
  String sound = 'radar_alarm';

  // Look
  double customHue = 200;
  bool amoled = false;
  String animation = 'full'; // full, calm or off
  double textScale = 1;
  double corners = 20;
  bool compact = false;
  bool mono = false;
  List<String> home = homeCards.keys.toList();

  // Updates, Warco and defence
  bool autoUpdate = true;
  String provider = 'gemini';
  String model = '';
  String baseUrl = 'https://api.openai.com/v1';
  bool warcoTips = true;
  bool defenceAlerts = true;

  /// Extra hostile alliance IDs, separated by commas.
  String enemies = '';

  List<int> get enemyIds => [
        for (final part in enemies.split(RegExp(r'[,\s]+')))
          if (int.tryParse(part) case final id? when id > 0) id,
      ];

  Settings copy() => Settings.fromJson(toJson());

  Map<String, dynamic> toJson() => {
        'version': 2,
        'openTargets': openTargets,
        'attackReminders': attackReminders,
        'minLoot': minLoot,
        'lowRange': lowRange,
        'highRange': highRange,
        'hoursAhead': hoursAhead,
        'includeMembers': includeMembers,
        'memberIdleDays': memberIdleDays,
        'skipTopAlliances': skipTopAlliances,
        'leadMinutes': leadMinutes,
        'loudLoot': loudLoot,
        'skipTreaties': skipTreaties,
        'discordAlerts': discordAlerts,
        'dnrUrl': dnrUrl,
        'note': note,
        'accent': accent,
        'sound': sound,
        'customHue': customHue,
        'amoled': amoled,
        'animation': animation,
        'textScale': textScale,
        'corners': corners,
        'compact': compact,
        'mono': mono,
        'home': home,
        'autoUpdate': autoUpdate,
        'provider': provider,
        'model': model,
        'baseUrl': baseUrl,
        'warcoTips': warcoTips,
        'defenceAlerts': defenceAlerts,
        'enemies': enemies,
      };
}

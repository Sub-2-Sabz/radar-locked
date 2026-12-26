import 'json.dart';

class Settings {
  Settings();

  Settings.fromJson(Map<String, dynamic> j) {
    double d(String k, double fallback) => j[k] == null ? fallback : asDouble(j[k]);
    bool b(String k, bool fallback) => j[k] == null ? fallback : asBool(j[k]);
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
    accent = j['accent'] == null ? accent : asString(j['accent']);
    sound = j['sound'] == null ? sound : asString(j['sound']);
    dnrUrl = asString(j['dnrUrl']);
    note = j['note'] == null ? note : asString(j['note']);
  }

  double minLoot = 8e6;
  double lowRange = 0.75;
  double highRange = 2.5;
  double hoursAhead = 24;
  bool includeMembers = false;
  double memberIdleDays = 7;
  double skipTopAlliances = 30;
  double leadMinutes = 5;
  double loudLoot = 20e6;
  bool skipTreaties = true;
  bool discordAlerts = false;
  String dnrUrl = '';
  String accent = 'radar';
  String sound = 'radar_alarm';
  String note = 'Inactivity raid, DM for peace';

  Map<String, dynamic> toJson() => {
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
        'accent': accent,
        'sound': sound,
        'note': note,
      };
}

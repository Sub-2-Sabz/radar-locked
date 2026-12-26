/// Do-not-raid list. Same format as `python/radar_locked/dnr.py`.
class DnrList {
  DnrList._(this.nations, this.alliances);

  factory DnrList.parse(String text) {
    final nations = <String>{};
    final alliances = <String>{};
    for (final raw in text.split('\n')) {
      final line = raw.split('#').first.trim();
      if (line.isEmpty) continue;
      final colon = line.indexOf(':');
      if (colon < 0) {
        if (int.tryParse(line) != null) nations.add(line);
        continue;
      }
      final kind = line.substring(0, colon).trim().toLowerCase();
      final value = line.substring(colon + 1).trim().toLowerCase();
      if (value.isEmpty) continue;
      if (kind == 'nation') nations.add(value);
      if (kind == 'alliance') alliances.add(value);
    }
    return DnrList._(nations, alliances);
  }

  final Set<String> nations, alliances;
  int get length => nations.length + alliances.length;

  bool blocks({required int nationId, required String nation, required int allianceId, required String alliance}) {
    if (nations.contains('$nationId') || (nation.isNotEmpty && nations.contains(nation.toLowerCase()))) return true;
    if (allianceId == 0) return false;
    return alliances.contains('$allianceId') || (alliance.isNotEmpty && alliances.contains(alliance.toLowerCase()));
  }
}

/// Changes Warco may propose. Each needs a tap to confirm, and only the kinds
/// listed here exist: no war declarations, keys or do-not-raid edits.
library;

import 'dart:convert';

import '../json.dart';
import '../settings.dart';

sealed class WarcoAction {
  const WarcoAction();
  String get label;
}

class SetAlarm extends WarcoAction {
  const SetAlarm(this.nationId, {required this.on});
  final int nationId;
  final bool on;
  @override
  String get label => '${on ? 'Set' : 'Remove'} alarm for nation $nationId';
}

class SetFilters extends WarcoAction {
  const SetFilters(this.values);
  final Map<String, dynamic> values;
  @override
  String get label => 'Change filters: ${values.entries.map((e) => '${e.key} = ${e.value}').join(', ')}';
}

class SetTheme extends WarcoAction {
  const SetTheme(this.accent);
  final String accent;
  @override
  String get label => 'Switch theme to $accent';
}

class AddNote extends WarcoAction {
  const AddNote(this.nationId, this.text);
  final int nationId;
  final String text;
  @override
  String get label => 'Save note on nation $nationId: $text';
}

class Rescan extends WarcoAction {
  const Rescan();
  @override
  String get label => 'Scan for targets now';
}

const _ranges = <String, (double, double)>{
  'minLoot': (0, 100000000),
  'lowRange': (0.5, 1),
  'highRange': (1.25, 2.5),
  'hoursAhead': (2, 144),
  'leadMinutes': (1, 30),
};

/// The instructions that teach a model the format parsed below.
const actionGuide = '''
You can propose changes to the app. The user must tap to confirm each one, so never say it is done.
Put each proposal in its own fenced block, exactly like:
```action
{"type":"alarm","nation_id":123,"on":true}
```
Types: alarm (nation_id, on) · filters (any of minLoot, lowRange 0.5-1, highRange 1.25-2.5, hoursAhead 2-144,
leadMinutes 1-30, includeMembers, skipTreaties) · theme (accent: radar, cyber, violet, gold, rose) ·
note (nation_id, text) · scan.
Only propose what the user asked for or clearly wants. You cannot declare wars or change the do-not-raid list.
''';

final _block = RegExp(r'```action\s*([\s\S]*?)```');

WarcoAction? _parse(Object? raw) {
  final j = asMap(raw);
  switch (j['type']) {
    case 'alarm':
      final id = asInt(j['nation_id']);
      return id > 0 ? SetAlarm(id, on: j['on'] != false) : null;
    case 'filters':
      final values = <String, dynamic>{};
      for (final e in _ranges.entries) {
        final v = j[e.key];
        if (v is num) values[e.key] = v.toDouble().clamp(e.value.$1, e.value.$2).toDouble();
      }
      for (final k in ['includeMembers', 'skipTreaties']) {
        if (j[k] is bool) values[k] = j[k];
      }
      return values.isEmpty ? null : SetFilters(values);
    case 'theme':
      final accent = asString(j['accent']);
      return const ['radar', 'cyber', 'violet', 'gold', 'rose'].contains(accent) ? SetTheme(accent) : null;
    case 'note':
      final id = asInt(j['nation_id']);
      final text = asString(j['text']).trim();
      return id > 0 && text.isNotEmpty ? AddNote(id, text.length > 300 ? text.substring(0, 300) : text) : null;
    case 'scan':
      return const Rescan();
  }
  return null;
}

/// Splits a reply into the text to show and the proposals in it.
(String, List<WarcoAction>) splitReply(String reply) {
  final actions = <WarcoAction>[];
  for (final match in _block.allMatches(reply).take(5)) {
    try {
      final action = _parse(jsonDecode(match.group(1)!.trim()));
      if (action != null) actions.add(action);
    } on FormatException {
      // Not valid JSON: ignore the block.
    }
  }
  return (reply.replaceAll(_block, '').trim(), actions);
}

Settings withFilters(Settings s, SetFilters action) => Settings.fromJson({...s.toJson(), ...action.values});

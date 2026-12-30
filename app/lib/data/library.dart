/// Target notes, filter presets and backups. Everything stays on the device.
library;

import 'dart:convert';

import 'json.dart';
import 'settings.dart';

/// The filter part of the settings, which a preset stores.
const presetKeys = [
  'minLoot', 'lowRange', 'highRange', 'hoursAhead', 'includeMembers', //
  'memberIdleDays', 'skipTopAlliances', 'skipTreaties', 'openTargets',
];

Map<String, dynamic> presetOf(Settings s) {
  final all = s.toJson();
  return {for (final k in presetKeys) k: all[k]};
}

Settings applyPreset(Settings current, Map<String, dynamic> preset) => Settings.fromJson({
      // [current] carries the settings version, so old presets are not re-widened.
      ...current.toJson(),
      for (final k in presetKeys)
        if (preset[k] != null) k: preset[k],
    });

const starterPresets = <String, Map<String, dynamic>>{
  'Quick cash': {'minLoot': 5000000, 'hoursAhead': 6, 'includeMembers': false},
  'Big fish': {'minLoot': 25000000, 'hoursAhead': 48, 'includeMembers': false},
  'Inactives': {'minLoot': 8000000, 'hoursAhead': 24, 'includeMembers': true, 'memberIdleDays': 14},
};

class Note {
  const Note(this.text, this.tags);
  Note.fromJson(Map<String, dynamic> j)
      : text = asString(j['text']),
        tags = [
          if (j['tags'] is List)
            for (final t in j['tags'] as List) '$t',
        ];

  final String text;
  final List<String> tags;
  bool get isEmpty => text.isEmpty && tags.isEmpty;
  Map<String, dynamic> toJson() => {'text': text, 'tags': tags};
}

/// Settings, lists, notes and presets. API keys and webhooks are never included.
String encodeBackup({
  required Settings settings,
  required String dnr,
  required Map<int, Note> notes,
  required Map<String, Map<String, dynamic>> presets,
}) =>
    jsonEncode({
      'app': 'radar-locked',
      'format': 1,
      'settings': settings.toJson(),
      'dnr': dnr,
      'notes': {for (final e in notes.entries) '${e.key}': e.value.toJson()},
      'presets': presets,
    });

class Backup {
  Backup._(this.settings, this.dnr, this.notes, this.presets);

  /// Throws [FormatException] if [text] is not a Radar Locked backup.
  factory Backup.parse(String text) {
    final j = asMap(jsonDecode(text));
    if (j['app'] != 'radar-locked' || j['format'] != 1) throw const FormatException('Not a Radar Locked backup');
    return Backup._(
      Settings.fromJson(asMap(j['settings'])),
      asString(j['dnr']),
      {
        for (final e in asMap(j['notes']).entries)
          if (int.tryParse(e.key) case final id?) id: Note.fromJson(asMap(e.value)),
      },
      {for (final e in asMap(j['presets']).entries) e.key: asMap(e.value)},
    );
  }

  final Settings settings;
  final String dnr;
  final Map<int, Note> notes;
  final Map<String, Map<String, dynamic>> presets;
}

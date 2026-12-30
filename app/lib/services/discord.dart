import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/models.dart';
import '../ui/format.dart';

String _clean(String s) => s.replaceAll(RegExp(r'[\[\]()*_`~|<>@\\]'), '').trim();

String _name(String s) {
  final c = _clean(s);
  return c.isEmpty ? '?' : (c.length > 40 ? c.substring(0, 40) : c);
}

bool _web(String url) => url.startsWith('https://') && url.length < 500;

/// Rich card for one target. Same layout as `python/radar_locked/discord.py`.
Map<String, dynamic> targetEmbed(Target t, double? loot, {Odds? odds, required DateTime now}) {
  final second = t.declareMs ~/ 1000;
  Map<String, dynamic> field(String name, String value) => {'name': name, 'value': value, 'inline': true};
  final acronym = _clean(t.allianceAcronym);
  final links = [
    '[⚔️ Declare](${t.declareUrl})',
    '[🏳️ Nation](${t.nationUrl})',
    if (t.allianceId != 0) '[🛡️ Alliance](${t.allianceUrl})',
  ].join(' · ');
  return {
    'author': {
      'name': t.alliance.isEmpty
          ? 'No alliance'
          : '${acronym.isEmpty ? '' : '[$acronym] '}${_name(t.alliance)}${t.allianceRank > 0 ? ' · #${t.allianceRank}' : ''}',
      if (t.allianceId != 0) 'url': '${t.allianceUrl}',
      if (_web(t.allianceFlag)) 'icon_url': t.allianceFlag,
    },
    'title': '📡 ${_name(t.name)}',
    'url': '${t.nationUrl}',
    'description': '**${money(loot)}** estimated loot\n${t.isOpen ? 'Open to attack now' : 'Declare <t:$second:T> (<t:$second:R>)'}\n$links',
    'color': (loot ?? 0) >= 20e6 ? 0xFFC857 : 0x3CF614,
    if (_web(t.flag)) 'thumbnail': {'url': t.flag},
    'fields': [
      field('Leader', _name(t.leader)),
      field('Score', '${t.score.round()}'),
      field('Cities', '${t.cities}'),
      field('🪖 Soldiers', '${t.soldiers}'),
      field('🛞 Tanks', '${t.tanks}'),
      field('✈️ Aircraft', '${t.aircraft}'),
      field('🚢 Ships', '${t.ships}'),
      field('Defence slots', '${t.slots}/3'),
      field('Inactive', '${t.inactiveDays(now).toStringAsFixed(1)} d'),
      if (odds != null)
        field('Roll odds (ground · air · naval)',
            '${(odds.ground * 100).round()}% · ${(odds.air * 100).round()}% · ${(odds.naval * 100).round()}%'),
    ],
    'footer': {'text': 'Radar Locked'},
  };
}

/// Posts to a Discord webhook. Returns false on failure; never logs the URL.
Future<bool> postTarget(String webhook, Target target, double? loot, {Odds? odds, required DateTime now}) async {
  final uri = Uri.tryParse(webhook);
  if (uri == null || uri.scheme != 'https' || !const ['discord.com', 'discordapp.com'].contains(uri.host)) {
    return false;
  }
  try {
    final response = await http
        .post(uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'username': 'Radar Locked',
              'allowed_mentions': {'parse': <String>[]},
              'embeds': [targetEmbed(target, loot, odds: odds, now: now)],
            }))
        .timeout(const Duration(seconds: 15));
    return response.statusCode < 300;
  } catch (_) {
    return false;
  }
}

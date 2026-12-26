import 'dart:convert';

import 'package:http/http.dart' as http;

import '../data/models.dart';
import '../ui/format.dart';

/// Posts to a Discord webhook. Returns false on failure; never logs the URL.
Future<bool> postTarget(String webhook, Target target, double? loot) async {
  final uri = Uri.tryParse(webhook);
  if (uri == null || uri.scheme != 'https' || !const ['discord.com', 'discordapp.com'].contains(uri.host)) {
    return false;
  }
  String clean(String s) => s.replaceAll(RegExp(r'[\[\]()*_`~|<>@\\]'), '');
  final second = target.declareMs ~/ 1000;
  try {
    final response = await http
        .post(uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'username': 'Radar Locked',
              'allowed_mentions': {'parse': <String>[]},
              'content': '📡 **${money(loot)}** · [${clean(target.name)}](${target.declareUrl}) · '
                  '${clean(target.allianceLabel)} · declare <t:$second:T> (<t:$second:R>)',
            }))
        .timeout(const Duration(seconds: 15));
    return response.statusCode < 300;
  } catch (_) {
    return false;
  }
}

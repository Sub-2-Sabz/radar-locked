import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;

import 'json.dart';

class ApiException implements Exception {
  ApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Politics & War GraphQL client. Queries live in `assets/queries/` and are
/// shared with the Python alerter. Error messages never contain the API key.
class PnwApi {
  PnwApi(this._key, {http.Client? client}) : _client = client ?? http.Client();
  final String _key;
  final http.Client _client;

  Future<Map<String, dynamic>> query(String name, [Map<String, dynamic> variables = const {}]) async {
    final document = await rootBundle.loadString('assets/queries/$name.graphql');
    final uri = Uri.https('api.politicsandwar.com', '/graphql', {'api_key': _key});
    final body = jsonEncode({'query': document, 'variables': variables});
    for (var attempt = 0; attempt < 4; attempt++) {
      var wait = Duration(seconds: 1 << attempt);
      try {
        final response = await _client
            .post(uri, headers: {'Content-Type': 'application/json'}, body: body)
            .timeout(const Duration(seconds: 30));
        if (response.statusCode == 429) {
          final after = int.tryParse(response.headers['retry-after'] ?? '');
          if (after != null) wait = Duration(seconds: after.clamp(1, 60));
        } else if (response.statusCode < 500) {
          if (response.statusCode == 401 || response.statusCode == 403) {
            throw ApiException('The game rejected your API key.');
          }
          final payload = asMap(jsonDecode(utf8.decode(response.bodyBytes)));
          final errors = asRows(payload['errors']);
          if (errors.isNotEmpty) {
            throw ApiException(asString(errors.first['message']).replaceAll(_key, '***'));
          }
          if (response.statusCode != 200) throw ApiException('P&W API error ${response.statusCode}.');
          return asMap(payload['data']);
        }
      } on ApiException {
        rethrow;
      } on FormatException {
        throw ApiException('P&W sent an unreadable reply.');
      } catch (_) {
        // Network trouble or timeout: retry. The exception text holds the URL, so drop it.
      }
      await Future<void>.delayed(wait);
    }
    throw ApiException('Could not reach Politics & War. Check your connection.');
  }

  void close() => _client.close();
}

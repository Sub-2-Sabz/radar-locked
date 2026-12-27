/// AI services Warco can use with the user's own key. Errors never contain it.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;

import '../json.dart';

class AiException implements Exception {
  AiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class ChatMessage {
  const ChatMessage(this.fromUser, this.text);
  ChatMessage.fromJson(Map<String, dynamic> j)
      : fromUser = asBool(j['user']),
        text = asString(j['text']);
  final bool fromUser;
  final String text;
  Map<String, dynamic> toJson() => {'user': fromUser, 'text': text};
}

enum AiKind {
  gemini('Google Gemini', 'gemini-flash-latest'),
  openai('OpenAI-compatible', 'gpt-5-mini'),
  anthropic('Anthropic Claude', 'claude-haiku-5-5');

  const AiKind(this.label, this.defaultModel);
  final String label, defaultModel;

  static AiKind of(String name) => values.firstWhere((k) => k.name == name, orElse: () => gemini);
}

const baseUrlPresets = {
  'OpenAI': 'https://api.openai.com/v1',
  'Groq': 'https://api.groq.com/openai/v1',
  'OpenRouter': 'https://openrouter.ai/api/v1',
};

class AiProvider {
  AiProvider(this.kind, this.key, {String model = '', this.baseUrl = '', http.Client? client})
      : model = model.trim().isEmpty ? kind.defaultModel : model.trim(),
        _client = client ?? http.Client();

  final AiKind kind;
  final String key, model, baseUrl;
  final http.Client _client;

  Uri _openAi(String path) {
    final base = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final uri = Uri.tryParse('$base$path');
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) {
      throw AiException('The API address must start with https://');
    }
    return uri;
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        ...switch (kind) {
          AiKind.gemini => {'x-goog-api-key': key},
          AiKind.openai => {'Authorization': 'Bearer $key'},
          AiKind.anthropic => {'x-api-key': key, 'anthropic-version': '2023-06-01'},
        },
      };

  /// The request for one reply. Public so it can be tested.
  (Uri, Map<String, dynamic>) request(String system, List<ChatMessage> history) {
    // Services expect the conversation to start with the user.
    final turns = history.skipWhile((m) => !m.fromUser).toList();
    switch (kind) {
      case AiKind.gemini:
        final name = model.startsWith('models/') ? model.substring(7) : model;
        return (
          Uri.https('generativelanguage.googleapis.com', '/v1beta/models/$name:generateContent'),
          {
            'systemInstruction': {
              'parts': [
                {'text': system}
              ]
            },
            'contents': [
              for (final m in turns)
                {
                  'role': m.fromUser ? 'user' : 'model',
                  'parts': [
                    {'text': m.text}
                  ]
                }
            ],
          }
        );
      case AiKind.openai:
        return (
          _openAi('/chat/completions'),
          {
            'model': model,
            'messages': [
              {'role': 'system', 'content': system},
              for (final m in turns) {'role': m.fromUser ? 'user' : 'assistant', 'content': m.text},
            ],
          }
        );
      case AiKind.anthropic:
        return (
          Uri.https('api.anthropic.com', '/v1/messages'),
          {
            'model': model,
            'max_tokens': 2000,
            'system': system,
            'messages': [
              for (final m in turns) {'role': m.fromUser ? 'user' : 'assistant', 'content': m.text},
            ],
          }
        );
    }
  }

  /// Text of a reply body.
  String parse(Map<String, dynamic> j) {
    Map<String, dynamic> first(Object? list) => asRows(list).isEmpty ? {} : asRows(list).first;
    return switch (kind) {
      AiKind.gemini => asRows(asMap(first(j['candidates'])['content'])['parts'])
          .where((p) => p['thought'] != true)
          .map((p) => asString(p['text']))
          .join(),
      AiKind.openai => asString(asMap(first(j['choices'])['message'])['content']),
      AiKind.anthropic =>
        asRows(j['content']).where((c) => c['type'] == 'text').map((c) => asString(c['text'])).join(),
    };
  }

  Future<Map<String, dynamic>> _send(Future<http.Response> Function() call) async {
    final http.Response response;
    try {
      response = await call().timeout(const Duration(seconds: 90));
    } catch (_) {
      throw AiException('Could not reach ${kind.label}. Check your connection.');
    }
    Map<String, dynamic> body;
    try {
      body = asMap(jsonDecode(utf8.decode(response.bodyBytes)));
    } on FormatException {
      body = {};
    }
    if (response.statusCode != 200) {
      final detail = asString(asMap(body['error'])['message']).replaceAll(key, '***');
      final hint = switch (response.statusCode) {
        401 || 403 => 'The service rejected your API key.',
        404 => 'Model not found. Pick another in Warco settings.',
        429 => 'Rate limit or quota reached. Try again later.',
        _ => '${kind.label} returned error ${response.statusCode}.',
      };
      throw AiException(detail.isEmpty ? hint : '$hint\n${detail.length > 200 ? detail.substring(0, 200) : detail}');
    }
    return body;
  }

  Future<String> reply(String system, List<ChatMessage> history) async {
    final (uri, payload) = request(system, history);
    final body = await _send(() => _client.post(uri, headers: _headers, body: jsonEncode(payload)));
    final text = parse(body).trim();
    if (text.isEmpty) throw AiException('The model sent an empty reply.');
    return text;
  }

  /// Model names offered by the service.
  Future<List<String>> models() async {
    final uri = switch (kind) {
      AiKind.gemini => Uri.https('generativelanguage.googleapis.com', '/v1beta/models', {'pageSize': '200'}),
      AiKind.openai => _openAi('/models'),
      AiKind.anthropic => Uri.https('api.anthropic.com', '/v1/models', {'limit': '100'}),
    };
    final body = await _send(() => _client.get(uri, headers: _headers));
    if (kind == AiKind.gemini) {
      return [
        for (final m in asRows(body['models']))
          if ((m['supportedGenerationMethods'] as List? ?? const []).contains('generateContent'))
            asString(m['name']).replaceFirst('models/', ''),
      ];
    }
    return [for (final m in asRows(body['data'])) asString(m['id'])]..sort();
  }

  void close() => _client.close();
}

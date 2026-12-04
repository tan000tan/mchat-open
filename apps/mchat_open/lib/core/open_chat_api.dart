import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/open_models.dart';

/// Clean OpenAI-compatible HTTP client (SSE streaming + single-shot completion).
class OpenChatApi {
  OpenChatApi({http.Client Function()? clientFactory})
    : _clientFactory = clientFactory ?? http.Client.new;

  final http.Client Function() _clientFactory;

  static String completionsUrl(String rawBase) {
    final String base = rawBase.trim().replaceAll(RegExp(r'/+$'), '');
    if (base.isEmpty) return '';
    if (base.endsWith('/chat/completions')) return base;
    if (RegExp(r'/v\d+$|/api/v\d+$').hasMatch(base)) {
      return '$base/chat/completions';
    }
    return '$base/v1/chat/completions';
  }

  Future<String> completeOnce({
    required ProviderEntry provider,
    required ModelEntry model,
    required List<Map<String, dynamic>> messages,
    int maxTokens = 1024,
    Duration timeout = const Duration(seconds: 20),
  }) async {
    final String url = completionsUrl(provider.baseUrl);
    if (url.isEmpty) throw StateError('API Base URL is empty');
    final http.Client client = _clientFactory();
    try {
      final http.Response resp = await client
          .post(
            Uri.parse(url),
            headers: <String, String>{
              'Content-Type': 'application/json',
              if (provider.apiKey.trim().isNotEmpty)
                'Authorization': 'Bearer ${provider.apiKey.trim()}',
            },
            body: utf8.encode(
              jsonEncode(<String, dynamic>{
                'model': model.modelId,
                'messages': messages,
                'stream': false,
                'max_tokens': maxTokens,
              }),
            ),
          )
          .timeout(timeout);
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw StateError('HTTP ${resp.statusCode}');
      }
      final Map<String, dynamic> root =
          jsonDecode(utf8.decode(resp.bodyBytes, allowMalformed: true))
              as Map<String, dynamic>;
      final List<dynamic>? choices = root['choices'] as List<dynamic>?;
      if (choices == null || choices.isEmpty) return '';
      final Map<String, dynamic> first = choices.first as Map<String, dynamic>;
      final Map<String, dynamic>? msg =
          first['message'] as Map<String, dynamic>?;
      return (msg?['content'] as String?) ?? '';
    } finally {
      client.close();
    }
  }

  Stream<String> streamChat({
    required ProviderEntry provider,
    required ModelEntry model,
    required List<Map<String, dynamic>> messages,
  }) async* {
    final String url = completionsUrl(provider.baseUrl);
    if (url.isEmpty) throw StateError('API Base URL is empty');
    final http.Client client = _clientFactory();
    try {
      final http.Request req = http.Request('POST', Uri.parse(url))
        ..headers.addAll(<String, String>{
          'Content-Type': 'application/json',
          'Accept': 'text/event-stream',
          if (provider.apiKey.trim().isNotEmpty)
            'Authorization': 'Bearer ${provider.apiKey.trim()}',
        })
        ..bodyBytes = utf8.encode(
          jsonEncode(<String, dynamic>{
            'model': model.modelId,
            'messages': messages,
            'stream': true,
          }),
        );
      final http.StreamedResponse resp = await client.send(req);
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw StateError('HTTP ${resp.statusCode}');
      }
      await for (final String line
          in resp.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter())) {
        final String trimmed = line.trim();
        if (!trimmed.startsWith('data:')) continue;
        final String payload = trimmed.substring(5).trim();
        if (payload == '[DONE]') break;
        try {
          final Map<String, dynamic> obj =
              jsonDecode(payload) as Map<String, dynamic>;
          final List<dynamic>? choices = obj['choices'] as List<dynamic>?;
          if (choices == null || choices.isEmpty) continue;
          final Map<String, dynamic>? delta =
              (choices.first as Map<String, dynamic>)['delta']
                  as Map<String, dynamic>?;
          final String content = (delta?['content'] as String?) ?? '';
          if (content.isNotEmpty) yield content;
        } catch (_) {}
      }
    } finally {
      client.close();
    }
  }
}

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/athlete.dart';

/// Something went wrong talking to Claude; [message] is safe to show.
class CoachApiException implements Exception {
  final String message;

  /// True when the API key itself was rejected.
  final bool badKey;

  const CoachApiException(this.message, {this.badKey = false});

  @override
  String toString() => message;
}

/// Claude declined to answer this message.
class CoachRefusal implements Exception {
  const CoachRefusal();
}

const _endpoint = 'https://api.anthropic.com/v1/messages';
const _model = 'claude-opus-5-5';

/// Sends the conversation to Claude and yields the reply as it is written.
///
/// Throws [CoachApiException] for network/API errors and [CoachRefusal] if
/// the model declines; in both cases anything already yielded should be
/// discarded.
Stream<String> streamCoachReply({
  required String apiKey,
  required String system,
  required List<ChatMessage> history,
  http.Client? client,
}) async* {
  final messages = _toApiMessages(history);
  if (messages.isEmpty) return;

  final request = http.Request('POST', Uri.parse(_endpoint))
    ..headers.addAll({
      'content-type': 'application/json',
      'x-api-key': apiKey,
      'anthropic-version': '2026-10-21',
      // If a safety classifier declines the request, let the API retry it
      // on Anthropic's recommended fallback model instead of failing.
      'anthropic-beta': 'server-side-fallback-2026-07-01',
    })
    ..body = jsonEncode({
      'model': _model,
      'max_tokens': 16000,
      'stream': true,
      'system': system,
      'output_config': {'effort': 'medium'},
      'fallbacks': 'default',
      'messages': messages,
    });

  final http.Client c = client ?? http.Client();
  try {
    final http.StreamedResponse response;
    try {
      response = await c.send(request).timeout(const Duration(seconds: 45));
    } on TimeoutException {
      throw const CoachApiException('The coach took too long to respond. Check your connection and try again.');
    } on http.ClientException {
      throw const CoachApiException('Couldn\'t reach the coach. Check your internet connection.');
    }

    if (response.statusCode != 200) {
      final body = await response.stream.bytesToString();
      throw _errorFor(response.statusCode, body);
    }

    String? stopReason;
    final lines = response.stream.transform(utf8.decoder).transform(const LineSplitter());
    await for (final line in lines) {
      if (!line.startsWith('data:')) continue;
      final payload = line.substring(5).trim();
      if (payload.isEmpty) continue;
      final Map<String, dynamic> event;
      try {
        event = jsonDecode(payload) as Map<String, dynamic>;
      } on FormatException {
        continue;
      }
      switch (event['type']) {
        case 'content_block_delta':
          final delta = event['delta'] as Map<String, dynamic>?;
          if (delta?['type'] == 'text_delta') {
            final text = delta!['text'] as String? ?? '';
            if (text.isNotEmpty) yield text;
          }
        case 'message_delta':
          final delta = event['delta'] as Map<String, dynamic>?;
          stopReason = delta?['stop_reason'] as String? ?? stopReason;
        case 'error':
          final error = event['error'] as Map<String, dynamic>?;
          throw _errorFor(error?['type'] == 'overloaded_error' ? 529 : 500, payload);
      }
    }

    if (stopReason == 'refusal') throw const CoachRefusal();
    if (stopReason == 'max_tokens') yield '\n\n(Reply cut short — ask me to continue.)';
  } finally {
    if (client == null) c.close();
  }
}

/// The API needs alternating user/assistant turns, starting with the user.
List<Map<String, String>> _toApiMessages(List<ChatMessage> history) {
  final out = <Map<String, String>>[];
  for (final m in history) {
    final text = m.text.trim();
    if (text.isEmpty) continue;
    if (out.isEmpty && !m.isUser) continue;
    if (out.isNotEmpty && out.last['role'] == m.role) {
      out.last['content'] = '${out.last['content']}\n\n$text';
    } else {
      out.add({'role': m.role, 'content': text});
    }
  }
  while (out.isNotEmpty && out.last['role'] != 'user') {
    out.removeLast();
  }
  return out;
}

CoachApiException _errorFor(int status, String body) {
  String? detail;
  try {
    final j = jsonDecode(body) as Map<String, dynamic>;
    detail = (j['error'] as Map<String, dynamic>?)?['message'] as String?;
  } catch (_) {
    // Body wasn't JSON; the status code is enough.
  }
  return switch (status) {
    401 => const CoachApiException(
        'That API key was rejected. Check it in Settings.',
        badKey: true,
      ),
    403 => const CoachApiException(
        'This API key isn\'t allowed to use the coach\'s model. Check the key\'s permissions in the Claude Console.',
        badKey: true,
      ),
    429 => const CoachApiException('The coach is being rate-limited. Wait a moment and try again.'),
    400 when detail != null && detail.toLowerCase().contains('credit') => const CoachApiException(
        'The API account is out of credit. Top it up in the Claude Console.',
      ),
    400 => CoachApiException('The coach couldn\'t process that request${detail == null ? '.' : ': $detail'}'),
    529 || 503 => const CoachApiException('The coach is overloaded right now. Try again in a minute.'),
    _ => CoachApiException('The coach hit a server error ($status). Try again in a moment.'),
  };
}

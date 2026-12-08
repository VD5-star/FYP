import 'dart:async';
import 'dart:convert';
import 'dart:io';

class Turn {
  const Turn(this.role, this.text);

  final String role;
  final String text;

  Map<String, String> toJson() => <String, String>{
    'role': role,
    'content': text,
  };
}

abstract class Llm {
  Stream<String> chat(List<Turn> turns, {double temperature = 0.7});

  Future<String> json(List<Turn> turns);

  Future<bool> alive();
}

class Ollama implements Llm {
  Ollama({required this.server, required this.model});

  final String server;
  final String model;

  static const int context = 4096;

  Future<HttpClientResponse> _post(Map<String, Object?> body) async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8);
    final HttpClientRequest req = await client.postUrl(
      Uri.parse('$server/api/chat'),
    );
    req.headers.contentType = ContentType.json;
    req.add(utf8.encode(jsonEncode(body)));
    final HttpClientResponse res = await req.close();
    if (res.statusCode != 200) {
      final String err = await res.transform(utf8.decoder).join();
      client.close(force: true);
      throw HttpException('model server ${res.statusCode}: $err');
    }
    return res;
  }

  @override
  Stream<String> chat(List<Turn> turns, {double temperature = 0.7}) async* {
    final HttpClientResponse res = await _post(<String, Object?>{
      'model': model,
      'messages': <Object?>[for (final Turn t in turns) t.toJson()],
      'stream': true,
      'keep_alive': '30m',
      'options': <String, Object?>{
        'temperature': temperature,
        'num_ctx': context,
        'num_predict': 400,
      },
    });
    await for (final String line
        in res.transform(utf8.decoder).transform(const LineSplitter())) {
      if (line.trim().isEmpty) continue;
      final Object? j = jsonDecode(line);
      if (j is! Map) continue;
      final Object? m = j['message'];
      if (m is Map && m['content'] is String) yield m['content'] as String;
      if (j['done'] == true) break;
    }
  }

  @override
  Future<String> json(List<Turn> turns) async {
    final HttpClientResponse res = await _post(<String, Object?>{
      'model': model,
      'messages': <Object?>[for (final Turn t in turns) t.toJson()],
      'stream': false,
      'format': 'json',
      'keep_alive': '30m',
      'options': <String, Object?>{
        'temperature': 0.1,
        'num_ctx': context,
        'num_predict': 260,
      },
    });
    final Object? j = jsonDecode(await res.transform(utf8.decoder).join());
    if (j is Map && j['message'] is Map) {
      return ((j['message'] as Map)['content'] as String?) ?? '{}';
    }
    return '{}';
  }

  @override
  Future<bool> alive() async {
    final HttpClient client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 4);
    try {
      final HttpClientRequest req = await client.getUrl(
        Uri.parse('$server/api/tags'),
      );
      final HttpClientResponse res = await req.close().timeout(
        const Duration(seconds: 6),
      );
      final String body = await res.transform(utf8.decoder).join();
      return res.statusCode == 200 && body.contains(model.split(':').first);
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }
}

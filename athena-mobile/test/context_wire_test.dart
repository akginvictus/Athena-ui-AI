import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:athena_mobile/phone_model.dart';

void main() {
  test('wire keeps recent complete answer for follow-up', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 11434);
    Map? request;
    final subscription = server.listen((req) async {
      final body = await utf8.decoder.bind(req).join();
      req.response.headers.contentType = ContentType.json;
      if (req.uri.path == '/api/show') {
        req.response.write(jsonEncode({'capabilities': ['completion']}));
      } else if (req.uri.path == '/api/chat') {
        request = jsonDecode(body) as Map;
        req.response.writeln(jsonEncode({'message': {'content': 'Fixture response'}, 'done': true}));
      } else {
        req.response.statusCode = 404;
      }
      await req.response.close();
    });
    try {
      final model = PhoneModel();
      const installed = LocalModel(PhoneProvider.ollama, 'fixture:local', 100);
      final previous = '${List.filled(900, 'a').join()} LAST_FACT_729';
      await model.answer('Summarise it.', [
        {'role': 'user', 'content': 'What is the project?'},
        {'role': 'assistant', 'content': previous},
      ], selected: installed, catalog: [installed], short: true);
      final messages = request!['messages'] as List;
      expect(messages[2]['content'], previous, reason: 'BASELINE_CONTEXT_TRUNCATION');
      expect(messages.last['content'], 'Summarise it.');
    } finally {
      await server.close(force: true);
      await subscription.cancel();
    }
  });
}

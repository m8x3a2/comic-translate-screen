// Translators against a local fake OpenAI-compatible server (no internet,
// no real keys) and the offline mock.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:test/test.dart';

TextBlock block(String text) => TextBlock(xyxy: const BBox(0, 0, 10, 10), text: text);

TranslationRequest request(List<TextBlock> blocks, {RgbImage? image}) => TranslationRequest(
  blocks: blocks,
  sourceLanguage: 'English',
  targetLanguage: 'Russian',
  extraContext: 'A comic about witches.',
  pageImage: image,
);

/// A fake server; [handler] gets the decoded request and returns
/// (status, body).
class FakeServer {
  FakeServer._(this._server);

  final HttpServer _server;
  final requests = <({Map<String, Object?> body, String? auth, String path})>[];
  late (int, String) Function(Map<String, Object?> body) handler;
  Duration delay = Duration.zero;

  static Future<FakeServer> start() async {
    final s = FakeServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    s._server.listen((req) async {
      expect(req.headers.contentLength, greaterThan(0), reason: 'Content-Length must be set');
      final body = (jsonDecode(await utf8.decoder.bind(req).join()) as Map).cast<String, Object?>();
      s.requests.add((body: body, auth: req.headers.value('authorization'), path: req.uri.path));
      await Future<void>.delayed(s.delay);
      final (status, reply) = s.handler(body);
      req.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(reply);
      await req.response.close();
    });
    return s;
  }

  String get url => 'http://127.0.0.1:${_server.port}/v1/';

  Future<void> close() => _server.close(force: true);
}

String chatReply(String content) => jsonEncode({
  'choices': [
    {
      'message': {'role': 'assistant', 'content': content},
    },
  ],
});

void main() {
  // A 3000 px scan went to the model whole (2026-12-09): the services make
  // it smaller themselves, so it only took longer to send.
  test('a whole page goes to a model at most 2048 px long', () {
    final big = pageForModel(RgbImage.filled(1500, 3000, 255, 255, 255));
    expect((big.width, big.height), (1024, 2048));
    final small = RgbImage.filled(800, 1200, 255, 255, 255);
    expect(identical(pageForModel(small), small), isTrue);
  });

  late FakeServer server;
  setUp(() async => server = await FakeServer.start());
  tearDown(() => server.close());

  test('test chat uses the configured endpoint and sends only the conversation', () async {
    const key = 'sk-synthetic-chat-test';
    server.handler = (body) => (200, chatReply('Reply $key'));
    final translator = OpenAiCompatibleTranslator(
      apiUrl: server.url,
      model: 'chat-model',
      apiKey: key,
      tokenLimitParam: 'max_tokens',
      maxTokens: 128,
    );
    final messages = [
      {'role': 'user', 'content': 'Hello'},
      {'role': 'assistant', 'content': 'Hi'},
      {'role': 'user', 'content': 'How are you?'},
    ];
    expect(await translator.testChat(messages, CancelToken(), EventLog.silent()), 'Reply [redacted]');
    final sent = server.requests.single;
    expect(sent.path, '/v1/chat/completions');
    expect(sent.auth, 'Bearer $key');
    expect(sent.body['model'], 'chat-model');
    expect(sent.body['messages'], messages);
    expect(sent.body['max_tokens'], 128);
    expect(sent.body.containsKey('stream'), isFalse);
  });

  test('the SSE switch sends standard streaming JSON and publishes text before completion', () async {
    final api = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final finish = Completer<void>();
    addTearDown(() async {
      if (!finish.isCompleted) finish.complete();
      await api.close(force: true);
    });
    final served = api.first.then((req) async {
      final payload = jsonDecode(await utf8.decoder.bind(req).join()) as Map;
      expect(req.uri.path, '/v1/respond');
      expect(req.headers.value('accept'), 'text/event-stream');
      expect(req.headers.value('authorization'), 'Bearer fixture-stream-key');
      expect(payload['stream'], isTrue);
      expect(payload['top_p'], 0.5);
      req.response
        ..bufferOutput = false
        ..headers.contentType = ContentType('text', 'event-stream')
        ..write('data: {"choices":[{"delta":{"content":"First"}}]}\n\n');
      await req.response.flush();
      await finish.future;
      req.response.write('data: {"choices":[{"delta":{"content":" second"}}]}\n\ndata: [DONE]\n\n');
      await req.response.close();
    });
    final translator = OpenAiCompatibleTranslator(
      apiUrl: 'http://127.0.0.1:${api.port}/v1',
      apiKey: 'fixture-stream-key',
      model: 'example',
      chatPath: 'respond',
      streamChat: true,
      requestOptions: '{"top_p":0.5}',
    );
    final partials = <String>[];
    final first = Completer<String>();
    final reply = translator.testChat(
      [
        {'role': 'user', 'content': 'Hello'},
      ],
      CancelToken(),
      EventLog.silent(),
      onText: (text) {
        partials.add(text);
        if (!first.isCompleted) first.complete(text);
      },
    );
    expect(await first.future.timeout(const Duration(seconds: 5)), 'First');
    finish.complete();
    expect(await reply, 'First second');
    expect(partials, ['First', 'First second']);
    await served;
  });

  test('a reply that omits every bubble reports a distinct error', () async {
    server.handler = (body) => (200, chatReply('{}'));
    final translator = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'test-model', resendMissing: false);
    await expectLater(
      translator.translate(request([block('Hello')]), PluginContext(log: EventLog.silent())),
      throwsA(isA<NoTranslationsException>()),
    );
  });

  // The owner, 2026-12-08: "Key details" for an own key. DeepSeek's reply
  // as it came for the test key.
  test('DeepSeek: key details without setting up a request; list positions in field paths', () async {
    const reply = {
      'is_available': true,
      'balance_infos': [
        {'currency': 'CNY', 'total_balance': '99.79', 'granted_balance': '0.00', 'topped_up_balance': '99.79'},
        {'currency': 'USD', 'total_balance': '-0.00', 'granted_balance': '0.00', 'topped_up_balance': '-0.00'},
      ],
    };
    expect(deepSeekKeyStatus(reply).fields, {'Can be used': 'yes', 'Balance': '99.79 CNY'});
    expect(keyStatusValue(reply, 'balance_infos.1.currency'), 'USD');
    expect(keyStatusValue(reply, 'balance_infos.5.currency'), isNull);
    final config = PluginConfig.resolve(
      openAiCompatibleInfo.settings,
      {'api_url': 'https://api.deepseek.com', 'model': 'deepseek-flash'},
      secrets: {'api_key': 'sk-x'},
    );
    final query = openAiCompatibleKeyStatus(config)!;
    expect((query.host, query.hasKey), ('api.deepseek.com', true));
    expect(
      openAiCompatibleKeyStatus(
        PluginConfig.resolve(openAiCompatibleInfo.settings, {'api_url': 'http://localhost:1234/v1'}),
      ),
      isNull,
    );
    // A real key in CTS_DEEPSEEK_KEY: the real service.
    final key = Platform.environment['CTS_DEEPSEEK_KEY'];
    if (key == null) return;
    final live = PluginConfig.resolve(
      openAiCompatibleInfo.settings,
      {'api_url': 'https://api.deepseek.com/v1'},
      secrets: {'api_key': key},
    );
    final status = await openAiCompatibleKeyStatus(live)!.run();
    // ignore: avoid_print
    print('DeepSeek live: ${status.fields}');
    expect(status.fields!['Can be used'], 'yes');
  });
  // DeepSeek's deepseek-flash spent 3,400 of 3,500 answer tokens thinking on a
  // small screenshot; a page ran past the limit before any text (2026-12-08).
  test('thinking: off on DeepSeek by default, off as each server takes it, the server\'s own when asked', () {
    expect(thinkingFields('api.deepseek.com', 'auto'), {
      'thinking': {'type': 'disabled'},
    });
    expect(thinkingFields('api.deepseek.com', 'server'), isEmpty);
    expect(thinkingFields('api.openai.com', 'auto'), isEmpty, reason: 'auto touches only servers known to allow it');
    expect(thinkingFields('openrouter.ai', 'off'), {
      'reasoning': {'enabled': false},
    });
    expect(thinkingFields('127.0.0.1', 'off'), {
      'chat_template_kwargs': {'enable_thinking': false},
    });
  });

  test('an answer partly spent on thinking is told, with how many tokens', () {
    expect(thinkingWarning(null), isNull);
    expect(thinkingWarning({'completion_tokens': 142}), isNull);
    expect(
      thinkingWarning({
        'completion_tokens': 3542,
        'completion_tokens_details': {'reasoning_tokens': 3385},
      }),
      allOf(contains('3385 of 3542'), contains('"Thinking" to Off')),
    );
  });
  test('thinking off goes in the request, and the additional fields may set it otherwise', () async {
    final sent = <Map>[];
    server.handler = (body) {
      sent.add(body);
      return (200, chatReply('Привет'));
    };
    final messages = [
      {'role': 'user', 'content': 'Hello'},
    ];
    await OpenAiCompatibleTranslator(
      apiUrl: server.url,
      model: 'm',
      thinking: 'off',
    ).testChat(messages, CancelToken(), EventLog.silent());
    await OpenAiCompatibleTranslator(
      apiUrl: server.url,
      model: 'm',
      thinking: 'off',
      requestOptions: '{"chat_template_kwargs": null}',
    ).testChat(messages, CancelToken(), EventLog.silent());
    expect(sent.first['chat_template_kwargs'], {'enable_thinking': false});
    expect(sent.last.containsKey('chat_template_kwargs'), isFalse);
  });

  test('an answer used up by thinking says so, with what to change', () async {
    server.handler = (body) => (
      200,
      jsonEncode({
        'choices': [
          {
            'message': {'content': '', 'reasoning_content': 'We need to read the picture...'},
            'finish_reason': 'length',
          },
        ],
        'usage': {
          'completion_tokens': 4096,
          'completion_tokens_details': {'reasoning_tokens': 4096},
        },
      }),
    );
    final translator = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'm', resendMissing: false);
    await expectLater(
      translator.translate(request([block('Hello')]), PluginContext(log: EventLog.silent())),
      throwsA(
        isA<TranslationException>().having(
          (e) => e.message,
          'message',
          allOf(contains('thinking (4096 tokens)'), contains('"Thinking" to Off')),
        ),
      ),
    );
  });

  test('test chat preserves image parts and hides a key echoed in an image error', () async {
    const key = 'sk-synthetic-vision-test';
    const content = [
      {'type': 'text', 'text': 'Read this'},
      {
        'type': 'image_url',
        'image_url': {'url': 'data:image/png;base64,AA=='},
      },
    ];
    server.handler = (_) => (
      400,
      jsonEncode({
        'error': {'message': 'Image inputs are unsupported ($key)'},
      }),
    );
    final translator = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'test-model', apiKey: key);
    String? sentLog;
    late (int, String) responseLog;
    await expectLater(
      translator.testChat(
        [
          {'role': 'user', 'content': content},
        ],
        CancelToken(),
        EventLog.silent(),
        onRequest: (body) => sentLog = body,
        onResponse: (status, body) => responseLog = (status, body),
      ),
      throwsA(
        isA<TranslationException>()
            .having((e) => e.statusCode, 'HTTP status', 400)
            .having((e) => e.message, 'safe explanation', contains('Image inputs are unsupported ([redacted])')),
      ),
    );
    expect((server.requests.single.body['messages'] as List).single['content'], content);
    expect(sentLog, contains('POST ${server.url}chat/completions'));
    expect(sentLog, contains('[image data omitted]'));
    expect(sentLog, isNot(contains('AA==')));
    expect(responseLog.$1, 400);
    expect(responseLog.$2, contains('Image inputs are unsupported ([redacted])'));
  });

  test('own server appends a custom path and uses server defaults when model is empty', () async {
    server.handler = (_) => (200, chatReply('{"block_0": "x"}'));
    final translator = OpenAiCompatibleTranslator(
      apiUrl: server.url,
      model: ' ',
      chatPath: '/proxy/completions',
      requestOptions: '{"temperature": null, "max_completion_tokens": null, "max_tokens": 128}',
    );
    await translator.translate(request([block('a')]), PluginContext(log: EventLog.silent()));
    final sent = server.requests.single;
    expect(sent.path, '/v1/proxy/completions');
    expect(sent.body.keys, unorderedEquals(['messages', 'max_tokens']));
    expect(sent.body['max_tokens'], 128);
    expect(openAiCompatibleUri(server.url, '//other.example/path', 'models'), isNull);
  });

  test('own server requests models with its key and accepts IDs without metadata', () async {
    final api = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => api.close(force: true));
    final received = api.first;
    final config = PluginConfig.resolve(
      openAiCompatibleInfo.settings,
      {'api_url': 'http://127.0.0.1:${api.port}/gateway', 'models_path': 'catalog'},
      secrets: {'api_key': 'catalog-secret'},
    );
    final listing = openAiCompatibleModelCatalog(config)!.run();
    final req = await received;
    expect(req.method, 'GET');
    expect(req.uri.path, '/gateway/catalog');
    expect(req.headers.value(HttpHeaders.authorizationHeader), 'Bearer catalog-secret');
    req.response.write('{"data": [{"id": "default-vision"}, {"id": "test-model"}, {"name": "invalid"}]}');
    await req.response.close();
    expect((await listing).map((model) => model.id), ['default-vision', 'test-model']);
  });

  test('key details use the configured path and return only mapped, masked scalar values', () async {
    final api = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => api.close(force: true));
    final received = api.first;
    const key = '2';
    final config = PluginConfig.resolve(
      openAiCompatibleInfo.settings,
      {
        'api_url': 'http://127.0.0.1:${api.port}/gateway',
        RequestTemplate.keyStatusPathKey: '/credits',
        RequestTemplate.keyStatusFieldsKey:
            '{"Balance": "account.balance", "Label": "account.label", "Missing": "other"}',
      },
      secrets: {'api_key': key},
    );
    final query = openAiCompatibleKeyStatus(config)!;
    expect(query.custom, isTrue);
    expect(query.hasKey, isTrue);
    final status = query.run();
    final req = await received;
    expect(req.method, 'GET');
    expect(req.uri.path, '/gateway/credits');
    expect(req.headers.value(HttpHeaders.authorizationHeader), 'Bearer $key');
    req.response.write('{"account":{"balance":12.5,"label":"test $key","token":"secret"}}');
    await req.response.close();
    expect((await status).fields, {'Balance': '12.5', 'Label': 'test ***'});
    expect(RequestTemplate.parseKeyStatusFields('{"Leaked": "account.api_key"}'), isNull);
  });

  test('full HTTP templates drive translation, catalog and key status with the active key', () async {
    final api = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => api.close(force: true));
    const key = 'fixture-active-key';
    final seen = <String>[];
    api.listen((req) async {
      expect(req.headers.value('x-api-key'), key);
      seen.add('${req.method} ${req.uri}');
      final body = jsonDecode(await utf8.decoder.bind(req).join()) as Map;
      switch (req.uri.path) {
        case '/gateway/respond':
          expect(body['engine'], 'model-fixture');
          expect(body['turns'], isA<List>());
          req.response.statusCode = 201;
          req.response.write(
            jsonEncode({
              'result': {'text': '{"block_0": "Done"}'},
            }),
          );
        case '/gateway/catalog':
          expect(body['type'], 'chat');
          req.response.write('{"payload":[{"code":"custom-model","label":"Custom"}]}');
        case '/gateway/credits':
          expect(body['request'], 'balance');
          req.response.write('{"usage":{"left":240}}');
      }
      await req.response.close();
    });
    const chat = HttpRequestSpec(
      'PATCH respond?client=cts\nX-API-Key: {{api_key}}\n\n{"engine":{{model}},"turns":{{messages}}}',
      '{"statuses":[201],"text":"result.text"}',
    );
    const models = HttpRequestSpec(
      'POST catalog\nX-API-Key: {{api_key}}\n\n{"type":"chat"}',
      '{"items":"payload","id":"code","name":"label"}',
    );
    const status = HttpRequestSpec(
      'PUT credits\nX-API-Key: {{api_key}}\n\n{"request":"balance"}',
      '{"fields":{"Left":"usage.left"}}',
    );
    final base = 'http://127.0.0.1:${api.port}/gateway';
    final config = PluginConfig.resolve(
      openAiCompatibleInfo.settings,
      {
        'api_url': base,
        RequestTemplate.httpSettingKey: jsonEncode({
          'chat': chat.toJson(),
          'models': models.toJson(),
          'keyStatus': status.toJson(),
        }),
      },
      secrets: {'api_key': key},
    );
    final preview = EditableHttpRequest.parse(HttpOperation.chat, chat).prepare(base, key, {'messages': []}).preview;
    expect(preview, contains('PATCH $base/respond?client=cts'));
    expect(preview, isNot(contains(key)));
    expect(preview, isNot(contains('"engine"')));
    final translator = OpenAiCompatibleTranslator(
      apiUrl: base,
      model: 'model-fixture',
      apiKey: key,
      httpChat: chat,
      streamChat: true,
    );
    final blocks = [block('Source')];
    await translator.translate(request(blocks), PluginContext(log: EventLog.silent()));
    expect(blocks.single.translation, 'Done');
    expect((await openAiCompatibleModelCatalog(config)!.run()).single.id, 'custom-model');
    expect((await openAiCompatibleKeyStatus(config)!.run()).fields, {'Left': '240'});
    expect(seen, ['PATCH /gateway/respond?client=cts', 'POST /gateway/catalog', 'PUT /gateway/credits']);
    expect(
      () => EditableHttpRequest.parse(
        HttpOperation.chat,
        const HttpRequestSpec('GET //elsewhere.example/v1', '{"text":"x"}'),
      ),
      throwsFormatException,
    );
  });

  test('OpenRouter HTTP catalog retains metadata and accepts custom paths', () {
    const spec = HttpRequestSpec(
      'GET models',
      '{"items":"data","id":"id","name":"name","context_length":"limits.context"}',
    );
    final request = EditableHttpRequest.parse(HttpOperation.models, spec, openRouterModelDefaults: true);
    final models = request.decode(
      const HttpExchange(200, '''
        {"data":[{"id":"model","name":"Name","description":"Details",
          "created":1700000000,"context_length":16000,"limits":{"context":32000},
          "pricing":{"prompt":"0.00000015","completion":"0.00000060"},
          "architecture":{"input_modalities":["text","image"]}}]}
      '''),
      '',
    ) as List<CatalogModel>;
    final model = models.single;
    expect(model.name, 'Name');
    expect(model.description, 'Details');
    expect(model.contextLength, 32000);
    expect(model.promptPrice, closeTo(0.15, 0.000001));
    expect(model.completionPrice, closeTo(0.60, 0.000001));
    expect(model.created, DateTime.fromMillisecondsSinceEpoch(1700000000000, isUtc: true));
    expect(model.vision, isTrue);
  });

  test('request has the original prompt protocol; reply fills translations', () async {
    server.handler = (body) => (200, chatReply('```json\n{"block_0": "Привет!", "block_1": "Нет!"}\n```'));
    final t = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'test-model', apiKey: 'sk-test-123456789');
    final blocks = [block('Hello!'), block('No!')];
    await t.translate(request(blocks), PluginContext(log: EventLog.silent()));

    expect([for (final b in blocks) b.translation], ['Привет!', 'Нет!']);
    final r = server.requests.single;
    expect(r.path, '/v1/chat/completions');
    expect(r.auth, 'Bearer sk-test-123456789');
    expect(r.body['model'], 'test-model');
    expect(r.body['temperature'], 1.0);
    expect(r.body['max_completion_tokens'], 5000);
    final messages = (r.body['messages'] as List).cast<Map>();
    expect(((messages[0]['content'] as List).single as Map)['text'], llmSystemPrompt('English', 'Russian'));
    final userParts = (messages[1]['content'] as List).cast<Map>();
    expect(userParts, hasLength(1), reason: 'no page image unless the user enables it');
    expect(userParts.single['text'], llmUserPrompt('A comic about witches.', blocksToJson(blocks)));
  });

  test('page image is sent only when given; token parameter is configurable; no key, no header', () async {
    server.handler = (body) => (200, chatReply('{"block_0": "x"}'));
    final t = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'm', tokenLimitParam: 'max_tokens');
    await t.translate(
      request([block('a')], image: RgbImage.filled(8, 8, 200, 10, 10)),
      PluginContext(log: EventLog.silent()),
    );
    final r = server.requests.single;
    expect(r.auth, isNull);
    expect(r.body.containsKey('max_completion_tokens'), isFalse);
    expect(r.body['max_tokens'], 5000);
    final parts = ((r.body['messages'] as List)[1] as Map)['content'] as List;
    expect(((parts[1] as Map)['image_url'] as Map)['url'], startsWith('data:image/jpeg;base64,'));
  });

  test('HTTP errors are reported with the server message, without the key', () async {
    server.handler = (body) => (
      401,
      jsonEncode({
        'error': {'message': 'Invalid API key'},
      }),
    );
    final redactor = Redactor()..addSecret('sk-secret-abcdefgh');
    final sink = MemorySink(redactor);
    final t = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'm', apiKey: 'sk-secret-abcdefgh');
    await expectLater(
      t.translate(request([block('a')]), PluginContext(log: EventLog([sink]))),
      throwsA(
        isA<TranslationException>()
            .having((e) => e.message, 'message', contains('HTTP 401: Invalid API key'))
            .having((e) => e.kind, 'kind', TranslationErrorKind.auth),
      ),
    );
    expect(sink.lines.join('\n'), isNot(contains('sk-secret-abcdefgh')));
  });

  test('errors are sorted by kind; temporary ones are sent again', () async {
    Future<TranslationException> errorOf(OpenAiCompatibleTranslator t) async {
      try {
        await t.translate(request([block('a')]), PluginContext(log: EventLog.silent()));
      } on TranslationException catch (e) {
        return e;
      }
      throw StateError('no error');
    }

    OpenAiCompatibleTranslator make() => OpenAiCompatibleTranslator(
      apiUrl: server.url,
      model: 'm',
      retryDelays: const [Duration(milliseconds: 5), Duration(milliseconds: 5)],
    );

    for (final (status, message, kind) in [
      (401, 'Invalid API key', TranslationErrorKind.auth),
      (402, 'Insufficient credits', TranslationErrorKind.credits),
      (404, 'Not found', TranslationErrorKind.notFound),
      (400, 'foo/bar is not a valid model ID', TranslationErrorKind.notFound),
      (400, 'context too long', TranslationErrorKind.other),
    ]) {
      server.requests.clear();
      server.handler = (body) => (
        status,
        jsonEncode({
          'error': {'message': message},
        }),
      );
      final e = await errorOf(make());
      expect([e.kind, e.statusCode], [kind, status], reason: message);
      expect(server.requests, hasLength(1), reason: 'not sent again: $message');
    }
    expect(TranslationErrorKind.credits.stopsRun, isTrue);
    expect(TranslationErrorKind.badReply.stopsRun, isFalse);

    // A busy server is asked again and the page still gets translated.
    server.requests.clear();
    var calls = 0;
    server.handler = (body) => ++calls == 1 ? (503, '{}') : (200, chatReply('{"block_0": "Да"}'));
    final ok = [block('Yes')];
    await make().translate(request(ok), PluginContext(log: EventLog.silent()));
    expect(ok.single.translation, 'Да');
    expect(server.requests, hasLength(2));

    server.requests.clear();
    server.handler = (body) => (
      429,
      jsonEncode({
        'error': {'message': 'Rate limited'},
      }),
    );
    expect((await errorOf(make())).kind, TranslationErrorKind.rateLimit);
    expect(server.requests, hasLength(3), reason: 'first try and two retries');

    server.handler = (body) => (200, chatReply('Sorry, I cannot help with that.'));
    expect((await errorOf(make())).kind, TranslationErrorKind.badReply, reason: 'a reply without translations');
  });

  test('timeout, unreachable server and bad configuration', () async {
    server.handler = (body) => (200, chatReply('{}'));
    server.delay = const Duration(seconds: 3);
    final slow = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'm', timeout: const Duration(seconds: 1));
    await expectLater(
      slow.translate(request([block('a')]), PluginContext(log: EventLog.silent())),
      throwsA(
        isA<TranslationException>()
            .having((e) => e.message, 'message', contains('did not answer'))
            .having((e) => e.kind, 'kind', TranslationErrorKind.timeout),
      ),
    );

    final closed = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = closed.port;
    await closed.close();
    final down = OpenAiCompatibleTranslator(apiUrl: 'http://127.0.0.1:$port/v1', model: 'm');
    await expectLater(
      down.translate(request([block('a')]), PluginContext(log: EventLog.silent())),
      throwsA(
        isA<TranslationException>()
            .having((e) => e.message, 'message', contains('cannot connect'))
            .having((e) => e.kind, 'kind', TranslationErrorKind.network),
      ),
    );

    // The secure connection breaks off (an antivirus or a proxy in between).
    final cut = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(cut.close);
    cut.listen((s) => s.destroy());
    final broken = TypeMatcher<TranslationException>()
        .having((e) => e.message, 'message', contains('secure connection'))
        .having((e) => e.kind, 'kind', TranslationErrorKind.network);
    final https = OpenAiCompatibleTranslator(apiUrl: 'https://127.0.0.1:${cut.port}/v1', model: 'm');
    await expectLater(https.translate(request([block('a')]), PluginContext(log: EventLog.silent())), throwsA(broken));
    await expectLater(fetchOpenRouterModels(Uri.parse('https://127.0.0.1:${cut.port}/api/v1/models')), throwsA(broken));

    expect(
      () => OpenAiCompatibleTranslator(
        apiUrl: '',
        model: 'm',
      ).translate(request([block('a')]), PluginContext(log: EventLog.silent())),
      throwsA(isA<TranslationException>()),
    );
    expect(
      () => OpenAiCompatibleTranslator(
        apiUrl: server.url,
        model: ' ',
      ).translate(request([block('a')]), PluginContext(log: EventLog.silent())),
      throwsA(isA<TranslationException>()),
    );
  });

  test('cancellation stops a running request', () async {
    server.handler = (body) => (200, chatReply('{}'));
    server.delay = const Duration(seconds: 5);
    final cancel = CancelToken();
    final t = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'm');
    final f = t.translate(request([block('a')]), PluginContext(log: EventLog.silent(), cancel: cancel));
    Timer(const Duration(milliseconds: 200), cancel.cancel);
    await expectLater(f, throwsA(isA<CancelledException>()));
  });

  test('privacy depends on the server address', () {
    expect(privacyOfHost('localhost'), Privacy.local);
    expect(privacyOfHost('127.0.0.1'), Privacy.local);
    expect(privacyOfHost('[::1]'), Privacy.local);
    expect(privacyOfHost('192.168.1.20'), Privacy.lan);
    expect(privacyOfHost('10.0.0.5'), Privacy.lan);
    expect(privacyOfHost('172.20.1.1'), Privacy.lan);
    expect(privacyOfHost('my-pc.local'), Privacy.lan);
    expect(privacyOfHost('desktop'), Privacy.lan);
    expect(privacyOfHost('openrouter.ai'), Privacy.cloud);
    expect(privacyOfHost('8.8.8.8'), Privacy.cloud);
    final config = PluginConfig.resolve(openAiCompatibleInfo.settings, {'api_url': 'http://localhost:11434/v1'});
    expect(openAiCompatibleInfo.endpointFor(config), isNull);
    final cloud = PluginConfig.resolve(openAiCompatibleInfo.settings, {'api_url': 'https://openrouter.ai/api/v1'});
    expect(
      openAiCompatibleInfo.endpointFor(cloud)!.approvalKey('openai_compatible'),
      'openai_compatible@openrouter.ai',
    );
  });

  test('untranslatable blocks are skipped; mock goes through the JSON protocol', () async {
    final blocks = [block('Hello'), block('...'), block(''), block('Bye "now"')];
    final sent = await translateBlocks(MockTranslator(), request(blocks), PluginContext(log: EventLog.silent()));
    expect(sent, hasLength(2));
    expect([for (final b in blocks) b.translation], ['[ru] Hello', '', '', '[ru] Bye "now"']);
  });

  test('"Auto": the translator is told the language the scripts found', () async {
    server.handler = (body) => (200, chatReply('{"block_0": "a", "block_1": "b"}'));
    final t = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'm');
    String systemPrompt() =>
        (((server.requests.last.body['messages'] as List).first as Map)['content'] as List).single['text'] as String;
    TranslationRequest auto(List<TextBlock> blocks) =>
        TranslationRequest(blocks: blocks, sourceLanguage: Languages.auto, targetLanguage: 'English');

    await translateBlocks(
      t,
      auto([block('ダメ')..script = 'Japanese_vert', block('何')..script = 'Japanese']),
      PluginContext(log: EventLog.silent()),
    );
    expect(systemPrompt(), llmSystemPrompt('Japanese', 'English'));

    // Latin script does not tell the language.
    await translateBlocks(
      t,
      auto([block('Hola')..script = 'Latin', block('Adiós')..script = 'Latin']),
      PluginContext(log: EventLog.silent()),
    );
    expect(systemPrompt(), startsWith('You are an expert translator who translates text in any language to English.'));
  });

  test('who speaks goes to the translator, numbered as the blocks sent', () async {
    server.handler = (body) => (200, chatReply('{"block_0": "a", "block_1": "b"}'));
    final t = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'm');
    await translateBlocks(
      t,
      request([block('...'), block('I came')..speaker = Speaker.female, block('Me too')]),
      PluginContext(log: EventLog.silent()),
    );
    final user = (((server.requests.last.body['messages'] as List).last as Map)['content'] as List).first['text'];
    expect(
      user,
      contains(
        'Who speaks (use the grammatical gender that fits the speaker: verbs, adjectives): '
        'block_0: a woman.',
      ),
    );
    // Nobody told: the prompt of the original.
    await translateBlocks(t, request([block('I came'), block('Me too')]), PluginContext(log: EventLog.silent()));
    final plain = (((server.requests.last.body['messages'] as List).last as Map)['content'] as List).first['text'];
    expect(plain, isNot(contains('Who speaks')));
  });

  test('the bubbles asked once more keep their numbers: who speaks still names the right one', () async {
    final asked = <String>[];
    server.handler = (body) {
      asked.add(((((body['messages'] as List).last as Map)['content'] as List).first as Map)['text'] as String);
      return (200, chatReply(asked.length == 1 ? '{"block_0": "Я пришёл"}' : '{"block_1": "Я пришла"}'));
    };
    final t = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'm', retryDelays: const []);
    final blocks = [block('I came')..speaker = Speaker.male, block('I came too')..speaker = Speaker.female];
    await translateBlocks(t, request(blocks), PluginContext(log: EventLog.silent()));
    expect(asked.length, 2);
    // The woman is block_1 in the instructions, and so is her line.
    expect(asked.last, allOf(contains('block_1: a woman'), contains('"block_1": "I came too"')));
    expect(asked.last, isNot(contains('"block_0"')));
    expect([for (final b in blocks) b.translation], ['Я пришёл', 'Я пришла']);
  });

  test('every request goes into the history: what was sent, the answer as it came, what went wrong', () async {
    final kept = <HistoryEntry>[];
    final context = PluginContext(log: EventLog.silent(), page: 'p1.png', onHistory: kept.add);
    final t = OpenAiCompatibleTranslator(
      apiUrl: server.url,
      model: 'm',
      apiKey: 'sk-secret-key-123456',
      retryDelays: const [],
      info: openRouterInfo,
    );
    server.handler = (body) => (200, chatReply('{"block_0": "Привет"}'));
    await t.translate(request([block('Hello'), block('Bye')]), context);
    // block_1 had no answer: asked again, a second entry.
    expect([for (final e in kept) (e.again, e.blocks)], [(false, 2), (true, 1)]);
    final ok = kept.first;
    expect((ok.plugin, ok.model, ok.page, ok.blocks, ok.failed), ('openrouter', 'm', 'p1.png', 2, false));
    expect(ok.sent, allOf(startsWith('[system]\n'), contains('[user]\n'), contains('"block_0": "Hello"')));
    expect(ok.sent, isNot(contains('sk-secret')), reason: 'the key never goes into the history');
    expect(ok.reply, '{"block_0": "Привет"}');
    expect(ok.warnings, isNotEmpty, reason: 'block_1 had no answer');

    server.handler = (body) => (
      401,
      jsonEncode({
        'error': {'message': 'User not found.'},
      }),
    );
    await expectLater(t.translate(request([block('Hello')]), context), throwsA(isA<TranslationException>()));
    expect((kept.last.failed, kept.last.reply), (true, ''));
    expect(kept.last.error, contains('User not found'));
    expect(
      OpenAiCompatibleTranslator.sentText({
        'messages': [
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': 'Hi'},
              {
                'type': 'image_url',
                'image_url': {'url': 'data:...'},
              },
            ],
          },
        ],
      }),
      '[user]\nHi\n<image_url>',
    );
  });

  test('bubbles the answer left out are asked once more on their own; still none: marked, kept', () async {
    final kept = <HistoryEntry>[];
    final context = PluginContext(log: EventLog.silent(), page: 'p1.png', onHistory: kept.add);
    final asked = <String>[];
    var second = '{"block_1": "Пока"}';
    server.handler = (body) {
      final user = ((((body['messages'] as List).last as Map)['content'] as List).first as Map)['text'] as String;
      asked.add(user);
      return (200, chatReply(asked.length == 1 ? '{"block_0": "Привет", "block_2": "Ну"}' : second));
    };
    final t = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'm', retryDelays: const []);
    final blocks = [block('Hello'), block('Bye'), block('Well')];
    await t.translate(request(blocks), context);
    expect([for (final b in blocks) b.translation], ['Привет', 'Пока', 'Ну']);
    expect(blocks.any((b) => b.untranslated), isFalse);
    // Under its own number (who speaks names the blocks so).
    expect(asked.last, allOf(contains('"block_1": "Bye"'), isNot(contains('Hello'))), reason: 'only the missing one');
    expect([for (final e in kept) e.again], [false, true]);

    // Left out again: marked, the first answer stays.
    asked.clear();
    second = '{}';
    final more = [block('Hello'), block('Bye'), block('Well')];
    await t.translate(request(more), context);
    expect([for (final b in more) b.untranslated], [false, true, false]);
    expect(more[0].translation, 'Привет');

    // Turned off: one request only.
    asked.clear();
    final once = OpenAiCompatibleTranslator(
      apiUrl: server.url,
      model: 'm',
      retryDelays: const [],
      resendMissing: false,
    );
    final off = [block('Hello'), block('Bye'), block('Well')];
    await once.translate(request(off), context);
    expect(asked.length, 1);
    expect(off[1].untranslated, isTrue);
  });

  test('an answer that stopped at the length limit, or a provider error inside it: told, the reply kept', () async {
    final kept = <HistoryEntry>[];
    final context = PluginContext(log: EventLog.silent(), onHistory: kept.add);
    final t = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'm', retryDelays: const []);
    // OpenRouter sends blank lines while a model thinks; this one thought until the limit.
    final cut = jsonEncode({
      'choices': [
        {
          'message': {'content': null, 'reasoning': 'Let me think...'},
          'finish_reason': 'length',
        },
      ],
    });
    server.handler = (body) => (200, '\n         \n\n$cut');
    await expectLater(
      t.translate(request([block('Hello')]), context),
      throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', TranslationErrorKind.cutOff)),
    );
    expect(kept.last.reply, cut, reason: 'what came, for the history');

    // Cut off in the middle of the JSON (no closing brace): the same, and not
    // sent once more as if bubbles were left out.
    server.requests.clear();
    final half = jsonEncode({
      'choices': [
        {
          'message': {'content': '{"block_0": "Привет", "block_1": "Пок'},
          'finish_reason': 'length',
        },
      ],
    });
    server.handler = (body) => (200, half);
    await expectLater(
      t.translate(request([block('Hello'), block('Bye')]), context),
      throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', TranslationErrorKind.cutOff)),
    );
    expect(server.requests.length, 1, reason: 'no second request');

    server.handler = (body) => (
      200,
      jsonEncode({
        'choices': [
          {
            'error': {'code': 502, 'message': 'Upstream error'},
            'finish_reason': 'error',
          },
        ],
      }),
    );
    await expectLater(
      t.translate(request([block('Hello')]), context),
      throwsA(
        isA<TranslationException>()
            .having((e) => e.kind, 'kind', TranslationErrorKind.server)
            .having((e) => e.message, 'message', contains('Upstream error')),
      ),
    );
  });

  test('several pages in a request: a longer answer is asked for, unless the length was set by hand', () async {
    TranslationRequest pages(List<String> keys) => TranslationRequest(
      blocks: [for (final _ in keys) block('Hi')],
      sourceLanguage: 'English',
      targetLanguage: 'Russian',
      keys: keys,
    );
    String reply(List<String> keys) => chatReply(jsonEncode({for (final k in keys) k: 'Привет'}));
    final context = PluginContext(log: EventLog.silent());
    final two = ['01-001', '01-002', '02-001'], one = ['01-001', '01-002'];

    server.handler = (body) => (200, reply(two));
    final t = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'm');
    await t.translate(pages(two), context);
    expect(server.requests.last.body['max_completion_tokens'], llmBatchMaxTokens);

    server.handler = (body) => (200, reply(one));
    await t.translate(pages(one), context);
    expect(server.requests.last.body['max_completion_tokens'], llmDefaultMaxTokens);

    server.handler = (body) => (200, reply(two));
    await OpenAiCompatibleTranslator(apiUrl: server.url, model: 'm', maxTokens: 8000).translate(pages(two), context);
    expect(server.requests.last.body['max_completion_tokens'], 8000);

    // A server with a lower cap refuses 16000: asked once more with 5000.
    server.requests.clear();
    server.handler = (body) => body['max_completion_tokens'] == llmBatchMaxTokens
        ? (
            400,
            jsonEncode({
              'error': {'message': 'Invalid max_tokens value, the valid range of max_tokens is [1, 8192]'},
            }),
          )
        : (200, reply(two));
    final blocks = pages(two);
    await t.translate(blocks, context);
    expect(
      [for (final r in server.requests) r.body['max_completion_tokens']],
      [llmBatchMaxTokens, llmDefaultMaxTokens],
    );
    expect(blocks.blocks.every((b) => b.translation == 'Привет'), isTrue);
  });

  test('each answered request is counted: tokens and cost from the reply, else estimated', () async {
    final counted = <ServiceUsage>[];
    final context = PluginContext(log: EventLog.silent(), onUsage: counted.add);
    server.handler = (body) => (
      200,
      jsonEncode({
        'choices': [
          {
            'message': {'content': '{"block_0": "Привет"}'},
          },
        ],
        'usage': {'prompt_tokens': 812, 'completion_tokens': 9, 'total_tokens': 821, 'cost': 0.000231},
      }),
    );
    final t = OpenAiCompatibleTranslator(apiUrl: server.url, model: 'deepseek/deepseek-chat-v3.1');
    await t.translate(request([block('Hello')]), context);
    final u = counted.single;
    expect((u.plugin, u.host, u.model), ('openai_compatible', '127.0.0.1', 'deepseek/deepseek-chat-v3.1'));
    expect((u.requests, u.inputTokens, u.outputTokens, u.cost, u.estimated), (1, 812, 9, 0.000231, false));

    // A local server without `usage`: about 4 characters per token.
    server.handler = (body) => (200, chatReply('{"block_0": "Привет"}'));
    await t.translate(request([block('Hello')]), context);
    final e = counted.last;
    expect(e.estimated, isTrue);
    expect(e.cost, isNull);
    expect(e.inputTokens, greaterThan(100));
    expect(e.outputTokens, 6);

    // Failed requests cost nothing and are not counted.
    server.handler = (body) => (401, jsonEncode({'error': 'no'}));
    await expectLater(t.translate(request([block('Hello')]), context), throwsA(isA<TranslationException>()));
    expect(counted, hasLength(2));
  });

  test('OpenRouter key status: only for openrouter.ai, parsed from GET /key', () async {
    PluginConfig config(String url, {String? key}) =>
        PluginConfig.resolve(openAiCompatibleInfo.settings, {'api_url': url}, secrets: {'api_key': ?key});
    expect(openAiCompatibleInfo.keyStatus!(config('http://localhost:11434/v1')), isNull);
    expect(openAiCompatibleInfo.keyStatus!(config('http://localhost:11434/v1')), isNull);
    // DeepSeek has its own (its balance).
    expect(openAiCompatibleInfo.keyStatus!(config('https://api.deepseek.com/v1'))?.host, 'api.deepseek.com');
    final query = openAiCompatibleInfo.keyStatus!(config('https://openrouter.ai/api/v1/', key: 'sk-or-1'))!;
    expect((query.host, query.hasKey), ('openrouter.ai', true));
    expect(openAiCompatibleInfo.keyStatus!(config('https://openrouter.ai/api/v1'))!.hasKey, isFalse);

    final keyServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => keyServer.close(force: true));
    final seen = <(String, String, String?)>[];
    var status = 200;
    keyServer.listen((req) async {
      seen.add((req.method, req.uri.path, req.headers.value('authorization')));
      req.response
        ..statusCode = status
        ..headers.contentType = ContentType.json
        ..write(
          status == 200
              ? jsonEncode({
                  'data': {
                    'label': 'sk-or-v1-0e6...1c4',
                    'limit': 1,
                    'limit_reset': null,
                    'limit_remaining': 0.874,
                    'usage': 0.126,
                    'usage_daily': 0.011,
                    'usage_weekly': 0.05,
                    'usage_monthly': 0.126,
                    'is_free_tier': false,
                    'free_model_daily_requests': {'used': 3, 'limit': 50, 'remaining': 47},
                  },
                })
              : jsonEncode({
                  'error': {'message': 'User not found.'},
                }),
        );
      await req.response.close();
    });
    final uri = Uri.parse('http://127.0.0.1:${keyServer.port}/api/v1/key');
    final s = await fetchOpenRouterKeyStatus(uri, 'sk-or-secret');
    expect(seen.single, ('GET', '/api/v1/key', 'Bearer sk-or-secret'));
    expect((s.limit, s.remaining, s.used, s.usedToday, s.usedThisMonth), (1.0, 0.874, 0.126, 0.011, 0.126));
    expect(s.limitReset, isNull);
    expect((s.freeRequestsToday, s.freeRequestsLimit, s.freeRequestsLeft), (3, 50, 47));
    expect((s.label, s.freeTier), ('sk-or-v1-0e6...1c4', false));

    status = 401;
    await expectLater(
      fetchOpenRouterKeyStatus(uri, 'sk-or-secret'),
      throwsA(
        isA<TranslationException>()
            .having((e) => e.kind, 'kind', TranslationErrorKind.auth)
            .having((e) => e.message, 'message', allOf(contains('User not found'), isNot(contains('sk-or-secret')))),
      ),
    );

    // No limit of its own, but a monthly budget.
    final budget = parseOpenRouterKeyStatus({
      'limit': null,
      'limit_remaining': null,
      'usage': 2.5,
      'effective_budget': {'limit_usd': 10, 'spend_usd': 2.5, 'remaining_usd': 7.5, 'reset_interval': 'monthly'},
    });
    expect((budget.limit, budget.remaining, budget.limitReset), (10.0, 7.5, LimitReset.monthly));
    final unlimited = parseOpenRouterKeyStatus({'limit': null, 'usage': 0});
    expect((unlimited.limit, unlimited.remaining, unlimited.freeRequestsLimit), (null, null, null));
    expect((unlimited.label, unlimited.freeTier), ('', null));
  });

  test('the models of OpenRouter: listed without the key, prices per million tokens, text answers only', () async {
    PluginConfig config(String url) =>
        PluginConfig.resolve(openAiCompatibleInfo.settings, {'api_url': url}, secrets: {'api_key': 'sk-or-1'});
    expect(openAiCompatibleInfo.modelCatalog!(config('http://localhost:11434/v1'))?.host, 'localhost');
    final query = openAiCompatibleInfo.modelCatalog!(config('https://openrouter.ai/api/v1/'))!;
    expect((query.host, query.settingKey), ('openrouter.ai', 'model'));
    expect(openAiCompatibleInfo.modelCatalog!(config(' ')), isNull, reason: 'own server with no address');
    // The OpenRouter translator: no address to set, the list, the key details and the key page.
    final own = PluginConfig.resolve(openRouterInfo.settings, {}, secrets: {'api_key': 'sk-or-1'});
    expect(openRouterInfo.settings.map((f) => f.key), [
      'model',
      'api_key',
      'pages_per_request',
      'resend_missing',
      llmStreamSetting.key,
      'temperature',
      'max_tokens',
      'timeout',
      'chat_path',
      'models_path',
      llmThinkingSetting.key,
      'request_options',
      'comic_prompt',
      RequestTemplate.httpSettingKey,
      RequestTemplate.keyStatusPathKey,
      RequestTemplate.keyStatusFieldsKey,
    ]);
    expect(
      [
        for (final f in openRouterInfo.settings)
          if (f.advanced) f.key,
      ],
      [
        'temperature',
        'max_tokens',
        'timeout',
        'chat_path',
        'models_path',
        'request_options',
        'comic_prompt',
        RequestTemplate.httpSettingKey,
      ],
    );
    expect(openRouterInfo.modelCatalog!(own)!.host, 'openrouter.ai');
    expect((openRouterInfo.keyStatus!(own)!.host, openRouterInfo.keyStatus!(own)!.hasKey), ('openrouter.ai', true));
    expect(openRouterInfo.endpointFor(own)!.approvalKey('openrouter'), 'openrouter@openrouter.ai');
    expect(openRouterInfo.keyUrl, startsWith('https://openrouter.ai/'));

    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    final seen = <(String, String?)>[];
    server.listen((req) async {
      seen.add((req.uri.path, req.headers.value('authorization')));
      req.response
        ..headers.contentType = ContentType.json
        ..write(
          jsonEncode({
            'data': [
              {
                'id': 'google/gemma-3-27b-it:free',
                'name': 'Google: Gemma 3 27B (free)',
                'created': 1741756359,
                'context_length': 131072,
                'architecture': {
                  'input_modalities': ['text', 'image'],
                  'output_modalities': ['text'],
                },
                'pricing': {'prompt': '0', 'completion': '0'},
              },
              {
                'id': 'openai/gpt-4.1-mini',
                'name': 'OpenAI: GPT-4.1 Mini',
                'context_length': 1047576,
                'architecture': {'modality': 'text+image->text'},
                'pricing': {'prompt': '0.0000004', 'completion': '0.0000016'},
              },
              {
                'id': 'openrouter/auto',
                'architecture': {
                  'input_modalities': ['text'],
                  'output_modalities': ['text'],
                },
                'pricing': {'prompt': '-1', 'completion': '-1'},
              },
              {
                'id': 'some/image-maker',
                'architecture': {
                  'input_modalities': ['text'],
                  'output_modalities': ['image'],
                },
                'pricing': {'prompt': '0.000001', 'completion': '0.00004'},
              },
            ],
          }),
        );
      await req.response.close();
    });
    final models = await fetchOpenRouterModels(Uri.parse('http://127.0.0.1:${server.port}/api/v1/models'));
    expect(seen.single, ('/api/v1/models', null), reason: 'the key does not go along');
    expect([for (final m in models) m.id], ['google/gemma-3-27b-it:free', 'openai/gpt-4.1-mini', 'openrouter/auto']);
    final (gemma, gpt, auto) = (models[0], models[1], models[2]);
    expect((gemma.free, gemma.vision, gemma.contextLength, gemma.created!.year), (true, true, 131072, 2025));
    expect((gpt.free, gpt.vision), (false, true));
    expect(gpt.promptPrice, closeTo(0.4, 1e-9));
    expect(gpt.completionPrice, closeTo(1.6, 1e-9));
    expect((auto.promptPrice, auto.free, auto.vision), (null, false, false));
  });

  test('the pictures of a request as they went, for the history', () {
    final payload = {
      'messages': [
        {'role': 'system', 'content': 'translate'},
        {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': 'read'},
            {
              'type': 'image_url',
              'image_url': {
                'url': 'data:image/jpeg;base64,${base64Encode([1, 2, 3])}',
              },
            },
            {
              'type': 'image_url',
              'image_url': {
                'url': 'data:image/png;base64,${base64Encode([4, 5])}',
              },
            },
            {
              'type': 'image_url',
              'image_url': {'url': 'https://example.com/a.png'},
            },
          ],
        },
      ],
    };
    final pictures = OpenAiCompatibleTranslator.sentPictures(payload);
    expect([for (final p in pictures) p.extension], ['jpg', 'png']);
    expect(pictures.first.bytes, [1, 2, 3]);
  });
}

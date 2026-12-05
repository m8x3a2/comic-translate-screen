// "Chat site in a browser": the plugins ask through PluginContext.webChat
// (the program's window); here a fake site answers.

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:test/test.dart';

void main() {
  final asks = <WebChatAsk>[];
  late List<Object> answers;
  final history = <HistoryEntry>[];

  setUp(() {
    asks.clear();
    history.clear();
  });

  PluginContext context({bool browser = true}) => PluginContext(
    log: EventLog.silent(),
    page: 'p1.png',
    onHistory: (e) async => history.add(e),
    webChat: browser
        ? (ask, cancel) async {
            asks.add(ask);
            final a = answers.removeAt(0);
            if (a is Exception) throw a;
            return a as String;
          }
        : null,
  );

  PluginConfig config(PluginInfo info, [Map<String, Object?> values = const {}]) =>
      PluginConfig.resolve(info.settings, values);

  List<TextBlock> blocks() => [
    TextBlock(xyxy: const BBox(10, 10, 60, 40)),
    TextBlock(xyxy: const BBox(70, 10, 120, 40)),
  ];
  final page = RgbImage.filled(200, 60, 255, 255, 255);

  test('the window hides while it works unless the user turned that off (a new window over the game, '
      'after the last one was closed, 2026-12-05)', () {
    for (final info in [webChatOcrInfo, webChatTranslatorInfo]) {
      expect(WebChatSettings(config(info)).hideWindow, isTrue, reason: info.id);
      expect(WebChatSettings(config(info, {'hide_window': false})).hideWindow, Platform.isAndroid, reason: info.id);
    }
  });

  test('reading and translating in one message: the sheet goes as a picture, the answer fills the bubbles', () async {
    answers = ['Sure!\n[01-001] こんにちは --> Привет\n[01-002] さようなら --> Пока'];
    final b = blocks();
    await WebChatOcr(config(webChatOcrInfo, {'profile': 'clean', 'browser': 'own'})).recognizePages(
      [OcrPage(page, b)],
      sourceLanguage: 'Japanese',
      translation: const ReadingTranslation(targetLanguage: 'Russian'),
      context: context(),
    );
    expect([for (final x in b) x.text], ['こんにちは', 'さようなら']);
    expect([for (final x in b) x.translation], ['Привет', 'Пока']);
    final ask = asks.single;
    expect(ask.recipeId, 'google_ai_mode');
    expect(ask.profile, WebProfile.clean);
    expect(ask.browser, WebBrowser.own);
    expect(ask.images, hasLength(1));
    expect(ask.images.single.sublist(1, 4), 'PNG'.codeUnits);
    expect(ask.prompt, contains('Labels: [01-001] [01-002]'));
    expect(ask.prompt, contains('into Russian'));
    expect(ask.page, 'p1.png');
    // The site the permission was given for goes with the question: the
    // program sends only there.
    expect(ask.host, 'https://www.google.com');
    expect(ask.recipients, ['https://www.google.com']);
    expect(history.single.host, 'https://www.google.com');
    expect(history.single.image, isTrue);
  });

  test('a bubble the answer left out is asked for again on its own', () async {
    answers = ['[01-001] こんにちは --> Привет', '[01-002] さようなら --> Пока'];
    final b = blocks();
    await WebChatOcr(config(webChatOcrInfo)).recognizePages(
      [OcrPage(page, b)],
      sourceLanguage: 'Japanese',
      translation: const ReadingTranslation(targetLanguage: 'Russian'),
      context: context(),
    );
    expect(asks, hasLength(2));
    expect(asks.last.prompt, contains('Labels: [01-002]'));
    expect(asks.last.prompt, isNot(contains('[01-001]')));
    expect(b.last.translation, 'Пока');
    expect(history.last.again, isTrue);
  });

  test('without the program window (the command line) the user is told so', () async {
    answers = [];
    await expectLater(
      WebChatOcr(config(webChatOcrInfo))
          .recognize(page, blocks(), sourceLanguage: 'Japanese', context: context(browser: false)),
      throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', TranslationErrorKind.config)),
    );
  });

  test('a check the user did not pass reaches the step as it is, and the history keeps it', () async {
    answers = [TranslationException('the site asks to pass a check', kind: TranslationErrorKind.config)];
    await expectLater(
      WebChatOcr(config(webChatOcrInfo)).recognize(page, blocks(), sourceLanguage: 'Japanese', context: context()),
      throwsA(isA<TranslationException>().having((e) => e.message, 'message', contains('check'))),
    );
    expect(history.single.error, contains('check'));
  });

  test('translating text: labelled lines out, translations in; the page picture goes when asked', () async {
    final b = [
      TextBlock(xyxy: const BBox(0, 0, 10, 10), text: 'Hello!'),
      TextBlock(xyxy: const BBox(0, 20, 10, 30)),
      TextBlock(xyxy: const BBox(0, 40, 10, 50), text: 'Run, *now*!'),
    ];
    answers = ['```\n[01-001] Привет!\n[01-003] Беги, *сейчас*!\n```'];
    await WebChatTranslator(config(webChatTranslatorInfo)).translate(
      TranslationRequest(
        blocks: b,
        sourceLanguage: 'English',
        targetLanguage: 'Russian',
        pageImage: RgbImage.filled(3200, 1600, 255, 255, 255),
      ),
      context(),
    );
    final ask = asks.single;
    expect(ask.prompt, contains('[01-001] Hello!'));
    expect(ask.prompt, contains('[01-003] Run, *now*!'));
    expect(ask.prompt, isNot(contains('[01-002]')), reason: 'a block without text is not sent');
    expect(ask.images, hasLength(1));
    final picture = ImageCodec.decode(ask.images.single);
    expect((picture.width, picture.height), (1600, 800), reason: 'made smaller');
    expect(b[0].translation, 'Привет!');
    expect(b[1].translation, isEmpty);
    expect(b[2].translation, 'Беги, сейчас!');
    expect(b[2].style?.runs, isNotEmpty, reason: 'the starred word is bold');
    expect(b.any((x) => x.untranslated), isFalse);
  });

  test('several pages in one message: the lines of each by its label, the pictures of all the pages', () async {
    expect(webChatTranslatorInfo.field('pages_per_request'), isNotNull, reason: 'the app reads it');
    expect(config(webChatTranslatorInfo).value<int>('pages_per_request'), 1, reason: 'one page unless asked');
    final page2 = [TextBlock(xyxy: const BBox(0, 0, 10, 10), text: 'Who are you?')];
    final page3 = [
      TextBlock(xyxy: const BBox(0, 0, 10, 10), text: 'Taro.'),
      TextBlock(xyxy: const BBox(0, 20, 10, 30), text: 'Again?'),
    ];
    answers = ['[02-001] Ты кто?\n[03-001] Таро.\n[03-002] Опять?'];
    await translatePack(
      WebChatTranslator(config(webChatTranslatorInfo, {'pages_per_request': 2})),
      [
        PackPage(2, page2, image: RgbImage.filled(100, 160, 255, 255, 255)),
        PackPage(3, page3, image: RgbImage.filled(100, 160, 255, 255, 255)),
      ],
      context(),
      sourceLanguage: 'English',
      targetLanguage: 'Russian',
    );
    final ask = asks.single;
    expect(ask.prompt, allOf(contains('[02-001] Who are you?'), contains('[03-002] Again?')));
    expect(ask.images, hasLength(2));
    expect([page2[0].translation, page3[0].translation, page3[1].translation], ['Ты кто?', 'Таро.', 'Опять?']);
  });

  test(
    '"Continue in the open chat": the instruction once, then the lines; a chat that forgot it gets it again',
    () async {
      final t = WebChatTranslator(config(webChatTranslatorInfo, {'keep_page': true}));
      TranslationRequest request(String text, {String target = 'Russian'}) => TranslationRequest(
        blocks: [TextBlock(xyxy: const BBox(0, 0, 10, 10), text: text)],
        sourceLanguage: 'English',
        targetLanguage: target,
      );
      answers = ['[01-001] Один', '[01-001] Два', 'What lines?', '[01-001] Три', '[01-001] Uno'];
      await t.translate(request('One'), context());
      await t.translate(request('Two'), context());
      expect(asks[0].prompt.length, greaterThan(asks[1].prompt.length * 2), reason: 'the second: the lines alone');
      expect(asks[1].prompt, contains('exactly as before'));
      expect(asks[1].prompt, contains('[01-001] Two'));
      // A new chat (the instruction forgotten): the lines got nothing, the whole message goes once more.
      final three = request('Three');
      await t.translate(three, context());
      expect(asks[2].prompt, contains('exactly as before'));
      expect(asks[3].prompt, isNot(contains('exactly as before')));
      expect(asks[3].prompt, contains('[01-001] Three'));
      expect(three.blocks.single.translation, 'Три');
      // Another language: another instruction, whole.
      await t.translate(request('One', target: 'Spanish'), context());
      expect(asks[4].prompt, isNot(contains('exactly as before')));
      expect(asks[4].prompt, contains('Spanish'));
      // Without "Continue in the open chat" every question is whole.
      asks.clear();
      answers = ['[01-001] Один', '[01-001] Два'];
      final plain = WebChatTranslator(config(webChatTranslatorInfo));
      await plain.translate(request('One'), context());
      await plain.translate(request('Two'), context());
      expect(asks.every((a) => !a.prompt.contains('exactly as before')), isTrue);
    },
  );

  test('several pages in one request keep their labels; an answer with nothing is an error', () async {
    final b = [
      TextBlock(xyxy: const BBox(0, 0, 10, 10), text: 'One'),
      TextBlock(xyxy: const BBox(0, 0, 10, 10), text: 'Two'),
    ];
    answers = ['[02-005] Один\n[03-001] Два'];
    await WebChatTranslator(config(webChatTranslatorInfo)).translate(
      TranslationRequest(blocks: b, sourceLanguage: 'English', targetLanguage: 'Russian', keys: ['02-005', '03-001']),
      context(),
    );
    expect([for (final x in b) x.translation], ['Один', 'Два']);
    answers = ['I cannot help with that.', 'Still no.'];
    final again = [TextBlock(xyxy: const BBox(0, 0, 10, 10), text: 'Three')];
    await expectLater(
      WebChatTranslator(
        config(webChatTranslatorInfo),
      ).translate(TranslationRequest(blocks: again, sourceLanguage: 'English', targetLanguage: 'Russian'), context()),
      throwsA(isA<NoTranslationsException>()),
    );
    expect(again.single.untranslated, isTrue);
  });

  test('every recipe of the program: its file, its site as the permission names it, nothing beyond it', () {
    for (final MapEntry(key: id, value: known) in builtInWebRecipes.entries) {
      final r = WebRecipe.parse(
        File('../../apps/comic_translate/assets/web_chat/recipes/$id$webRecipeExtension').readAsStringSync(),
      );
      expect(r.id, id);
      expect(r.host, known.host, reason: id);
      expect(r.recipientLabel, known.recipients, reason: id);
      expect(r.images, known.images, reason: '$id: told before a picture goes');
      expect(r.sendsOnlyTo(r.recipients), isNull, reason: id);
      expect(webRecipeSetting.options.keys, contains(id));
    }
    // DeepSeek signs in through Google: its sign-in is transferred.
    final deepseek = WebRecipe.parse(
      File('../../apps/comic_translate/assets/web_chat/recipes/deepseek$webRecipeExtension').readAsStringSync(),
    );
    expect(deepseek.session?.localStorage, ['userToken']);
  });

  test('the permission to send is asked for the exact address of the recipe', () async {
    expect(webChatOcrInfo.endpointFor(config(webChatOcrInfo))?.host, 'https://www.google.com');
    final dir = await Directory.systemTemp.createTemp('cts_recipe_');
    addTearDown(() => dir.delete(recursive: true));
    final own = File('${dir.path}/mine$webRecipeExtension')
      ..writeAsStringSync('''{"format": "cts-web-recipe", "version": 1, "id": "mine", "name": "Mine",
        "start": "https://chat.example.org/", "steps": [{"do": "send", "press": "Enter"}, {"do": "read"}]}''');
    expect(
      webChatTranslatorInfo.endpointFor(config(webChatTranslatorInfo, {'recipe_file': own.path}))?.host,
      'https://chat.example.org',
    );
    expect(WebChatSettings(config(webChatTranslatorInfo, {'recipe_file': own.path})).host, 'https://chat.example.org');
    // Windows (WebView2) and Android (the system's WebView).
    expect(webChatTranslatorInfo.platforms, {PlatformId.windows, PlatformId.android});
    expect(webChatOcrInfo.platforms, {PlatformId.windows, PlatformId.android});
  });
}

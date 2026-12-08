// The Screen Translator's reading against a local server that stands for the
// model that sees pictures and for the text translator (2026-11-27): how many
// requests go, what they carry (a picture or text), how the answers come
// back to their frames and blocks, why nothing is shown, and what a change of
// the settings does. The frames are drawn here: dark boxes on white are the
// "text", found by a detector of dark boxes.
//
// The model's requests are made of pictures (OpenCV cuts and encodes them):
// the tests that send pictures need the native OpenCV of dartcv4 (built by
// its hook on Windows and in CI).

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/screen/screen_mode.dart';
import 'package:comic_translate/screen/screen_native.dart';
import 'package:comic_translate/screen/screen_pipeline.dart';
import 'package:comic_translate/screen/screen_session.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_plugins.dart';

/// Finds the dark boxes of a picture (the "text" of the frames drawn here).
class _BoxDetector implements TextDetector {
  @override
  PluginInfo get info => fakeInfo('box_det', PluginKind.detector);

  @override
  Future<List<TextBlock>> detect(RgbImage image, PluginContext context) async => [
    for (final box in darkBoxes(image)) TextBlock(xyxy: box, lines: [TextLine.box(box)]),
  ];

  @override
  Future<void> dispose() async {}
}

/// The boxes of dark pixels of [image] (4-connected).
List<BBox> darkBoxes(RgbImage image) {
  final w = image.width, h = image.height;
  final seen = Uint8List(w * h);
  bool dark(int x, int y) => image.data[image.offset(x, y)] < 100;
  final boxes = <BBox>[];
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (seen[y * w + x] == 1 || !dark(x, y)) continue;
      var x1 = x, y1 = y, x2 = x, y2 = y;
      final todo = [(x, y)];
      seen[y * w + x] = 1;
      while (todo.isNotEmpty) {
        final (px, py) = todo.removeLast();
        if (px < x1) x1 = px;
        if (px > x2) x2 = px;
        if (py < y1) y1 = py;
        if (py > y2) y2 = py;
        for (final (nx, ny) in [(px + 1, py), (px - 1, py), (px, py + 1), (px, py - 1)]) {
          if (nx < 0 || ny < 0 || nx >= w || ny >= h || seen[ny * w + nx] == 1 || !dark(nx, ny)) continue;
          seen[ny * w + nx] = 1;
          todo.add((nx, ny));
        }
      }
      boxes.add(BBox(x1, y1, x2 + 1, y2 + 1));
    }
  }
  return boxes;
}

/// The plugins of these tests: the fakes, the dark boxes, and the real "own
/// server" translator and reading (in the worker too: a top-level function).
PluginRegistry screenRegistry() => fakeRegistry()
  ..register(PluginFactory<TextDetector>(fakeInfo('box_det', PluginKind.detector), (c, e) async => _BoxDetector()))
  ..register(openAiCompatibleFactory)
  ..register(openAiCompatibleOcrFactory);

/// A white frame with dark [boxes].
RgbImage frame(List<BBox> boxes, {int width = 240, int height = 160}) {
  final image = RgbImage.filled(width, height, 255, 255, 255);
  for (final b in boxes) {
    for (var y = b.y1; y < b.y2; y++) {
      for (var x = b.x1; x < b.x2; x++) {
        image.data.fillRange(image.offset(x, y), image.offset(x, y) + 3, 20);
      }
    }
  }
  return image;
}

/// One request the local server got.
class Asked {
  Asked(this.server, this.model, this.prompt, this.images);

  /// Which server (0: the first).
  final int server;
  final String model;
  final String prompt;

  /// The pictures it carried (`image_url` parts with PNG data).
  final int images;

  /// A reading (labels of pieces of pictures), not a translation of text.
  bool get reading => prompt.contains('Labels: ');
  bool get onlyTranslation => reading && prompt.contains('only its translation');
  bool get readAndTranslate => reading && prompt.contains('-->');
  bool get readOnly => reading && !onlyTranslation && !readAndTranslate;
  List<String> get labels => prompt.split('Labels: ').last.split('\n').first.trim().split(' ');

  /// The texts the translator was asked to translate (key → text).
  Map<String, String> get texts => {
    for (final m in RegExp(r'"(block_\d+|\d\d-\d\d\d)": "([^"]*)"').allMatches(prompt)) m[1]!: m[2]!,
  };
}

/// Translations of the fake languages: the model's name goes along, so a
/// change of model shows.
String tr(String text, String model) =>
    switch (text) {
      'HELLO' => 'ПРИВЕТ',
      'BYE' => 'ПОКА',
      'こんにちは' => 'Здравствуйте',
      'ありがとう' => 'Спасибо',
      _ => 'перевод $text',
    } +
    (model == 'vision-model' || model == 'text-model' ? '' : ' ($model)');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late AppServices services;
  late ProviderContainer container;
  final servers = <HttpServer>[];
  final asked = <Asked>[];

  /// What the model read for each label (else HELLO).
  var texts = <String, String>{};

  /// The model's own answer to a reading, when set (null: as [texts] say).
  String? Function(Asked a)? reply;

  /// The translator's answer (null: [tr] of each text).
  Map<String, String>? Function(Asked a)? translated;

  String answerTo(Asked a) {
    if (!a.reading) {
      final own = translated?.call(a);
      return jsonEncode(own ?? {for (final e in a.texts.entries) e.key: tr(e.value, a.model)});
    }
    final own = reply?.call(a);
    if (own != null) return own;
    return [
      for (final l in a.labels)
        if (a.onlyTranslation)
          '$l ${tr(texts[l] ?? 'HELLO', a.model)}'
        else if (a.readAndTranslate)
          '$l ${texts[l] ?? 'HELLO'} --> ${tr(texts[l] ?? 'HELLO', a.model)}'
        else
          '$l ${texts[l] ?? 'HELLO'}',
    ].join('\n');
  }

  Future<HttpServer> serve(int n) async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final body = jsonDecode(await utf8.decoder.bind(req).join()) as Map;
      final user = (body['messages'] as List).last as Map;
      final content = user['content'];
      final parts = content is List ? content.cast<Map>() : const <Map>[];
      final prompt = content is String
          ? content
          : [
              for (final part in parts)
                if (part['type'] == 'text') part['text'],
            ].join('\n');
      final images = parts
          .where((p) => p['type'] == 'image_url' && '${(p['image_url'] as Map)['url']}'.startsWith('data:image/png'))
          .length;
      final a = Asked(n, '${body['model']}', prompt, images);
      asked.add(a);
      req.response
        ..headers.contentType = ContentType.json
        ..write(
          jsonEncode({
            'choices': [
              {
                'message': {'content': answerTo(a)},
                'finish_reason': 'stop',
              },
            ],
          }),
        );
      await req.response.close();
    });
    return server;
  }

  setUp(() async {
    asked.clear();
    texts = {};
    reply = null;
    translated = null;
    servers
      ..clear()
      ..add(await serve(0))
      ..add(await serve(1));
  });

  tearDown(() async {
    container.dispose();
    await services.dispose();
    for (final s in servers) {
      await s.close(force: true);
    }
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Still open somewhere; the folder is in temp.
    }
  });

  String url(int n) => 'http://127.0.0.1:${servers[n].port}/v1';

  /// Settings of the screen: "own server" (its first connection on server 0,
  /// "second" on server 1) translates and its reading model reads;
  /// [ocr]: the screen's recognition (default: the model from the picture,
  /// translation only).
  AppSettings settingsWith({ScreenOcrSettings? ocr, bool whole = true, String source = 'Japanese'}) {
    final s = fakeSettings()
      ..screenDetector = 'box_det'
      ..screenTextPrep = textPrepOffId
      ..ocr = 'openai_compatible_ocr'
      ..plugins['openai_compatible'] = {'api_url': url(0), 'model': 'text-model'}
      ..plugins['openai_compatible_second'] = {'api_url': url(1), 'model': 'text-model'}
      ..ownServerNames['second'] = 'Second'
      // The comics read with a model of their own.
      ..plugins['openai_compatible_ocr'] = {'model': 'comics-model', 'together': false}
      ..ownServerOcrProfile = ''
      ..approvedNetworkPlugins.addAll({'openai_compatible_ocr@127.0.0.1', 'openai_compatible@127.0.0.1'});
    s.screenTool = ScreenToolSettings(
      profile: ScreenProfile.own,
      translator: ScreenToolSettings.ownServerPrefix,
      sourceLanguage: source,
      whole: whole,
      ocr:
          ocr ??
          const ScreenOcrSettings(
            engine: 'openai_compatible_ocr',
            profile: '',
            values: {
              'openai_compatible_ocr': {'model': 'vision-model'},
            },
            fromImage: true,
            onlyTranslation: true,
          ),
    );
    return s;
  }

  Future<ScreenPipeline> start(AppSettings settings) async {
    dir = Directory.systemTemp.createTempSync('cts_screen_pipeline_');
    services = AppServices.create(
      dataDirOverride: dir.path,
      secretStore: MemorySecretStore(),
      registry: screenRegistry(),
    );
    container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(settings),
        workerRegistryProvider.overrideWithValue(screenRegistry),
      ],
    );
    return container.read(screenPipelineProvider);
  }

  Future<void> change(void Function(AppSettings s) f) => container.read(settingsProvider.notifier).change(f);

  const top = BBox(20, 20, 200, 40), bottom = BBox(20, 90, 200, 110);
  // Two columns of vertical Japanese: read from the right.
  const left = BBox(40, 15, 60, 145), right = BBox(170, 15, 190, 145);

  group('from the picture (needs OpenCV)', () {
    test('a whole frame: one request with the picture, the translation alone, no OCR or translator apart', () async {
      final pipeline = await start(settingsWith());
      final reading = await pipeline.read(frame([top, bottom]), CancelToken(), true);
      expect(asked, hasLength(1), reason: 'one request over the network');
      final a = asked.single;
      expect(a.model, 'vision-model', reason: "the screen's model, not the comics' one");
      expect(a.images, greaterThanOrEqualTo(1), reason: 'the picture of the frame goes');
      expect(a.onlyTranslation, isTrue, reason: 'asked for the translation alone');
      expect(a.labels, ['[01-001]'], reason: 'the whole frame is one piece: no text looked for first');
      expect(reading.blocks.single.translation, 'ПРИВЕТ');
      expect(reading.byFrame, isTrue);
      expect(reading.onlyTranslation, isTrue);
    });

    test('blocks found in a frame: one request, each answer to its own block', () async {
      final pipeline = await start(settingsWith(whole: false, source: 'English'));
      texts = {'[01-001]': 'HELLO', '[01-002]': 'BYE'};
      final reading = await pipeline.read(frame([bottom, top]), CancelToken(), false);
      expect(asked, hasLength(1));
      expect(asked.single.labels, ['[01-001]', '[01-002]']);
      expect(asked.single.images, greaterThanOrEqualTo(1));
      final byPlace = {for (final b in reading.blocks) b.xyxy.y1: b.translation};
      expect(byPlace, {top.y1: 'ПРИВЕТ', bottom.y1: 'ПОКА'}, reason: 'the top block is read first');
    });

    test('vertical Japanese: the right column first, its answer over it', () async {
      final pipeline = await start(settingsWith(whole: false));
      texts = {'[01-001]': 'こんにちは', '[01-002]': 'ありがとう'};
      final reading = await pipeline.read(frame([left, right]), CancelToken(), false);
      expect(asked, hasLength(1));
      final byColumn = {for (final b in reading.blocks) b.xyxy.x1: b.translation};
      expect(byColumn, {right.x1: 'Здравствуйте', left.x1: 'Спасибо'});
      expect(reading.blocks.every((b) => b.direction == TextDirection.vertical), isTrue);
    });

    test('several frames merged: one request, each frame gets its own answers', () async {
      final pipeline = await start(settingsWith());
      texts = {'[01-001]': 'HELLO', '[02-001]': 'BYE'};
      final readings = await pipeline.readMany([
        (frame([top]), true),
        (frame([bottom]), true),
      ], CancelToken());
      expect(asked, hasLength(1));
      expect(asked.single.labels, ['[01-001]', '[02-001]']);
      expect([for (final r in readings) r.blocks.single.translation], ['ПРИВЕТ', 'ПОКА']);
    });

    test('the original asked for too: read and translated in the same request', () async {
      final pipeline = await start(
        settingsWith(
          ocr: const ScreenOcrSettings(
            engine: 'openai_compatible_ocr',
            profile: '',
            values: {
              'openai_compatible_ocr': {'model': 'vision-model'},
            },
            fromImage: true,
            onlyTranslation: false,
          ),
        ),
      );
      final reading = await pipeline.read(frame([top]), CancelToken(), true);
      expect(asked, hasLength(1));
      expect(asked.single.readAndTranslate, isTrue);
      expect((reading.blocks.single.text, reading.blocks.single.translation), ('HELLO', 'ПРИВЕТ'));
    });

    test('empty answers tell why: no translation (translation only), no text (whole frame)', () async {
      final pipeline = await start(settingsWith());
      reply = (a) => a.labels.join('\n');
      final none = await pipeline.read(frame([top]), CancelToken(), true);
      expect(none.blocks, isEmpty);
      expect(none.emptyReason, EmptyReason.modelNoTranslation);
      expect(asked, hasLength(1), reason: 'not asked again for the one piece');
      // The original asked for too: nothing read in the whole frame.
      await change((s) => s.screenTool = s.screenTool.copyWith(ocr: s.screenOcr.copyWith(onlyTranslation: false)));
      final nothing = await pipeline.read(frame([top]), CancelToken(), true);
      expect(nothing.emptyReason, EmptyReason.modelNoText);
      // Read, and "translated" into itself.
      reply = (a) => [for (final l in a.labels) '$l HELLO --> HELLO'].join('\n');
      final same = await pipeline.read(frame([top]), CancelToken(), true);
      expect(same.emptyReason, EmptyReason.sameText);
      // Read but not translated.
      reply = (a) => [for (final l in a.labels) '$l HELLO -->'].join('\n');
      final untranslated = await pipeline.read(frame([top]), CancelToken(), true);
      expect(untranslated.emptyReason, isIn([EmptyReason.untranslated, EmptyReason.sameText]));
    });

    test('OCR by the model, then the translator: the picture read, then its text translated', () async {
      final pipeline = await start(
        settingsWith(
          whole: false,
          source: 'English',
          ocr: const ScreenOcrSettings(
            engine: 'openai_compatible_ocr',
            profile: '',
            values: {
              'openai_compatible_ocr': {'model': 'vision-model'},
            },
          ),
        ),
      );
      texts = {'[01-001]': 'HELLO', '[01-002]': 'BYE'};
      final reading = await pipeline.read(frame([top, bottom]), CancelToken(), false);
      expect(asked, hasLength(2));
      expect(asked[0].readOnly, isTrue, reason: 'first only read');
      expect(asked[0].images, greaterThanOrEqualTo(1));
      expect(asked[0].model, 'vision-model');
      expect(asked[1].reading, isFalse, reason: 'then the text goes to the translator');
      expect(asked[1].images, 0, reason: 'text only');
      expect(asked[1].model, 'text-model');
      expect(asked[1].texts.values, unorderedEquals(['HELLO', 'BYE']));
      expect([for (final b in reading.blocks) b.translation], ['ПРИВЕТ', 'ПОКА']);
    });

    test('another model, connection or way: the next reading uses it; a new worker only when it must', () async {
      final pipeline = await start(settingsWith());
      await pipeline.read(frame([top]), CancelToken(), true);
      expect(pipeline.workersStarted, 1);
      // The look of the screen changes: the same worker.
      await change((s) => s.screenTool = s.screenTool.copyWith(ballY: 0.9, fontScale: 1.5));
      await pipeline.read(frame([top]), CancelToken(), true);
      expect(pipeline.workersStarted, 1);
      // Another model.
      await change(
        (s) => s.screenTool = s.screenTool.copyWith(
          ocr: s.screenOcr.withValue('openai_compatible_ocr', 'model', 'vision-2'),
        ),
      );
      final again = await pipeline.read(frame([top]), CancelToken(), true);
      expect(asked.last.model, 'vision-2');
      expect(again.blocks.single.translation, 'ПРИВЕТ (vision-2)');
      expect(pipeline.workersStarted, 2);
      // Another connection: the second server.
      await change((s) => s.screenTool = s.screenTool.copyWith(ocr: s.screenOcr.copyWith(profile: 'second')));
      await pipeline.read(frame([top]), CancelToken(), true);
      expect(asked.last.server, 1);
      // "OCR + translation": the picture read, then the translator.
      final before = asked.length;
      await change((s) => s.screenTool = s.screenTool.copyWith(ocr: s.screenOcr.copyWith(fromImage: false)));
      await pipeline.read(frame([top]), CancelToken(), true);
      expect(asked.length - before, 2);
      expect(asked[before].readOnly, isTrue);
      expect(asked.last.reading, isFalse);
      // Nothing is read by itself after a change.
      final quiet = asked.length;
      await change((s) => s.screenTool = s.screenTool.copyWith(ocr: s.screenOcr.copyWith(fromImage: true)));
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(asked, hasLength(quiet));
    });

    test('watching: a still frame makes no new requests, changed text renews the translation', () async {
      final pipeline = await start(settingsWith());
      final screen = _Screen(frame([top]));
      final session = ScreenSession(
        native: screen,
        reader: pipeline.read,
        packReader: pipeline.readMany,
        painter: (blocks, w, h, settings, area, scale) async => Uint8List(w * h * 4),
        settings: const ScreenToolSettings(watchMs: 200, whole: true),
        onChange: (_) {},
      );
      addTearDown(session.dispose);
      await session.addArea(const ScreenRect(0, 0, 240, 160), watch: true, whole: true);
      await _until(() => session.state.areas.single.status == AreaStatus.shown);
      expect(session.state.areas.single.translation, 'ПРИВЕТ');
      final first = asked.length;
      expect(first, 1);
      // Still: the frame is looked at but not read again.
      await Future<void>.delayed(const Duration(milliseconds: 1200));
      expect(screen.captures, greaterThan(3));
      expect(asked, hasLength(first));
      // The text changes.
      texts = {'[01-001]': 'BYE'};
      screen.picture = frame([bottom]);
      await _until(() => session.state.areas.single.translation == 'ПОКА');
      expect(asked, hasLength(first + 1));
    });
  });

  group('OCR + translation (no pictures sent)', () {
    test('comic model settings do not fill an empty screen model profile', () async {
      final settings = settingsWith(ocr: const ScreenOcrSettings(engine: 'openai_compatible_ocr'));
      expect(settings.plugins['openai_compatible_ocr']!['model'], isNotEmpty);
      await start(settings);

      expect(screenSettings(settings).pluginValues('openai_compatible_ocr')['model'], isNull);
    });

    ScreenOcrSettings local() => const ScreenOcrSettings(engine: 'fake_ocr');

    test('read on this computer, then one request of text to the translator', () async {
      final pipeline = await start(settingsWith(ocr: local(), whole: false, source: 'English'));
      final reading = await pipeline.read(frame([top, bottom]), CancelToken(), false);
      expect(asked, hasLength(1));
      expect(asked.single.reading, isFalse);
      expect(asked.single.images, 0);
      expect(asked.single.model, 'text-model');
      expect([for (final b in reading.blocks) b.translation], ['ПРИВЕТ', 'ПРИВЕТ']);
    });

    test('a line seen again is not translated again, until the translator or the language changes', () async {
      final pipeline = await start(settingsWith(ocr: local(), source: 'English'));
      await pipeline.read(frame([top]), CancelToken(), true);
      await pipeline.read(frame([top]), CancelToken(), true);
      expect(asked, hasLength(1), reason: 'remembered');
      await change((s) => s.plugins['openai_compatible'] = {...?s.plugins['openai_compatible'], 'model': 'text-2'});
      final renewed = await pipeline.read(frame([top]), CancelToken(), true);
      expect(asked, hasLength(2), reason: 'another model of the translator');
      expect(renewed.blocks.single.translation, 'ПРИВЕТ (text-2)');
      await change((s) => s.targetLanguage = 'German');
      await pipeline.read(frame([top]), CancelToken(), true);
      expect(asked, hasLength(3), reason: 'another language');
    });

    test('the translator gives nothing: read but untranslated; the same text: told so', () async {
      final pipeline = await start(settingsWith(ocr: local(), source: 'English'));
      translated = (a) => {for (final k in a.texts.keys) k: ''};
      final none = await pipeline.read(frame([top]), CancelToken(), true);
      expect(none.blocks.single.text, 'HELLO');
      expect(none.emptyReason, EmptyReason.untranslated);
      translated = (a) => {for (final e in a.texts.entries) e.key: e.value};
      await change((s) => s.targetLanguage = 'German');
      final same = await pipeline.read(frame([top]), CancelToken(), true);
      expect(same.emptyReason, EmptyReason.sameText);
    });

    test('two first readings at once take one worker from the pool', () async {
      final pipeline = await start(settingsWith(ocr: local(), source: 'English'));
      await Future.wait([
        pipeline.read(frame([top]), CancelToken(), true),
        pipeline.read(frame([bottom]), CancelToken(), true),
      ]);
      expect(pipeline.workersStarted, 1);
    });

    test('nothing found by the detector: no request, "no text"', () async {
      final pipeline = await start(settingsWith(ocr: local(), whole: false));
      final reading = await pipeline.read(frame(const []), CancelToken(), false);
      expect(asked, isEmpty);
      expect(reading.emptyReason, EmptyReason.noText);
    });

    test('a deleted connection: nothing is sent anywhere, the error says where to choose another', () async {
      final settings = settingsWith(
        ocr: const ScreenOcrSettings(
          engine: 'openai_compatible_ocr',
          profile: 'gone',
          values: {
            'openai_compatible_ocr': {'model': 'vision-model'},
          },
          fromImage: true,
        ),
      );
      expect(settings.screenOcrConnectionMissing, isTrue);
      final pipeline = await start(settings);
      await expectLater(pipeline.read(frame([top]), CancelToken(), true), throwsA(isA<ScreenConnectionMissing>()));
      expect(asked, isEmpty);
    });
  });
}

Future<void> _until(bool Function() done, {Duration timeout = const Duration(seconds: 20)}) async {
  final end = DateTime.now().add(timeout);
  while (!done()) {
    if (DateTime.now().isAfter(end)) throw TimeoutException('condition not met');
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
}

/// A screen of one picture (what is not needed is not there).
class _Screen implements ScreenNative {
  _Screen(this.picture);

  RgbImage picture;
  var captures = 0;

  @override
  Future<ScreenShot> capture(ScreenRect rect) async {
    captures++;
    final p = picture;
    final bgra = Uint8List(p.width * p.height * 4);
    for (var i = 0; i < p.width * p.height; i++) {
      bgra[i * 4] = p.data[i * 3 + 2];
      bgra[i * 4 + 1] = p.data[i * 3 + 1];
      bgra[i * 4 + 2] = p.data[i * 3];
      bgra[i * 4 + 3] = 255;
    }
    return ScreenShot(p.width, p.height, bgra);
  }

  @override
  Future<MonitorInfo> monitor({int? x, int? y}) async =>
      const MonitorInfo(ScreenRect(0, 0, 1920, 1080), ScreenRect(0, 0, 1920, 1040), 96);

  @override
  Future<bool> showOverlay(int id, ScreenRect rect, Uint8List rgba, {bool interactive = false}) async => true;

  @override
  Future<void> removeOverlay(int id) async {}

  @override
  Future<void> removeAllOverlays() async {}

  bool translations = true;

  @override
  Future<void> setTranslationsVisible(bool v) async => translations = v;

  @override
  Future<void> setOverlaysVisible(bool v) async {}

  @override
  Future<Set<int>?> hideOverlaysIn(ScreenRect rect) async => null;

  @override
  Future<void> endHideOverlaysIn() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

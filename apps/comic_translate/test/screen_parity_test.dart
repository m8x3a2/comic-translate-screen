// "As in the editor" (2026-11-28): the same picture with the same settings
// gives the same blocks, in the same order, with the same boxes, text and
// translation on the screen as in the editor, before anything is drawn. The
// detector, OCR and translator here are fakes that tell what they were given:
// the frames are boxes of grey on white (each grey is a text), the OCR sets
// the script of what it read as the OSD model would with "Auto", and the
// translator writes the language it was told into the translation.
//
// Also: the offline translator's level reaches the models the screen needs,
// "quicker" is a choice, a pair OPUS-MT cannot translate is told before
// anything is sent, a change of the settings is used by the next reading,
// and following the editor does not allow sending what was not allowed.

import 'dart:io';
import 'dart:typed_data';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/pipeline/page_pipeline.dart';
import 'package:comic_translate/pipeline/pipeline_worker.dart';
import 'package:comic_translate/screen/screen_mode.dart';
import 'package:comic_translate/screen/screen_pipeline.dart';
import 'package:comic_translate/screen/text_similarity.dart';
import 'package:comic_translate/ui/settings/sections/screen/screen_own_scope.dart';
import 'package:comic_translate/state/batch.dart' show chosenModelIds;
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/state/worker_pool.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter/material.dart' show FilledButton, Locale, MaterialApp, Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_plugins.dart';

/// The texts of the greys of the boxes.
const texts = {20: 'こんにちは世界', 30: '冒険者', 40: 'HELLO', 50: 'ありがとう', 60: 'ПРИВЕТ'};

/// The script the OSD model would tell for [text].
String scriptOf(String text) {
  final r = text.runes.toList();
  bool any(bool Function(int r) f) => r.any(f);
  if (any((c) => c >= 0x3040 && c <= 0x30FF)) return 'Japanese';
  if (any((c) => c >= 0x4E00 && c <= 0x9FFF)) return 'HanS';
  if (any((c) => c >= 0x400 && c <= 0x4FF)) return 'Cyrillic';
  return 'Latin';
}

/// Boxes of dark pixels; a tall narrow one is a column of vertical text, a
/// wide one free text (as a manga detector tells them).
class _ParityDetector implements TextDetector {
  @override
  PluginInfo get info => fakeInfo('parity_det', PluginKind.detector);

  @override
  Future<List<TextBlock>> detect(RgbImage image, PluginContext context) async => [
    for (final box in _darkBoxes(image))
      TextBlock(
        xyxy: box,
        lines: [TextLine.box(box)],
        direction: box.height > 2 * box.width ? TextDirection.vertical : TextDirection.horizontal,
        textClass: box.width > 3 * box.height ? TextClass.free : TextClass.bubble,
      ),
  ];

  @override
  Future<void> dispose() async {}
}

/// Reads the grey of each block as its text; with "Auto" it sets the script
/// and language of each block, as the OSD model does.
class _ParityOcr implements OcrEngine {
  @override
  PluginInfo get info => fakeInfo('parity_ocr', PluginKind.ocr);

  @override
  Future<void> recognize(
    RgbImage image,
    List<TextBlock> blocks, {
    required String sourceLanguage,
    required PluginContext context,
  }) async {
    for (final b in blocks) {
      final grey = image.data[image.offset(b.xyxy.x1 + 1, b.xyxy.y1 + 1)];
      final key = texts.keys.reduce((a, k) => (k - grey).abs() < (a - grey).abs() ? k : a);
      b.text = texts[key]!;
      // A picture this OCR cannot read (a failure of one frame of several).
      if (key == 60) throw StateError('unreadable picture');
      if (sourceLanguage == Languages.auto) {
        b.script = scriptOf(b.text);
        b.sourceLang = switch (b.script) {
          'Japanese' => 'ja',
          'HanS' => 'zh',
          'Cyrillic' => 'ru',
          _ => 'en',
        };
      }
    }
  }

  @override
  Future<void> dispose() async {}
}

/// Writes the languages it was told before each text.
class _ParityTranslator implements Translator {
  @override
  PluginInfo get info => fakeInfo('parity_tr', PluginKind.translator);

  @override
  Future<void> translate(TranslationRequest request, PluginContext context) async {
    for (final b in request.blocks) {
      b.translation = '[${request.sourceLanguage}→${request.targetLanguage}] ${b.text}';
    }
  }

  @override
  Future<void> dispose() async {}
}

/// All the dark boxes of a frame as the lines of one block: columns when
/// they are taller than wide (vertical free text), else rows, free text when
/// they are long and a bubble when they are short (a few characters).
class _ParagraphDetector implements TextDetector {
  @override
  PluginInfo get info => fakeInfo('paragraph_det', PluginKind.detector);

  @override
  Future<List<TextBlock>> detect(RgbImage image, PluginContext context) async {
    final boxes = _darkBoxes(image);
    if (boxes.isEmpty) return const [];
    final vertical = boxes.every((b) => b.height > b.width);
    final long = boxes.every((b) => b.width >= 6 * b.height);
    return [
      TextBlock(
        xyxy: boxes.reduce((a, b) => a.union(b)),
        lines: [for (final b in boxes) TextLine.box(b)],
        direction: vertical ? TextDirection.vertical : TextDirection.horizontal,
        textClass: vertical || long ? TextClass.free : TextClass.bubble,
      ),
    ];
  }

  @override
  Future<void> dispose() async {}
}

/// "Default" with the models replaced: Japanese blocks go where the real one
/// sends them ([readJapaneseBlocks]), other text to PP-OCR; each block's
/// text is the model that read it. With "Auto" every block is Japanese.
class _RoutingOcr implements OcrEngine {
  @override
  PluginInfo get info => fakeInfo('default', PluginKind.ocr);

  @override
  Future<void> recognize(
    RgbImage image,
    List<TextBlock> blocks, {
    required String sourceLanguage,
    required PluginContext context,
  }) async {
    void read(List<TextBlock> group, String model) {
      for (final b in group) {
        b.text = model;
      }
    }

    if (sourceLanguage == Languages.auto) {
      for (final b in blocks) {
        b
          ..script = 'Japanese'
          ..sourceLang = 'ja';
      }
    } else if (sourceLanguage != 'Japanese') {
      return read(blocks, 'PP-OCR');
    }
    await readJapaneseBlocks(
      image,
      blocks,
      ppocr: (group) async => read(group, 'PP-OCR ja'),
      mangaOcr: (group) async => read(group, 'manga-ocr'),
    );
  }

  @override
  Future<void> dispose() async {}
}

/// manga-ocr chosen by name: it reads every block.
class _MangaOcr implements OcrEngine {
  @override
  PluginInfo get info => fakeInfo('manga_ocr', PluginKind.ocr);

  @override
  Future<void> recognize(
    RgbImage image,
    List<TextBlock> blocks, {
    required String sourceLanguage,
    required PluginContext context,
  }) async {
    for (final b in blocks) {
      b.text = 'manga-ocr';
    }
  }

  @override
  Future<void> dispose() async {}
}

/// A reading model on an internet service (never reached here).
const _cloudOcrInfo = PluginInfo(
  id: 'cloud_ocr',
  displayName: 'Cloud OCR',
  kind: PluginKind.ocr,
  privacy: Privacy.cloud,
  endpoint: _cloudEndpoint,
);

PluginEndpoint _cloudEndpoint(PluginConfig config) => const PluginEndpoint(Privacy.cloud, 'ocr.example');

PluginEndpoint _otherTranslatorEndpoint(PluginConfig config) => const PluginEndpoint(Privacy.cloud, 'other.example');

/// The plugins of these tests (in the worker too: a top-level function).
PluginRegistry parityRegistry() => fakeRegistry()
  ..register(
    PluginFactory<TextDetector>(fakeInfo('parity_det', PluginKind.detector), (c, e) async => _ParityDetector()),
  )
  ..register(PluginFactory<OcrEngine>(fakeInfo('parity_ocr', PluginKind.ocr), (c, e) async => _ParityOcr()))
  ..register(
    PluginFactory<TextDetector>(fakeInfo('paragraph_det', PluginKind.detector), (c, e) async => _ParagraphDetector()),
  )
  ..register(PluginFactory<OcrEngine>(fakeInfo('default', PluginKind.ocr), (c, e) async => _RoutingOcr()))
  ..register(PluginFactory<OcrEngine>(fakeInfo('manga_ocr', PluginKind.ocr), (c, e) async => _MangaOcr()))
  ..register(PluginFactory<OcrEngine>(_cloudOcrInfo, (c, e) async => _ParityOcr()))
  ..register(
    PluginFactory<Translator>(fakeInfo('parity_tr', PluginKind.translator), (c, e) async => _ParityTranslator()),
  )
  ..register(
    PluginFactory<Translator>(
      const PluginInfo(
        id: 'other_cloud',
        displayName: 'Other cloud translator',
        kind: PluginKind.translator,
        privacy: Privacy.cloud,
        endpoint: _otherTranslatorEndpoint,
      ),
      (c, e) async => _ParityTranslator(),
    ),
  )
  ..register(opusMtFactory);

List<BBox> _darkBoxes(RgbImage image) {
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

/// A white picture with boxes of the greys of [texts].
RgbImage picture(List<(BBox, int)> boxes, {int width = 400, int height = 300}) {
  final image = RgbImage.filled(width, height, 255, 255, 255);
  for (final (b, grey) in boxes) {
    for (var y = b.y1; y < b.y2; y++) {
      for (var x = b.x1; x < b.x2; x++) {
        image.data.fillRange(image.offset(x, y), image.offset(x, y) + 3, grey);
      }
    }
  }
  return image;
}

/// A wide paragraph of Japanese (two lines across the frame).
final wideJapanese = picture([(const BBox(20, 40, 380, 70), 20), (const BBox(20, 90, 380, 120), 50)]);

/// Two columns of vertical Japanese: the right one is read first.
final columns = picture([(const BBox(250, 20, 270, 280), 50), (const BBox(330, 20, 350, 280), 20)]);

/// One line of kanji alone.
final kanji = picture([(const BBox(40, 100, 360, 140), 30)]);

/// Japanese and English in one frame.
final mixed = picture([(const BBox(20, 20, 200, 60), 20), (const BBox(20, 150, 380, 190), 40)]);

/// The program's settings: the fakes, nothing prepared or checked.
AppSettings paritySettings({String source = 'Japanese', ContentKind content = ContentKind.comics}) =>
    AppSettings(
        detector: 'parity_det',
        screenDetector: 'parity_det',
        contentKind: content,
        ocr: 'parity_ocr',
        translator: 'parity_tr',
        inpainter: 'fake_inpaint',
        textMask: '',
        textPrep: textPrepOffId,
        screenTextPrep: textPrepOffId,
        readLevel: ReadLevel.simple,
        screenReadLevel: ReadLevel.simple,
        sourceLanguage: source,
        targetLanguage: 'Russian',
      )
      // A new profile: as in the editor.
      ..screenTool = const ScreenToolSettings();

/// A block as compared: its box, text and translation.
typedef Seen = (BBox, String, String);

List<Seen> seen(List<TextBlock> blocks) => [
  for (final b in blocks)
    if (comparable(b.text).isNotEmpty) (b.xyxy, b.text, b.translation),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late AppServices services;
  late ProviderContainer container;
  final workers = <PipelineWorker>[];

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cts_screen_parity_');
    services = AppServices.create(
      dataDirOverride: dir.path,
      secretStore: MemorySecretStore(),
      registry: parityRegistry(),
    );
  });

  tearDown(() async {
    for (final w in workers) {
      await w.dispose();
    }
    workers.clear();
    container.dispose();
    await services.dispose();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Still open somewhere; the folder is in temp.
    }
  });

  ScreenPipeline screenOf(AppSettings settings) {
    container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(settings),
        workerRegistryProvider.overrideWithValue(parityRegistry),
      ],
    );
    return container.read(screenPipelineProvider);
  }

  Future<void> change(void Function(AppSettings s) f) => container.read(settingsProvider.notifier).change(f);

  /// The editor's page run on [image] up to the translation, as "Translate"
  /// runs a page (`PagePipeline.prepare`: found, read, ordered, translated;
  /// the mask and cleaning after it do not change the blocks).
  Future<List<TextBlock>> editorOf(AppSettings settings, RgbImage image) async {
    final s = settingsForTranslators(settings, '');
    final spec = await PipelineSpec.resolve(
      services,
      s,
      sourceLanguage: s.sourceLanguage,
      targetLanguage: s.targetLanguage,
    );
    final worker = await PipelineWorker.start(
      WorkerSetup(
        spec: spec,
        modelsDir: services.models.root.path,
        runLabel: 'gui',
        registry: parityRegistry,
        preload: const {},
      ),
      log: services.appLog,
    );
    workers.add(worker);
    final page = await worker.prepare(
      'page',
      image: image,
      sourceLanguage: s.sourceLanguage,
      targetLanguage: s.targetLanguage,
    );
    return page.blocks;
  }

  group('the same picture and settings: the same blocks, order, boxes, text and translation', () {
    for (final (name, image, source) in [
      ('a wide horizontal Japanese paragraph, Japanese set', wideJapanese, 'Japanese'),
      ('a wide horizontal Japanese paragraph, Auto', wideJapanese, Languages.auto),
      ('vertical columns, Japanese set: the right one first', columns, 'Japanese'),
      ('vertical columns, Auto: the right one first', columns, Languages.auto),
      ('a line of kanji alone, Japanese set', kanji, 'Japanese'),
      ('a line of kanji alone, Auto', kanji, Languages.auto),
      ('Japanese and English, Auto', mixed, Languages.auto),
      ('Japanese and English, English set', mixed, 'English'),
    ]) {
      test(name, () async {
        final settings = paritySettings(source: source);
        final editor = seen(await editorOf(settings, image));
        final screen = seen((await screenOf(settings).read(image, CancelToken())).blocks);
        expect(editor, isNotEmpty);
        expect(screen, editor);
      });
    }

    test('"Sites and games" in the editor: the screen finds text the same way', () async {
      final settings = paritySettings(source: 'Japanese', content: ContentKind.screens);
      expect(
        seen((await screenOf(settings).read(wideJapanese, CancelToken())).blocks),
        seen(await editorOf(settings, wideJapanese)),
      );
    });

    test('frames merged ("OCR + translation"): each frame gets its own blocks and answers', () async {
      final pipeline = screenOf(paritySettings(source: Languages.auto));
      final readings = await pipeline.readMany([(wideJapanese, false), (kanji, false), (mixed, true)], CancelToken());
      expect(
        [for (final r in readings) r.blocks.map((b) => b.text).toList()],
        [
          ['こんにちは世界', 'ありがとう'],
          ['冒険者'],
          ['こんにちは世界 HELLO'],
        ],
      );
      // One language for the whole reading (Japanese the most), each answer
      // to its own block.
      for (final r in readings) {
        for (final b in r.blocks) {
          expect(b.translation, endsWith('] ${b.text}'));
        }
      }
      expect(pipeline.lastDetails!.found, 5);
      expect(pipeline.lastDetails!.translated, 4);
    });

    test('frames merged: one picture that cannot be read leaves the others read and translated', () async {
      final broken = picture([(const BBox(40, 100, 360, 140), 60)]);
      final readings = await screenOf(paritySettings(source: 'Japanese'))
          .readMany([(wideJapanese, false), (broken, false)], CancelToken());
      expect(readings.first.blocks.map((b) => b.text), ['こんにちは世界', 'ありがとう']);
      expect(readings.first.blocks.first.translation, isNotEmpty);
      expect(readings.last.error, isA<ScreenStageException>());
      // Alone, the error is the reading's.
      await expectLater(
        container.read(screenPipelineProvider).read(broken, CancelToken()),
        throwsA(isA<ScreenStageException>()),
      );
    });

    test('the right column first, and the language each block was told', () async {
      final reading = await screenOf(paritySettings(source: Languages.auto)).read(columns, CancelToken());
      expect([for (final b in reading.blocks) b.text], ['こんにちは世界', 'ありがとう']);
      expect(
        [for (final b in reading.blocks) b.translation],
        ['[Japanese→Russian] こんにちは世界', '[Japanese→Russian] ありがとう'],
      );
    });
  });

  group('"Default" with Japanese: the model of each block, and the last reading tells it', () {
    /// The same lines (boxes of [grey]) in a frame of [width] × [height], moved by [dx], [dy].
    RgbImage framed(List<BBox> lines, int width, int height, {int dx = 0, int dy = 0}) =>
        picture([for (final l in lines) (l.translate(dx, dy), 20)], width: width, height: height);
    // Two long rows of Japanese (a paragraph), two columns of vertical manga
    // and a short bubble of two short rows.
    const paragraph = [BBox(20, 40, 380, 70), BBox(20, 90, 300, 120)];
    const columns = [BBox(250, 20, 270, 280), BBox(330, 20, 350, 280)];
    const bubble = [BBox(150, 120, 230, 150), BBox(150, 160, 210, 190)];

    /// The models that read the blocks of [image] (their texts) and the ones
    /// the last reading tells.
    Future<(Map<String, int>, Map<String, int>, String)> modelsOf(
      RgbImage image, {
      String source = 'Japanese',
      String ocr = 'default',
    }) async {
      final settings = paritySettings(source: source)
        ..detector = 'paragraph_det'
        ..screenDetector = 'paragraph_det'
        ..ocr = ocr;
      final pipeline = screenOf(settings);
      final reading = await pipeline.read(image, CancelToken());
      final read = <String, int>{};
      for (final b in reading.blocks) {
        read[b.text] = (read[b.text] ?? 0) + 1;
      }
      final d = pipeline.lastDetails!;
      return (read, d.engines, d.ocr);
    }

    for (final source in ['Japanese', Languages.auto]) {
      test('$source: a paragraph goes to PP-OCR in a small frame and on a whole screen, wherever it is', () async {
        for (final image in [
          framed(paragraph, 400, 300),
          framed(paragraph, 1920, 1080, dx: 700, dy: 400),
          framed(paragraph, 2560, 1440, dx: 2100, dy: 1250),
        ]) {
          final (read, told, _) = await modelsOf(image, source: source);
          expect(read, {'PP-OCR ja': 1}, reason: '${image.width} × ${image.height}');
          expect(told, read);
        }
      });

      test('$source: vertical manga and a short bubble keep manga-ocr on a whole screen', () async {
        for (final lines in [columns, bubble]) {
          final (read, told, _) = await modelsOf(framed(lines, 1920, 1080, dx: 800, dy: 300), source: source);
          expect(read, {'manga-ocr': 1});
          expect(told, read);
        }
        // A short bubble filling a small frame: manga-ocr as before.
        final (read, told, _) = await modelsOf(framed(bubble, 400, 300), source: source);
        expect(read, {'manga-ocr': 1});
        expect(told, read);
      });
    }

    test('another language, or manga-ocr chosen by name: as before', () async {
      final (english, toldEnglish, _) = await modelsOf(
        framed(paragraph, 1920, 1080, dx: 700, dy: 400),
        source: 'English',
      );
      expect(english, {'PP-OCR': 1});
      expect(toldEnglish, english);
      final (manga, toldManga, ocr) = await modelsOf(framed(paragraph, 1920, 1080, dx: 700, dy: 400), ocr: 'manga_ocr');
      expect(manga, {'manga-ocr': 1}, reason: 'chosen by name, it reads the paragraph too');
      expect(toldManga, isEmpty, reason: 'the details name the OCR chosen');
      expect(ocr, 'manga_ocr');
    });
  });

  group('the language set and the language the translator was told', () {
    Future<List<String>> told(AppSettings settings, RgbImage image) async => [
      for (final b in (await screenOf(settings).read(image, CancelToken())).blocks) b.translation.split(']').first,
    ];

    test('as in the editor: "Auto" resolved by the scripts, a language set as it is', () async {
      expect(await told(paritySettings(source: Languages.auto), kanji), ['[Chinese→Russian']);
      expect(await told(paritySettings(source: Languages.auto), mixed), ['[Auto→Russian', '[Auto→Russian']);
      expect(await told(paritySettings(source: 'English'), mixed), ['[English→Russian', '[English→Russian']);
      expect(await told(paritySettings(source: 'Japanese'), kanji), ['[Japanese→Russian']);
    });

    test('own settings: the letters tell what the scripts do not, and a language set they contradict', () async {
      AppSettings own(String source) {
        final s = paritySettings(source: source);
        return s
          ..screenTool = s.screenTool.copyWith(
            profile: ScreenProfile.own,
            content: ScreenContent.comics,
            sourceLanguage: source,
            ocr: const ScreenOcrSettings(engine: 'parity_ocr'),
          );
      }

      expect(await told(own('English'), kanji), ['[Chinese→Russian']);
      expect(await told(own(Languages.auto), mixed), ['[Japanese→Russian', '[Japanese→Russian']);
      expect(await told(own('Japanese'), kanji), ['[Japanese→Russian']);
    });

    test('a line remembered or not: the same language for the whole reading', () async {
      final pipeline = screenOf(paritySettings(source: Languages.auto));
      await pipeline.read(wideJapanese, CancelToken());
      expect(pipeline.rememberedCount, 2);
      final again = await pipeline.read(wideJapanese, CancelToken());
      expect(pipeline.lastDetails!.remembered, 2);
      expect([for (final b in again.blocks) b.translation.split(']').first], everyElement('[Japanese→Russian'));
    });
  });

  group('the offline translator: its level, "quicker", and a pair it cannot translate', () {
    setUpAll(() => offlineLlmAvailableForTests = true);
    tearDownAll(() => offlineLlmAvailableForTests = null);

    Set<String> needed(AppSettings settings) =>
        chosenModelIds(services.registry, settings, parts: const {PipelinePart.translator});

    for (final (level, model) in [
      ('high', ModelCatalog.indexTranslate9b.id),
      ('ultra', ModelCatalog.indexTranslate35b.id),
    ]) {
      test('"$level" in the editor is the screen\'s level too: its model is the one needed', () {
        final s = paritySettings()
          ..translator = 'opus_mt'
          ..plugins['opus_mt'] = {'level': level};
        final screen = screenSettings(s);
        expect(screen.translator, 'opus_mt');
        expect(screen.pluginValues('opus_mt')['level'], level);
        expect(needed(screen), {model});
        expect(needed(screen), needed(s), reason: 'the models of the editor');
        expect(screenParts(services.registry, screen), contains(PipelinePart.translator));
      });
    }

    test('"quicker" is a choice: the editor\'s as in the editor, the screen\'s own with its own settings', () {
      final s = paritySettings()
        ..translator = 'opus_mt'
        ..plugins['opus_mt'] = {'level': 'low', 'quick': true};
      expect(screenSettings(s).pluginValues('opus_mt')['quick'], isTrue);
      s.screenTool = s.screenTool.copyWith(profile: ScreenProfile.own, translator: 'opus_mt');
      expect(screenSettings(s).pluginValues('opus_mt')['quick'], isTrue, reason: 'not set for the screen');
      s.screenTool = s.screenTool.withTranslatorValue('opus_mt', 'quick', false);
      expect(screenSettings(s).pluginValues('opus_mt')['quick'], isFalse);
      expect(s.plugins['opus_mt']!['quick'], isTrue, reason: 'the editor keeps its own');
    });

    test('Japanese at "Low": told with what to do, before anything is translated', () async {
      final l = lookupAppLocalizations(const Locale('ru'));
      final s = paritySettings()
        ..translator = 'opus_mt'
        ..plugins['opus_mt'] = {'level': 'low'};
      expect(screenPairProblem(s, services.registry, l), contains('«Среднее»'));
      final error = await screenOf(s).read(wideJapanese, CancelToken()).then<Object?>((_) => null, onError: (e) => e);
      expect(error, isA<ScreenOfflinePairUnsupported>());
      expect(screenErrorText(l, error!), contains('OPUS-MT'));
      // "High": nothing to tell.
      s.plugins['opus_mt'] = {'level': 'high'};
      expect(screenPairProblem(s, services.registry, l), isNull);
      // English at "Low" is a pair it knows.
      s
        ..sourceLanguage = 'English'
        ..plugins['opus_mt'] = {'level': 'low'};
      expect(screenPairProblem(s, services.registry, l), isNull);
    });

    test('the menu tells the translator with its level and model', () {
      final l = lookupAppLocalizations(const Locale('en'));
      final s = paritySettings()
        ..translator = 'opus_mt'
        ..plugins['opus_mt'] = {'level': 'high'};
      final label = screenOcrLabel(s, services.registry, l, (id) => id);
      expect(label.editorProfile, isTrue);
      expect(label.translator, 'opus_mt · high');
      expect(screenTranslatorModel(services.registry, screenSettings(s)), 'high · ${ModelCatalog.indexTranslate9b.id}');
      s.plugins['opus_mt'] = {'level': 'auto'};
      expect(screenTranslatorModel(services.registry, screenSettings(s)), startsWith('auto → '));
    });
  });

  group('a change of the settings', () {
    test('is used by the next reading, which shows its result anew', () async {
      final pipeline = screenOf(paritySettings(source: 'Japanese'));
      final key = screenReadingKey(container.read(settingsProvider));
      await pipeline.read(wideJapanese, CancelToken());
      expect(pipeline.workersStarted, 1);
      // The editor's level, preparation and check of lines are the screen's.
      await change((s) => s.readLevel = ReadLevel.medium);
      final level = screenReadingKey(container.read(settingsProvider));
      expect(level, isNot(key));
      await change((s) => s.textPrep = 'plain_x2');
      expect(screenReadingKey(container.read(settingsProvider)), isNot(level));
      await change((s) => s.checkLines = !s.checkLines);
      // The look is not reading: drawn again, not read.
      final before = screenReadingKey(container.read(settingsProvider));
      await change((s) => s.screenTool = s.screenTool.copyWith(fontScale: 1.4, plateOpacity: 0.5));
      expect(screenReadingKey(container.read(settingsProvider)), before);
      // Another language: the same lines translated again, told so.
      await change((s) => s.sourceLanguage = Languages.auto);
      final renewed = await pipeline.read(wideJapanese, CancelToken());
      expect(pipeline.workersStarted, 2, reason: 'other settings of the plugins');
      expect(pipeline.lastDetails!.remembered, 0);
      expect(renewed.blocks.first.translation, startsWith('[Japanese→Russian]'));
    });

    test('own settings change the screen alone; "Copy the editor\'s settings" starts from the editor', () {
      final s = paritySettings(source: 'Japanese')
        ..translator = 'opus_mt'
        ..plugins['opus_mt'] = {'level': 'high', 'quick': false};
      final copied = screenOwnFromEditor(services.registry, s);
      expect(copied.profile, ScreenProfile.own);
      expect(copied.detector, 'parity_det');
      expect(copied.readLevel, 'simple');
      expect(copied.textPrep, textPrepOffId);
      expect(copied.sourceLanguage, 'Japanese');
      expect(copied.ocr!.engine, 'parity_ocr');
      expect(copied.translator, 'opus_mt');
      expect(copied.translatorValuesOf('opus_mt'), {'level': 'high', 'quick': false});
      s.screenTool = copied;
      final editor = s.toJson();
      expect(screenReadingKey(s), screenReadingKey(s..screenTool = copied));
      s.screenTool = copied.copyWith(detector: 'fake_det', readLevel: 'medium', textPrep: 'plain_x2');
      final screen = screenSettings(s);
      expect(screen.activeDetector, 'fake_det');
      expect(screen.activeReadLevel, ReadLevel.medium);
      expect(screen.activeTextPrep, 'plain_x2');
      expect(s.detector, 'parity_det', reason: 'the editor keeps its own');
      expect(s.readLevel, ReadLevel.simple);
      expect(s.textPrep, textPrepOffId);
      expect((s.toJson()..remove('screen_tool'))['tools'], (editor..remove('screen_tool'))['tools']);
    });

    test('the comics tabs shown for the screen change the screen alone (a wish of 2026-12-05)', () {
      final main = paritySettings(source: 'Japanese');
      main.screenTool = screenOwnFromEditor(services.registry, main);
      final editor = main.toJson();
      // As the tabs change it: another detector, level and text preparation,
      // the OCR's own values, and a fix of text both share.
      final shown = screenSettings(main)
        ..detector = 'fake_det'
        ..screenDetector = 'fake_det'
        ..readLevel = ReadLevel.medium
        ..screenReadLevel = ReadLevel.medium
        ..textPrep = 'plain_x2'
        ..screenTextPrep = 'plain_x2'
        ..fixCyrillicLookalikes = !main.fixCyrillicLookalikes;
      final next = screenOwnChanged(services.registry, main, shown);
      final screen = screenSettings(next);
      expect(next.screenTool.profile, ScreenProfile.own);
      expect(screen.activeDetector, 'fake_det');
      expect(screen.activeReadLevel, ReadLevel.medium);
      expect(screen.activeTextPrep, 'plain_x2');
      expect(next.detector, main.detector, reason: 'the editor keeps its own');
      expect(next.readLevel, main.readLevel);
      expect(next.textPrep, main.textPrep);
      expect(next.ocr, main.ocr);
      expect((next.toJson()['tools'] as Map)['detector'], (editor['tools'] as Map)['detector']);
      expect(next.fixCyrillicLookalikes, shown.fixCyrillicLookalikes, reason: 'shared, as before');
    });
  });

  group('following the editor does not allow more', () {
    test('a reading model of the editor that was not allowed: no picture goes, the error says so', () async {
      final s = paritySettings()..ocr = 'cloud_ocr';
      final pipeline = screenOf(s);
      final error = await pipeline.read(wideJapanese, CancelToken()).then<Object?>((_) => null, onError: (e) => e);
      expect(error, isA<ScreenNotApproved>().having((e) => e.images, 'images', isTrue));
      expect(pipeline.workersStarted, 0, reason: 'nothing started, nothing sent');
      // Allowed "always" in the program: the same as before the profiles.
      await change((s) => s.approvedNetworkPlugins.add('cloud_ocr@ocr.example'));
      await pipeline.read(wideJapanese, CancelToken());
      expect(pipeline.workersStarted, 1);
    });

    test('a translator of the editor that sends text and was not allowed: nothing goes', () async {
      final s = paritySettings()..translator = 'fake_cloud';
      final error = await screenOf(s).read(wideJapanese, CancelToken()).then<Object?>((_) => null, onError: (e) => e);
      expect(error, isA<ScreenNotApproved>().having((e) => e.images, 'images', isFalse));
      // Allowed for this session of the screen (asked when it started).
      container.read(screenTranslatorApprovalProvider).add('fake_cloud@cloud.example');
      final pipeline = container.read(screenPipelineProvider);
      final again = await pipeline.read(wideJapanese, CancelToken()).then<Object?>((_) => null, onError: (e) => e);
      expect(again, isNot(isA<ScreenNotApproved>()));
    });

    testWidgets('allowing a translator while settings change records only the address shown', (tester) async {
      final pipeline = screenOf(paritySettings()..translator = 'fake_cloud');
      late Future<bool> approval;
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('en'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Consumer(
              builder: (context, ref, child) => FilledButton(
                onPressed: () => approval = approveScreenTranslator(context, ref),
                child: const Text('Ask permission'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Ask permission'));
      await tester.pumpAndSettle();
      expect(find.textContaining('cloud.example'), findsOneWidget);
      await tester.runAsync(() => change((s) => s.translator = 'other_cloud'));
      final label = (await AppLocalizations.delegate.load(const Locale('en'))).allowOnce;
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(await approval, isTrue);
      expect(container.read(screenTranslatorApprovalProvider), {'fake_cloud@cloud.example'});
      final result = await tester.runAsync(
        () => pipeline.read(wideJapanese, CancelToken()).then<Object?>((_) => null, onError: (e) => e),
      );
      expect(result, isA<ScreenNotApproved>().having((e) => e.host, 'host', 'other.example'));
    });
  });

  group('settings saved before the profiles', () {
    test('keep the screen\'s own settings, its way, "translation only", connections and permissions', () {
      final json = {
        'tools': {'ocr': 'default', 'translator': 'openrouter', 'screen_detector': 'ppocr_lines'},
        'languages': {'source': 'English', 'target': 'Russian'},
        'own_servers': {
          'active': '',
          'names': {'lm': 'LM Studio'},
        },
        'approved_network_plugins': ['openai_compatible_ocr@127.0.0.1'],
        'screen_tool': {
          'translator_choice': 'same',
          'source_language': 'Japanese',
          'content': 'screens',
          'ocr': {
            'engine': 'openai_compatible_ocr',
            'profile': 'lm',
            'values': {
              'openai_compatible_ocr': {'model': 'qwen-vl'},
            },
            'from_image': true,
            'only_translation': false,
          },
        },
      };
      final s = AppSettings.fromJson(json);
      expect(s.screenTool.profile, ScreenProfile.own, reason: 'a choice cannot be told from a value moved over');
      expect(s.screenOcr.engine, 'openai_compatible_ocr');
      expect(s.screenOcr.profile, 'lm');
      expect(s.screenOcr.fromImage, isTrue);
      expect(s.screenOcr.onlyTranslation, isFalse);
      expect(s.screenTool.sourceLanguage, 'Japanese');
      expect(s.approvedNetworkPlugins, {'openai_compatible_ocr@127.0.0.1'});
      expect(s.screenTool.translatorValues, isEmpty, reason: '"as in the program": the program\'s level');
      // Saved again and read: the same.
      final again = AppSettings.fromJson(s.toJson());
      expect(again.screenTool.profile, ScreenProfile.own);
      expect(again.screenOcr, s.screenOcr);
    });

    test('an offline translator chosen by name keeps "Low" and quick, now shown and changeable', () {
      final s = AppSettings.fromJson({
        'screen_tool': {'translator_choice': 'opus_mt', 'content': 'screens'},
      });
      expect(s.screenTool.profile, ScreenProfile.own);
      expect(s.screenTool.translatorValuesOf('opus_mt'), {'level': 'low', 'quick': true});
      final changed = AppSettings.fromJson(
        (s..screenTool = s.screenTool.withTranslatorValue('opus_mt', 'level', 'high')).toJson(),
      );
      expect(changed.screenTool.translatorValuesOf('opus_mt'), {'level': 'high', 'quick': true});
    });

    test('nothing saved for the screen (a new install): as in the editor; the choice is kept', () {
      expect(AppSettings.fromJson(const {}).screenTool.profile, ScreenProfile.editor);
      expect(AppSettings().screenTool.profile, ScreenProfile.editor);
      final s = AppSettings()..screenTool = const ScreenToolSettings(profile: ScreenProfile.own, detector: 'x');
      final again = AppSettings.fromJson(s.toJson());
      expect(again.screenTool.profile, ScreenProfile.own);
      expect(again.screenTool.detector, 'x');
      expect(AppSettings.fromJson(AppSettings().toJson()).screenTool.profile, ScreenProfile.editor);
    });
  });
}

import 'dart:math' as math;

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:test/test.dart';

/// The lines of a paragraph of a game's title screen (six lines of Japanese,
/// the last one short; boxes of the line detector), from the top left corner
/// of its block (903 × 292).
const _paragraphLines = [
  [1, 0, 901, 37],
  [2, 54, 903, 88],
  [1, 105, 900, 136],
  [1, 155, 886, 190],
  [0, 207, 894, 239],
  [2, 259, 434, 292],
];

/// That paragraph, free text with its lines, its block's top left corner at
/// [x], [y]; [polygon]: the lines as quadrilaterals turned by [degrees].
TextBlock paragraphAt(int x, int y, {bool polygon = false, double degrees = 0, double scale = 1}) {
  int s(int v) => (v * scale).round();
  TextLine line(List<int> l) {
    final b = BBox(x + s(l[0]), y + s(l[1]), x + s(l[2]), y + s(l[3]));
    if (!polygon) return TextLine.box(b);
    final c = b.center, a = degrees * math.pi / 180;
    Point2 turn(num px, num py) {
      final dx = px - c.x, dy = py - c.y;
      return Point2(c.x + dx * math.cos(a) - dy * math.sin(a), c.y + dx * math.sin(a) + dy * math.cos(a));
    }

    return TextLine.polygon([turn(b.x1, b.y1), turn(b.x2, b.y1), turn(b.x2, b.y2), turn(b.x1, b.y2)]);
  }

  return TextBlock(
    xyxy: BBox(x, y, x + s(903), y + s(292)),
    textClass: TextClass.free,
    direction: TextDirection.horizontal,
    lines: [for (final l in _paragraphLines) line(l)],
  );
}

/// [columns] columns of vertical text, [length] long and [thickness] thick,
/// right to left, in a free block at [x], [y].
TextBlock columnsAt(
  int x,
  int y, {
  int columns = 4,
  int length = 300,
  int thickness = 40,
  TextDirection direction = TextDirection.vertical,
  TextClass textClass = TextClass.free,
}) {
  final gap = thickness ~/ 2;
  final width = columns * thickness + (columns - 1) * gap;
  return TextBlock(
    xyxy: BBox(x, y, x + width, y + length),
    textClass: textClass,
    direction: direction,
    lines: [
      for (var i = columns - 1; i >= 0; i--)
        TextLine.box(BBox(x + i * (thickness + gap), y, x + i * (thickness + gap) + thickness, y + length)),
    ],
  );
}

/// An OCR that sends Japanese blocks to the models as "Default" does and
/// notes what each model got, and the size of the picture it was given.
class _RoutingOcr implements OcrEngine {
  final ppocr = <TextBlock>[];
  final mangaOcr = <TextBlock>[];
  final pictures = <(int, int)>[];

  @override
  PluginInfo get info =>
      const PluginInfo(id: 'routing', displayName: 'routing', kind: PluginKind.ocr, privacy: Privacy.local);

  @override
  Future<void> recognize(
    RgbImage image,
    List<TextBlock> blocks, {
    required String sourceLanguage,
    required PluginContext context,
  }) async {
    pictures.add((image.width, image.height));
    await readJapaneseBlocks(
      image,
      blocks,
      ppocr: (group) async {
        ppocr.addAll(group);
        for (final b in group) {
          b.text = '本文';
        }
      },
      mangaOcr: (group) async {
        mangaOcr.addAll(group);
        for (final b in group) {
          b.text = '吹き出し';
        }
      },
    );
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  test('PP-OCR language per source language (original factory)', () {
    expect(ppocrLanguageFor('English'), 'en');
    expect(ppocrLanguageFor('Russian'), 'ru');
    expect(ppocrLanguageFor('Korean'), 'ko');
    expect(ppocrLanguageFor('Chinese'), 'ch');
    expect(ppocrLanguageFor('Japanese'), 'ja');
    for (final l in ['French', 'German', 'Spanish', 'Italian', 'Dutch']) {
      expect(ppocrLanguageFor(l), 'latin');
    }
    expect(() => ppocrLanguageFor('Auto'), throwsUnsupportedError);
    // A source language has its model, or no local model reads its script
    // (the menus mark it "needs another OCR").
    for (final l in Languages.all.where((l) => l.source)) {
      if (ppocrReads(l.name)) {
        expect(ppocrRecModels.containsKey(ppocrLanguageFor(l.name)), isTrue, reason: l.name);
      } else {
        expect(() => ppocrLanguageFor(l.name), throwsUnsupportedError, reason: l.name);
      }
    }
  });

  test('"Auto": a recognizer per script bucket, and the script model', () {
    expect(ppocrLanguageForBucket('latin'), 'latin');
    expect(ppocrLanguageForBucket('cyrillic'), 'ru');
    expect(ppocrLanguageForBucket('japanese'), 'ja');
    expect(ppocrLanguageForBucket('korean'), 'ko');
    expect(ppocrLanguageForBucket('chinese'), 'ch');
    expect(ppocrModelsFor('Auto'), [
      'osd-script-id',
      'ppocr-v5-rec-latin',
      'ppocr-v5-rec-eslav',
      'ppocr-v6-rec-small',
      'ppocr-v5-rec-korean',
    ]);
    final r = builtInRegistry();
    expect(r.info('default').requiredModels('Auto'), containsAll(['osd-script-id', 'manga-ocr-mobile']));
    expect(r.info('windows_ocr').requiredModels('Auto'), ['osd-script-id']);
    expect(r.info('windows_ocr').requiredModels('English'), isEmpty);
    for (final bucket in scriptOcrBuckets.values) {
      expect(windowsOcrBucketLanguages[bucket], isNotEmpty, reason: bucket);
    }
  });

  test('large free-text blocks go to PaddleOCR for Japanese', () {
    TextBlock block(BBox box, TextClass cls) => TextBlock(xyxy: box, textClass: cls);
    expect(shouldOverrideToPpocr(block(const BBox(0, 0, 100, 400), TextClass.free), 1000, 1000), isTrue);
    expect(shouldOverrideToPpocr(block(const BBox(0, 0, 600, 50), TextClass.free), 1000, 1000), isTrue);
    expect(shouldOverrideToPpocr(block(const BBox(0, 0, 100, 400), TextClass.bubble), 1000, 1000), isFalse);
    expect(shouldOverrideToPpocr(block(const BBox(0, 0, 100, 100), TextClass.free), 1000, 1000), isFalse);
  });

  group('Japanese free text: a paragraph of horizontal lines goes to PaddleOCR by its own shape', () {
    // The frames of the measurement of 2026-11-28 (the same pixels of the
    // paragraph): manga-ocr read none of its 171 characters, PaddleOCR all.
    const frames = {
      'a tight frame': (12, 12, 927, 316),
      'the window': (50, 423, 1065, 1419),
      'a whole screen 1920 × 1080': (477, 423, 1920, 1080),
      'a whole screen 2560 × 1440': (797, 433, 2560, 1440),
      'a whole screen 2560 × 1440, in its corner': (1650, 1140, 2560, 1440),
    };
    for (final MapEntry(key: name, value: (x, y, w, h)) in frames.entries) {
      test(name, () {
        final b = paragraphAt(x, y);
        expect(isHorizontalParagraph(b), isTrue);
        expect(shouldOverrideToPpocr(b, w, h), isTrue);
        expect(isHorizontalParagraph(paragraphAt(x, y, polygon: true)), isTrue);
        expect(shouldOverrideToPpocr(paragraphAt(x, y, polygon: true, degrees: 5), w, h), isTrue);
        // Enlarged for reading (×1.5, ×2) or smaller (a screenshot scaled down): the same.
        for (final scale in [0.5, 1.5, 2.0]) {
          expect(isHorizontalParagraph(paragraphAt(x, y, scale: scale)), isTrue, reason: '×$scale');
        }
      });
    }

    test('on a whole screen the share of the frame alone said manga-ocr (the bug)', () {
      for (final (x, y, w, h) in [frames['a whole screen 1920 × 1080']!, frames['a whole screen 2560 × 1440']!]) {
        final b = paragraphAt(x, y)..lines = [];
        expect(shouldOverrideToPpocr(b, w, h), isFalse, reason: '$w × $h, no lines known: the original rule');
        expect(shouldOverrideToPpocr(paragraphAt(x, y), w, h), isTrue, reason: '$w × $h, with its lines');
      }
    });

    test('vertical manga keeps manga-ocr; in a frame it fills, the original rule as before', () {
      expect(isHorizontalParagraph(columnsAt(1200, 300)), isFalse);
      expect(shouldOverrideToPpocr(columnsAt(1200, 300), 2560, 1440), isFalse);
      expect(shouldOverrideToPpocr(columnsAt(1200, 300), 1920, 1080), isFalse);
      // Columns whose direction is not known, or short columns side by side.
      expect(shouldOverrideToPpocr(columnsAt(1200, 300, direction: TextDirection.unknown), 2560, 1440), isFalse);
      expect(shouldOverrideToPpocr(columnsAt(600, 300, columns: 12, length: 160), 2560, 1440), isFalse);
      expect(
        shouldOverrideToPpocr(
          columnsAt(600, 300, columns: 12, length: 160, direction: TextDirection.horizontal),
          2560,
          1440,
        ),
        isFalse,
      );
      // A tight frame around the columns: large in it, PaddleOCR as in the original.
      expect(shouldOverrideToPpocr(columnsAt(10, 10), 240, 320), isTrue);
      // Columns cut across into rows (taller than wide): not a paragraph.
      final rows = TextBlock(
        xyxy: const BBox(100, 100, 300, 452),
        textClass: TextClass.free,
        direction: TextDirection.horizontal,
        lines: [for (var y = 100; y < 452; y += 44) TextLine.box(BBox(100, y, 300, y + 40))],
      );
      expect(isHorizontalParagraph(rows), isFalse);
      expect(shouldOverrideToPpocr(rows, 2560, 1440), isFalse);
    });

    test('bubbles, one line, short lines, lines not known or not clear: as in the original', () {
      TextBlock free(BBox box, List<TextLine> lines, {TextClass textClass = TextClass.free}) =>
          TextBlock(xyxy: box, textClass: textClass, direction: TextDirection.horizontal, lines: lines);
      // The same paragraph in a bubble: manga-ocr, in any frame.
      expect(shouldOverrideToPpocr(paragraphAt(797, 433)..textClass = TextClass.bubble, 2560, 1440), isFalse);
      expect(shouldOverrideToPpocr(paragraphAt(12, 12)..textClass = TextClass.bubble, 927, 316), isFalse);
      expect(shouldOverrideToPpocr(paragraphAt(797, 433)..textClass = TextClass.unknown, 2560, 1440), isFalse);
      // One long line.
      final one = free(const BBox(800, 400, 1700, 437), [const TextLine.box(BBox(800, 400, 1700, 437))]);
      expect(isHorizontalParagraph(one), isFalse);
      expect(shouldOverrideToPpocr(one, 2560, 1440), isFalse);
      expect(shouldOverrideToPpocr(one, 1000, 600), isTrue, reason: 'over half the width: the original rule');
      // Two short lines (a short caption): four characters each.
      final short = free(const BBox(800, 400, 960, 490), [
        const TextLine.box(BBox(800, 400, 960, 440)),
        const TextLine.box(BBox(800, 450, 960, 490)),
      ]);
      expect(shouldOverrideToPpocr(short, 2560, 1440), isFalse);
      // Lines not known (a box drawn by hand): the share of the picture.
      expect(shouldOverrideToPpocr(paragraphAt(797, 433)..lines = [], 2560, 1440), isFalse);
      expect(shouldOverrideToPpocr(paragraphAt(12, 12)..lines = [], 927, 316), isTrue);
      // Marked vertical: not a paragraph, whatever its lines.
      expect(isHorizontalParagraph(paragraphAt(797, 433)..direction = TextDirection.vertical), isFalse);
      // Two long lines side by side, one with a column, a leaning or odd polygon.
      final sideBySide = free(const BBox(800, 400, 1800, 440), [
        const TextLine.box(BBox(800, 400, 1290, 440)),
        const TextLine.box(BBox(1310, 400, 1800, 440)),
      ]);
      expect(isHorizontalParagraph(sideBySide), isFalse);
      final withColumn = paragraphAt(797, 433)..lines.add(const TextLine.box(BBox(1650, 433, 1690, 725)));
      expect(isHorizontalParagraph(withColumn), isFalse);
      expect(isHorizontalParagraph(paragraphAt(797, 433, polygon: true, degrees: 45)), isFalse);
      final odd = paragraphAt(797, 433)
        ..lines.add(const TextLine.polygon([Point2(800, 700), Point2(900, 700), Point2(900, 720)]));
      expect(isHorizontalParagraph(odd), isFalse);
      expect(horizontalLineShape(const TextLine.box(BBox(5, 5, 5, 9))), isNull);
    });

    test('the model told for a block (the screen\'s last reading, `cts ocr`): the same rule', () {
      final b = paragraphAt(797, 433);
      expect(defaultOcrEngineOf(b, 'Japanese', 2560, 1440), 'PP-OCR ja');
      expect(defaultOcrEngineOf(columnsAt(1200, 300), 'Japanese', 2560, 1440), 'manga-ocr');
      // "Auto": by the language each block was found in.
      expect(defaultOcrEngineOf(b..sourceLang = 'ja', Languages.auto, 2560, 1440), 'PP-OCR ja');
      expect(defaultOcrEngineOf(columnsAt(1200, 300)..sourceLang = 'ja', Languages.auto, 2560, 1440), 'manga-ocr');
      expect(defaultOcrEngineOf(paragraphAt(797, 433)..sourceLang = 'en', Languages.auto, 2560, 1440), 'PP-OCR');
      expect(defaultOcrEngineOf(columnsAt(1200, 300), 'English', 2560, 1440), 'PP-OCR');
    });

    test('the Default engine sends each block to its model', () async {
      final image = RgbImage.filled(2560, 1440, 24, 24, 24);
      final paragraph = paragraphAt(797, 433);
      final bubble = TextBlock(
        xyxy: const BBox(100, 100, 220, 300),
        textClass: TextClass.bubble,
        direction: TextDirection.vertical,
        lines: [const TextLine.box(BBox(160, 110, 200, 290)), const TextLine.box(BBox(110, 110, 150, 290))],
      );
      final columns = columnsAt(1900, 300);
      final title = TextBlock(xyxy: const BBox(100, 1200, 1500, 1400), textClass: TextClass.free);
      final calls = <(String, List<TextBlock>)>[];
      await readJapaneseBlocks(
        image,
        [bubble, paragraph, columns, title],
        ppocr: (group) async => calls.add(('ppocr', group)),
        mangaOcr: (group) async => calls.add(('manga', group)),
      );
      expect(calls.map((c) => c.$1), ['ppocr', 'manga']);
      expect(calls[0].$2, [paragraph, title]);
      expect(calls[1].$2, [bubble, columns]);
      // Nothing for a model: it is not called.
      calls.clear();
      await readJapaneseBlocks(
        image,
        [bubble],
        ppocr: (group) async => calls.add(('ppocr', group)),
        mangaOcr: (group) async => calls.add(('manga', group)),
      );
      expect(calls.map((c) => c.$1), ['manga']);
    });

    test('read from an enlarged copy: the model the OCR took is the one the block tells afterwards', () async {
      // Small lines (12 px) on a whole screen: the paragraph is read from an
      // enlarged piece, on a canvas of another size than the screen.
      final image = RgbImage.filled(2560, 1440, 255, 255, 255);
      final small = paragraphAt(1700, 1200, scale: 1 / 3)..fixedLines = true;
      final one = TextBlock(
        xyxy: const BBox(300, 300, 420, 314),
        textClass: TextClass.bubble,
        lines: [const TextLine.box(BBox(300, 300, 420, 314))],
        fixedLines: true,
      );
      for (final b in [small, one]) {
        for (final l in b.lines) {
          final box = l.axisBox;
          for (var y = box.y1 + 2; y < box.y2 - 2; y++) {
            image.data.fillRange(image.offset(box.x1, y), image.offset(box.x2, y), 0);
          }
        }
      }
      final lines = List.of(small.lines);
      final ocr = _RoutingOcr();
      final reading = await readBlocks(
        ocr,
        image,
        [small, one],
        sourceLanguage: 'Japanese',
        context: PluginContext(log: EventLog.silent()),
        upscaler: PlainTextUpscaler(plainX15Info, 1.5),
      );
      expect(reading.scaled, isTrue);
      expect(ocr.pictures, isNot(contains((2560, 1440))), reason: 'read on a canvas: ${ocr.pictures}');
      expect(ocr.ppocr, [small]);
      expect(ocr.mangaOcr, [one]);
      // Back on the page: the same box and lines, and the same model told.
      expect(small.lines, lines);
      expect(shouldOverrideToPpocr(small, image.width, image.height), isTrue);
      expect(shouldOverrideToPpocr(one, image.width, image.height), isFalse);
    });
  });

  test('Windows OCR language tags', () {
    const installed = ['en-US', 'ru', 'zh-Hans-CN', 'ja'];
    expect(windowsOcrLanguageTag('English', installed), 'en-US');
    expect(windowsOcrLanguageTag('Russian', installed), 'ru');
    expect(windowsOcrLanguageTag('Chinese', installed), 'zh-Hans-CN');
    expect(windowsOcrLanguageTag('Japanese', installed), 'ja');
    expect(windowsOcrLanguageTag('Korean', installed), isNull);
    expect(windowsOcrInstallHint('Korean'), contains('Language.OCR~~~ko-KR~0.0.1.0'));
  });

  test('registry has the OCR plugins', () {
    final r = builtInRegistry();
    for (final id in ['default', 'ppocr', 'manga_ocr', 'windows_ocr']) {
      expect(r.all.map((i) => i.id), contains(id));
    }
  });
}

/// The original's "Default" OCR: manga-ocr for Japanese, PaddleOCR for every
/// other language. Port of the routing in `modules/ocr/factory.py` and
/// `modules/ocr/processor.py`.
library;

import 'dart:math' as math;

import 'package:ct_core/ct_core.dart';
import 'package:ct_onnx/ct_onnx.dart';

import 'manga_ocr.dart';
import 'ppocr.dart';
import 'script_id.dart';

const defaultOcrInfo = PluginInfo(
  id: 'default',
  displayName: 'Default (PaddleOCR, manga-ocr for Japanese)',
  description: 'Picks the best local OCR model for the source language.',
  kind: PluginKind.ocr,
  privacy: Privacy.local,
  platforms: {PlatformId.windows, PlatformId.android, PlatformId.linux, PlatformId.macos},
  models: ['ppocr-v5-rec-en'],
  modelsForLanguage: _defaultOcrModels,
  readsLanguage: ppocrReads,
);

/// Japanese: manga-ocr, plus PaddleOCR for paragraphs and large free text.
/// "Auto" may meet any script, Japanese included.
List<String> _defaultOcrModels(String sourceLanguage) => switch (sourceLanguage) {
  'Japanese' => ['manga-ocr-mobile', ...ppocrModelsFor('Japanese')],
  Languages.auto => [...ppocrModelsFor(sourceLanguage), 'manga-ocr-mobile'],
  _ => ppocrModelsFor(sourceLanguage),
};

final defaultOcrFactory = PluginFactory<OcrEngine>(defaultOcrInfo, (config, env) async {
  final device = env.useGpu ? OrtDevice.directml : OrtDevice.cpu;
  return DefaultOcrEngine(
    PpocrEngine(env.models, device: device, log: env.log),
    MangaOcrEngine(env.models, log: env.log),
  );
});

/// `_should_override_to_ppocr`: free-text blocks that PaddleOCR reads even
/// for Japanese. Not in the original: a paragraph of clearly horizontal lines
/// ([isHorizontalParagraph]), told by the block and its lines alone, so the
/// same text goes to the same model in a tight frame and on a whole screen
/// (manga-ocr read nothing of a six-line paragraph of a game, PaddleOCR all
/// of it; 2026-11-28). Everything else as in the original: large blocks
/// (titles, captions spanning the page), by their share of [imageWidth] ×
/// [imageHeight].
bool shouldOverrideToPpocr(TextBlock block, int imageWidth, int imageHeight) {
  if (block.textClass != TextClass.free) return false;
  if (isHorizontalParagraph(block)) return true;
  final b = block.xyxy;
  return b.height / imageHeight > 0.30 || b.width / imageWidth > 0.50;
}

/// A long line of a paragraph: at least this many times as long as it is
/// thick (about as many Japanese characters).
const paragraphLongLine = 6.0;

/// A line thicker than this many times its length is a column (the line
/// check takes found lines for vertical the same way).
const paragraphColumnLine = 1.25;

/// The longest a line quadrilateral may lean and still be horizontal
/// (degrees).
const paragraphMaxLean = 30.0;

/// [block] is a paragraph of clearly horizontal lines: not vertical, not
/// taller than wide, at least two lines, every one measurable (a box or a
/// quadrilateral) and none a column, at least two of them long
/// ([paragraphLongLine]), one under another. Only shapes count (lengths
/// against thicknesses), not pixels: the answer is the same on the page and
/// on an enlarged copy, wherever the block is. Anything unclear (one line,
/// lines not known, vertical text, lines side by side) is not.
bool isHorizontalParagraph(TextBlock block) {
  if (block.direction == TextDirection.vertical) return false;
  final box = block.xyxy;
  if (box.isEmpty || box.height > box.width || block.lines.length < 2) return false;
  final shapes = <({double along, double across, double centerY})>[];
  for (final l in block.lines) {
    final s = horizontalLineShape(l);
    if (s == null || s.across > paragraphColumnLine * s.along) return false;
    shapes.add(s);
  }
  if (shapes.where((s) => s.along >= paragraphLongLine * s.across).length < 2) return false;
  shapes.sort((a, b) => a.centerY.compareTo(b.centerY));
  for (var i = 1; i < shapes.length; i++) {
    final a = shapes[i - 1], b = shapes[i];
    if (b.centerY - a.centerY < 0.5 * math.min(a.across, b.across)) return false;
  }
  return true;
}

/// Length, thickness and the height of the middle of a line read from left
/// to right: a box as it is, a quadrilateral (top left, top right, bottom
/// right, bottom left, as `cropQuad` takes it) by its sides; null for a
/// degenerate line, another polygon or a quadrilateral leaning more than
/// [paragraphMaxLean].
({double along, double across, double centerY})? horizontalLineShape(TextLine line) {
  final p = line.polygon;
  if (p == null) {
    final b = line.box!;
    if (b.isEmpty) return null;
    return (along: b.width.toDouble(), across: b.height.toDouble(), centerY: b.center.y);
  }
  if (p.length != 4 || p.any((q) => !q.x.isFinite || !q.y.isFinite)) return null;
  double dist(Point2 a, Point2 b) => math.sqrt((a.x - b.x) * (a.x - b.x) + (a.y - b.y) * (a.y - b.y));
  final along = math.max(dist(p[0], p[1]), dist(p[3], p[2]));
  final across = math.max(dist(p[0], p[3]), dist(p[1], p[2]));
  if (along < 1 || across < 1) return null;
  final dx = (p[1].x - p[0].x) + (p[2].x - p[3].x), dy = (p[1].y - p[0].y) + (p[2].y - p[3].y);
  if (dx <= 0 || dy.abs() > dx * math.tan(paragraphMaxLean * math.pi / 180)) return null;
  return (along: along, across: across, centerY: (p[0].y + p[1].y + p[2].y + p[3].y) / 4);
}

/// `_dispatch_with_override` for manga-ocr: the blocks of Japanese text that
/// [shouldOverrideToPpocr] picks on [image] are read by [ppocr], the others
/// by [mangaOcr] (each called once, and only with blocks to read).
Future<void> readJapaneseBlocks(
  RgbImage image,
  List<TextBlock> blocks, {
  required Future<void> Function(List<TextBlock> blocks) ppocr,
  required Future<void> Function(List<TextBlock> blocks) mangaOcr,
}) async {
  final override = [
    for (final b in blocks)
      if (shouldOverrideToPpocr(b, image.width, image.height)) b,
  ];
  final normal = [
    for (final b in blocks)
      if (!override.contains(b)) b,
  ];
  if (override.isNotEmpty) await ppocr(override);
  if (normal.isNotEmpty) await mangaOcr(normal);
}

/// The model that reads [b] with "Default" ("PP-OCR", "PP-OCR ja" or
/// "manga-ocr"; for the screen's last reading and `cts ocr`), [source] set,
/// on a picture [width] × [height]: [shouldOverrideToPpocr] on the block as
/// it came back (its box and lines on the page again after an enlarged
/// reading). With "Auto", the language each block was found in.
String defaultOcrEngineOf(TextBlock b, String source, int width, int height) {
  final japanese = source == 'Japanese' || (source == Languages.auto && b.sourceLang == 'ja');
  if (!japanese) return 'PP-OCR';
  return shouldOverrideToPpocr(b, width, height) ? 'PP-OCR ja' : 'manga-ocr';
}

class DefaultOcrEngine implements OcrEngine, CjkOcrRetry {
  DefaultOcrEngine(this.ppocr, this.mangaOcr);

  final PpocrEngine ppocr;
  final MangaOcrEngine mangaOcr;

  @override
  PluginInfo get info => defaultOcrInfo;

  @override
  Future<void> recognize(
    RgbImage image,
    List<TextBlock> blocks, {
    required String sourceLanguage,
    required PluginContext context,
  }) async {
    if (sourceLanguage == Languages.auto) {
      return recognizeAuto(ppocr.scripts, image, blocks, context, (bucket, group) async {
        if (bucket == 'japanese') return _readJapanese(image, group, context);
        await ppocr.read(image, group, ppocrLanguageForBucket(bucket), context);
      });
    }
    if (sourceLanguage != 'Japanese') {
      return ppocr.recognize(image, blocks, sourceLanguage: sourceLanguage, context: context);
    }
    applySourceLanguage(blocks, sourceLanguage);
    await _readJapanese(image, blocks, context);
  }

  Future<void> _readJapanese(RgbImage image, List<TextBlock> blocks, PluginContext context) => readJapaneseBlocks(
    image,
    blocks,
    ppocr: (group) => ppocr.read(image, group, 'ja', context),
    mangaOcr: (group) {
      ppocr.forgetConfidence(group);
      return mangaOcr.recognize(image, group, sourceLanguage: 'Japanese', context: context);
    },
  );

  @override
  Future<Set<TextBlock>> retryCjk(
    RgbImage image,
    List<TextBlock> blocks,
    String sourceLanguage,
    PluginContext context,
  ) => ppocr.retryCjk(image, blocks, sourceLanguage, context);

  @override
  Future<void> dispose() async {
    await ppocr.dispose();
    await mangaOcr.dispose();
  }
}

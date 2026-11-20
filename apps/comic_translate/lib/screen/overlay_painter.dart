/// The picture shown over an area of the screen: for each block of text a
/// plate with its translation, sized to fit (the owner's idea of 2026-11-19:
/// a dark plate over the original, no cleaning, so it is quick; or a plate
/// of the background's colour, "in place").
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart' show IconData, Icons;
import 'package:flutter/painting.dart';

/// Overlay ids: the buttons of frame N are [chipOverlayBase] + N; the ball.
const chipOverlayBase = 2000000;
const ballOverlayId = 3000000;

Future<Uint8List> _rgba(ui.Picture picture, int width, int height) async {
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

void _icon(Canvas canvas, IconData icon, Offset centre, double size, Color colour) {
  final tp = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: size, color: colour),
    ),
    textDirection: ui.TextDirection.ltr,
  )..layout();
  tp.paint(canvas, centre - Offset(tp.width / 2, tp.height / 2));
}

/// The ball (premultiplied RGBA, [size] × [size]): a smooth circle with the
/// translate icon, its ring telling the state, and how many frames there are.
Future<Uint8List> paintBall(int size, {required Color fill, required Color ring, int count = 0}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final c = Offset(size / 2, size / 2);
  final r = size / 2 - 1.5;
  final stroke = size * 0.07;
  canvas.drawCircle(
    c,
    r,
    Paint()
      ..color = const Color(0x55000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
  );
  canvas.drawCircle(
    c,
    r - 1,
    Paint()
      ..color = fill
      ..isAntiAlias = true,
  );
  canvas.drawCircle(
    c,
    r - 1 - stroke / 2,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = ring
      ..isAntiAlias = true,
  );
  _icon(canvas, Icons.translate, c, size * 0.46, const Color(0xFFFFFFFF));
  if (count > 0) {
    final badge = Offset(size * 0.76, size * 0.24);
    canvas.drawCircle(badge, size * 0.15, Paint()..color = const Color(0xFFFFFFFF));
    final tp = TextPainter(
      text: TextSpan(
        text: '$count',
        style: TextStyle(color: fill, fontSize: size * 0.2, fontWeight: FontWeight.bold),
      ),
      textDirection: ui.TextDirection.ltr,
    )..layout();
    tp.paint(canvas, badge - Offset(tp.width / 2, tp.height / 2));
  }
  return _rgba(recorder.endRecording(), size, size);
}

/// The buttons of a frame (premultiplied RGBA, [width] × [height], two
/// cells): hide or show its translation, and remove it.
Future<Uint8List> paintChip(int width, int height, {required bool hidden}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final rect = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(height / 2)),
    Paint()..color = const Color(0xE0202020),
  );
  canvas.drawLine(
    Offset(width / 2, height * 0.2),
    Offset(width / 2, height * 0.8),
    Paint()
      ..color = const Color(0x66FFFFFF)
      ..strokeWidth = 1,
  );
  final icon = height * 0.62;
  _icon(
    canvas,
    hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
    Offset(width / 4, height / 2),
    icon,
    hidden ? const Color(0xFFFFB74D) : const Color(0xFFFFFFFF),
  );
  _icon(canvas, Icons.close, Offset(width * 3 / 4, height / 2), icon, const Color(0xFFFFFFFF));
  return _rgba(recorder.endRecording(), width, height);
}

/// Overlay ids of the outlines of a frame set (far from the frames' own).
const outlineOverlayBase = 1000000;

/// A frame of a remembered set shown as an outline with its [label], so the
/// user sees where the set will read (premultiplied RGBA, [width] × [height]).
Future<Uint8List> paintOutline(int width, int height, String label, {bool watch = false}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final colour = watch ? const Color(0xFF69F0AE) : const Color(0xFF4FC3F7);
  final rect = Rect.fromLTWH(1, 1, width - 2.0, height - 2.0);
  canvas.drawRect(rect, Paint()..color = colour.withValues(alpha: 0.08));
  canvas.drawRect(
    rect,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = colour,
  );
  final tag =
      (ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: TextAlign.left, fontSize: 12, maxLines: 1, ellipsis: '…'))
            ..pushStyle(ui.TextStyle(color: const Color(0xFF000000), fontSize: 12))
            ..addText(label))
          .build()
        ..layout(ui.ParagraphConstraints(width: math.max(20, width - 12.0)));
  final tagWidth = math.min(tag.longestLine + 8, width - 4.0);
  canvas.drawRect(Rect.fromLTWH(2, 2, tagWidth, tag.height + 2), Paint()..color = colour);
  canvas.drawParagraph(tag, const Offset(6, 3));
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

/// A translation laid out over the area: its plate and font size.
class ScreenPlate {
  const ScreenPlate(this.box, this.text, this.fontSize, {this.fits = true});

  final BBox box;
  final String text;
  final double fontSize;

  /// False when even the smallest size needed a taller plate than the block.
  final bool fits;
}

/// Height of [text] at [fontSize] wrapped to [maxWidth].
typedef MeasureText = double Function(String text, double fontSize, double maxWidth);

/// Padding inside a plate and around the block, px.
const plateInset = 3;
const minPlateFont = 10.0;
const maxPlateFont = 40.0;

/// Width of [text] on one line at [fontSize].
typedef MeasureWidth = double Function(String text, double fontSize);

/// A crude [MeasureWidth] (an average letter is 0.6 of the size wide), for
/// tests and when the font is not at hand.
double roughWidth(String text, double fontSize) => text.length * fontSize * 0.6;

final _space = RegExp(r'\s+');

/// Plates for the translated [blocks] of an area of [width] × [height]: over
/// each block (a little bigger), the biggest font up to about the original's
/// line height at which the text fits and no word is broken; when even
/// [minPlateFont] does not fit, the plate grows (wider for a long word, then
/// down). Blocks of one paragraph (one under the other, overlapping
/// sideways) get one size, the smallest of theirs: a sentence found in
/// pieces ("STOP / AND / HIDE!") does not jump between sizes.
List<ScreenPlate> layoutPlates(
  List<TextBlock> blocks,
  int width,
  int height,
  MeasureText measure, {
  MeasureWidth widthOf = roughWidth,
  bool sizeEach = false,
}) {
  final found = <({BBox box, String text, double size, bool fits, double line})>[];
  for (final b in blocks) {
    final text = b.translation.trim();
    if (text.isEmpty) continue;
    var box = BBox(
      math.max(0, b.xyxy.x1 - plateInset),
      math.max(0, b.xyxy.y1 - plateInset),
      math.min(width, b.xyxy.x2 + plateInset),
      math.min(height, b.xyxy.y2 + plateInset),
    );
    if (box.width <= 2 * plateInset || box.height <= 0) continue;
    final lineHeight = b.xyxy.height / math.max(1, b.lines.length);
    final words = text.split(_space).where((w) => w.isNotEmpty).toList();
    double widest(double size) => words.fold(0.0, (m, w) => math.max(m, widthOf(w, size)));
    var innerWidth = (box.width - 2 * plateInset).toDouble();
    final innerHeight = (box.height - 2 * plateInset).toDouble();
    final top = (lineHeight * 0.85).clamp(minPlateFont, maxPlateFont).floorToDouble();
    double? size;
    for (var s = top; s >= minPlateFont; s -= 1) {
      if (widest(s) <= innerWidth && measure(text, s, innerWidth) <= innerHeight) {
        size = s;
        break;
      }
    }
    if (size != null) {
      found.add((box: box, text: text, size: size, fits: true, line: lineHeight));
      continue;
    }
    // Wider for the longest word (centred), then down for the lines.
    final wordWidth = widest(minPlateFont).ceil() + 2;
    if (wordWidth > innerWidth) {
      final grow = wordWidth - innerWidth.floor();
      final x1 = math.max(0, box.x1 - grow ~/ 2 - 1);
      box = BBox(x1, box.y1, math.min(width, x1 + wordWidth + 2 * plateInset), box.y2);
      innerWidth = (box.width - 2 * plateInset).toDouble();
    }
    final need = measure(text, minPlateFont, innerWidth).ceil() + 2 * plateInset;
    box = BBox(box.x1, box.y1, box.x2, math.max(box.y2, math.min(height, box.y1 + need)));
    found.add((box: box, text: text, size: minPlateFont, fits: false, line: lineHeight));
  }

  // Paragraphs: plates one under the other that overlap sideways.
  final group = List<int>.generate(found.length, (i) => i);
  int root(int i) => group[i] == i ? i : (group[i] = root(group[i]));
  for (var i = 0; i < found.length; i++) {
    for (var j = i + 1; j < found.length; j++) {
      final a = found[i].box, c = found[j].box;
      final overlap = math.min(a.x2, c.x2) - math.max(a.x1, c.x1);
      final narrower = math.min(a.width, c.width);
      final gap = math.max(a.y1, c.y1) - math.min(a.y2, c.y2);
      final line = math.max(found[i].line, found[j].line);
      final similar = math.min(found[i].line, found[j].line) >= line / 2;
      if (!sizeEach && similar && overlap >= narrower * 0.3 && gap <= line * 1.2) group[root(i)] = root(j);
    }
  }
  // The smallest size of the pieces that fit; a piece that did not fit at
  // all (its plate grew) keeps its own and does not shrink the others.
  final smallest = <int, double>{};
  for (var i = 0; i < found.length; i++) {
    if (!found[i].fits) continue;
    final r = root(i);
    smallest[r] = math.min(smallest[r] ?? double.infinity, found[i].size);
  }
  return [
    for (var i = 0; i < found.length; i++)
      ScreenPlate(found[i].box, found[i].text, found[i].fits ? smallest[root(i)]! : found[i].size, fits: found[i].fits),
  ];
}

ui.Paragraph _paragraph(String text, double size, Color color, double width) {
  final builder = ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: TextAlign.center, fontSize: size, height: 1.15))
    ..pushStyle(ui.TextStyle(color: color, fontSize: size, height: 1.15))
    ..addText(text);
  return builder.build()..layout(ui.ParagraphConstraints(width: width));
}

/// [MeasureWidth] with the system font: one line, no wrapping.
double measureWidthWithSystemFont(String text, double fontSize) =>
    _paragraph(text, fontSize, const Color(0xFFFFFFFF), double.infinity).maxIntrinsicWidth;

/// [MeasureText] with the system font, as the plates are drawn.
double measureWithSystemFont(String text, double fontSize, double maxWidth) =>
    _paragraph(text, fontSize, const Color(0xFFFFFFFF), maxWidth).height;

/// The colour of the paper around [box] in [area] (the median of a ring just
/// outside it) and a text colour that reads on it.
(Color, Color) inPlaceColours(RgbImage area, BBox box) {
  final rs = <int>[], gs = <int>[], bs = <int>[];
  void take(int x, int y) {
    if (x < 0 || y < 0 || x >= area.width || y >= area.height) return;
    final o = (y * area.width + x) * 3;
    rs.add(area.data[o]);
    gs.add(area.data[o + 1]);
    bs.add(area.data[o + 2]);
  }

  const out = 2;
  for (var x = box.x1 - out; x < box.x2 + out; x++) {
    take(x, box.y1 - out);
    take(x, box.y2 + out - 1);
  }
  for (var y = box.y1 - out; y < box.y2 + out; y++) {
    take(box.x1 - out, y);
    take(box.x2 + out - 1, y);
  }
  if (rs.isEmpty) return (const Color(0xFFFFFFFF), const Color(0xFF000000));
  int median(List<int> v) => (v..sort())[v.length ~/ 2];
  final r = median(rs), g = median(gs), b = median(bs);
  final light = (r * 299 + g * 587 + b * 114) / 1000 > 140;
  return (Color.fromARGB(255, r, g, b), light ? const Color(0xFF111111) : const Color(0xFFF5F5F5));
}

/// The plates drawn on a transparent picture of [width] × [height], as
/// premultiplied RGBA (what the overlay window shows). [area] is the
/// screen under it, for the "in place" colours.
Future<Uint8List> paintPlates(
  List<ScreenPlate> plates,
  int width,
  int height,
  ScreenLook look, {
  RgbImage? area,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  for (final p in plates) {
    final rect = Rect.fromLTRB(p.box.x1.toDouble(), p.box.y1.toDouble(), p.box.x2.toDouble(), p.box.y2.toDouble());
    final (Color paper, Color ink) = switch (look) {
      ScreenLook.plate => (const Color(0xE6202020), const Color(0xFFFFFFFF)),
      ScreenLook.inPlace =>
        area == null ? (const Color(0xFFFFFFFF), const Color(0xFF000000)) : inPlaceColours(area, p.box),
    };
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)), Paint()..color = paper);
    final inner = rect.deflate(plateInset.toDouble());
    final para = _paragraph(p.text, p.fontSize, ink, inner.width);
    final dy = math.max(0.0, (inner.height - para.height) / 2);
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawParagraph(para, Offset(inner.left, inner.top + dy));
    canvas.restore();
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

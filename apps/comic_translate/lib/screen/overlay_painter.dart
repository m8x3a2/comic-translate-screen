/// The picture shown over an area of the screen: for each block of text a
/// plate with its translation, sized to fit (the owner's idea of 2026-11-19:
/// a dark plate over the original, no cleaning, so it is quick; or a plate
/// of the background's colour, "in place").
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/painting.dart';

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

/// Plates for the translated [blocks] of an area of [width] × [height]: over
/// each block (a little bigger), the biggest font up to about the original's
/// line height that fits; when even [minPlateFont] does not fit, the plate
/// grows downwards.
List<ScreenPlate> layoutPlates(List<TextBlock> blocks, int width, int height, MeasureText measure) {
  final plates = <ScreenPlate>[];
  for (final b in blocks) {
    final text = b.translation.trim();
    if (text.isEmpty) continue;
    final box = BBox(
      math.max(0, b.xyxy.x1 - plateInset),
      math.max(0, b.xyxy.y1 - plateInset),
      math.min(width, b.xyxy.x2 + plateInset),
      math.min(height, b.xyxy.y2 + plateInset),
    );
    if (box.width <= 2 * plateInset || box.height <= 0) continue;
    final lineHeight = b.xyxy.height / math.max(1, b.lines.length);
    final innerWidth = (box.width - 2 * plateInset).toDouble();
    final innerHeight = (box.height - 2 * plateInset).toDouble();
    final top = (lineHeight * 0.85).clamp(minPlateFont, maxPlateFont).floorToDouble();
    ScreenPlate? found;
    for (var size = top; size >= minPlateFont; size -= 1) {
      if (measure(text, size, innerWidth) <= innerHeight) {
        found = ScreenPlate(box, text, size);
        break;
      }
    }
    if (found == null) {
      final need = measure(text, minPlateFont, innerWidth).ceil() + 2 * plateInset;
      found = ScreenPlate(
        BBox(box.x1, box.y1, box.x2, math.min(height, box.y1 + need)),
        text,
        minPlateFont,
        fits: false,
      );
    }
    plates.add(found);
  }
  return plates;
}

ui.Paragraph _paragraph(String text, double size, Color color, double width) {
  final builder = ui.ParagraphBuilder(ui.ParagraphStyle(textAlign: TextAlign.center, fontSize: size, height: 1.15))
    ..pushStyle(ui.TextStyle(color: color, fontSize: size, height: 1.15))
    ..addText(text);
  return builder.build()..layout(ui.ParagraphConstraints(width: width));
}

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

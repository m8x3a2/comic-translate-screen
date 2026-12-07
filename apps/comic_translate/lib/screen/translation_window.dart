/// The window of a frame's translation ("In a window", the owner's idea of
/// 2026-11-26: the text is read in one place and its translation shown in
/// another): a plate of the style's colours with a bar on top (drag it to
/// move the window; copy and close buttons) and a grip at the bottom-right
/// corner to stretch it. A picture like the ball's menu: the same layout is
/// painted and hit-tested.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ct_core/ct_core.dart' hide TextDirection;
import 'package:flutter/material.dart' show IconData, Icons;
import 'package:flutter/painting.dart';

import 'overlay_painter.dart';

/// The parts of the window a click can be on.
enum WindowPart { bar, copy, close, grip, body }

/// Sizes of the window, logical pixels.
abstract final class TranslationWindowSizes {
  static const bar = 24.0;
  static const grip = 18.0;
  static const minWidth = 160.0;
  static const minHeight = 64.0;
  static const defaultWidth = 360.0;
  static const defaultHeight = 140.0;
  static const pad = 10.0;

  /// The size of the text by itself, before the style's scale.
  static const text = 16.0;
}

/// The part of a window of [width] × [height] (physical pixels) at [x], [y]
/// (physical pixels from its top-left corner).
WindowPart windowPartAt(double x, double y, int width, int height, double scale) {
  final bar = TranslationWindowSizes.bar * scale, grip = TranslationWindowSizes.grip * scale;
  if (y < bar) {
    if (x >= width - bar) return WindowPart.close;
    if (x >= width - 2 * bar) return WindowPart.copy;
    return WindowPart.bar;
  }
  if (x >= width - grip && y >= height - grip) return WindowPart.grip;
  return WindowPart.body;
}

/// Where a new window of a frame at [frame] goes on [screen] (physical
/// pixels): where the last one was put ([last]), moved down by [index]
/// windows' bars when several are open; else beside the frame (right, then
/// left, then below), else in the middle of the screen.
ScreenFrame windowPlace(ScreenFrame frame, ScreenFrame screen, double scale, {ScreenFrame? last, int index = 0}) {
  final w = (last?.w ?? (TranslationWindowSizes.defaultWidth * scale).round()).clamp(
    (TranslationWindowSizes.minWidth * scale).round(),
    math.max<int>((TranslationWindowSizes.minWidth * scale).round(), screen.w),
  );
  final h = (last?.h ?? (TranslationWindowSizes.defaultHeight * scale).round()).clamp(
    (TranslationWindowSizes.minHeight * scale).round(),
    math.max<int>((TranslationWindowSizes.minHeight * scale).round(), screen.h),
  );
  final gap = (8 * scale).round();
  final shift = (index * (TranslationWindowSizes.bar + 6) * scale).round();
  int x, y;
  if (last != null) {
    x = last.x + shift;
    y = last.y + shift;
  } else if (frame.x + frame.w + gap + w <= screen.x + screen.w) {
    x = frame.x + frame.w + gap;
    y = frame.y + shift;
  } else if (frame.x - gap - w >= screen.x) {
    x = frame.x - gap - w;
    y = frame.y + shift;
  } else if (frame.y + frame.h + gap + h <= screen.y + screen.h) {
    x = frame.x;
    y = frame.y + frame.h + gap + shift;
  } else {
    x = screen.x + (screen.w - w) ~/ 2;
    y = screen.y + (screen.h - h) ~/ 2 + shift;
  }
  x = x.clamp(screen.x, math.max<int>(screen.x, screen.x + screen.w - w));
  y = y.clamp(screen.y, math.max<int>(screen.y, screen.y + screen.h - h));
  return ScreenFrame(x, y, w, h);
}

void _icon(Canvas canvas, IconData icon, Offset centre, double size, Color colour) {
  final tp = TextPainter(
    text: TextSpan(
      text: String.fromCharCode(icon.codePoint),
      style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: size, color: colour),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, centre - Offset(tp.width / 2, tp.height / 2));
}

ui.Paragraph _paragraph(String text, double size, Color colour, double width, {bool left = true, int? maxLines}) {
  final builder =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(
            textAlign: left ? TextAlign.left : TextAlign.center,
            fontSize: size,
            height: 1.2,
            maxLines: maxLines,
            ellipsis: maxLines == null ? null : '…',
          ),
        )
        ..pushStyle(ui.TextStyle(color: colour, fontSize: size, height: 1.2))
        ..addText(text);
  return builder.build()..layout(ui.ParagraphConstraints(width: math.max(1, width)));
}

/// Fits [text] and, when shown, [original] inside the available window.
double windowFontSize(String text, String original, double width, double height, PlateStyle style, double scale) {
  final preferred = style.fontSize > 0
      ? style.fontSize
      : math.max(style.minFont, TranslationWindowSizes.text * scale * style.fontScale);
  const ink = Color(0xFFFFFFFF);
  return fitScreenFontSize(preferred, (size) {
    final translationHeight = _paragraph(text, size, ink, width).height;
    final originalHeight = original.isEmpty ? 0 : _paragraph(original, size * 0.85, ink, width).height + size * 0.6;
    return originalHeight + translationHeight <= height;
  });
}

/// The window (premultiplied RGBA, [width] × [height] physical pixels) with
/// [translation] (and the [original] read, when given) as [style] says;
/// [hovered] lights its button.
Future<Uint8List> paintTranslationWindow(
  int width,
  int height,
  double scale, {
  required String translation,
  String original = '',
  required PlateStyle style,
  WindowPart? hovered,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  drawTranslationWindow(
    canvas,
    Size(width.toDouble(), height.toDouble()),
    scale,
    translation: translation,
    original: original,
    style: style,
    hovered: hovered,
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

/// Draws the window on [canvas] (the preview in the settings uses it too).
void drawTranslationWindow(
  Canvas canvas,
  Size size,
  double scale, {
  required String translation,
  String original = '',
  required PlateStyle style,
  WindowPart? hovered,
}) {
  final rect = Offset.zero & size;
  // "In place" has no place here: the plate's colours.
  final paper = style.paper.withValues(alpha: math.max(0.85, style.opacity));
  final ink = style.ink;
  final r = 10.0 * scale;
  canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)), Paint()..color = paper);
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(r)),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1, scale)
      ..color = ink.withValues(alpha: 0.25),
  );
  final bar = TranslationWindowSizes.bar * scale;
  canvas.save();
  canvas.clipRRect(RRect.fromRectAndRadius(rect, Radius.circular(r)));
  canvas.drawRect(Rect.fromLTWH(0, 0, size.width, bar), Paint()..color = ink.withValues(alpha: 0.10));
  canvas.restore();
  final iconSize = bar * 0.62;
  _icon(canvas, Icons.drag_indicator, Offset(bar / 2, bar / 2), iconSize, ink.withValues(alpha: 0.6));
  for (final (part, glyph, x) in [
    (WindowPart.copy, Icons.copy, size.width - 1.5 * bar),
    (WindowPart.close, Icons.close, size.width - 0.5 * bar),
  ]) {
    if (hovered == part) {
      canvas.drawCircle(Offset(x, bar / 2), bar * 0.42, Paint()..color = ink.withValues(alpha: 0.18));
    }
    _icon(canvas, glyph, Offset(x, bar / 2), iconSize, ink);
  }
  // The text.
  final pad = TranslationWindowSizes.pad * scale;
  final inner = Rect.fromLTRB(pad, bar + pad * 0.6, size.width - pad, size.height - pad);
  if (inner.width > 4 && inner.height > 4) {
    final fontSize = windowFontSize(translation, original, inner.width, inner.height, style, scale);
    ui.Paragraph paragraph(String text, double size, Color colour, double available, {required bool left}) {
      final full = _paragraph(text, size, colour, inner.width, left: left);
      if (full.height <= available) return full;
      final lineHeight = _paragraph('…', size, colour, inner.width).height;
      final lines = math.max(1, (available / lineHeight).floor());
      return _paragraph(text, size, colour, inner.width, left: left, maxLines: lines);
    }

    var y = inner.top;
    canvas.save();
    canvas.clipRect(inner);
    if (original.isNotEmpty) {
      final originalSize = fontSize * 0.85;
      final translationHeight = _paragraph(translation, fontSize, ink, inner.width).height;
      final fullOriginal = _paragraph(original, originalSize, ink, inner.width);
      final originalSpace = translationHeight + fullOriginal.height + fontSize * 0.6 <= inner.height
          ? inner.height
          : inner.height / 2;
      final o = paragraph(original, originalSize, ink.withValues(alpha: 0.65), originalSpace, left: true);
      canvas.drawParagraph(o, Offset(inner.left, y));
      y += o.height + fontSize * 0.25;
      canvas.drawRect(
        Rect.fromLTWH(inner.left, y, inner.width, math.max(1, scale)),
        Paint()..color = ink.withValues(alpha: 0.2),
      );
      y += fontSize * 0.35;
    }
    final t = paragraph(translation, fontSize, ink, inner.bottom - y, left: style.alignLeft || original.isNotEmpty);
    canvas.drawParagraph(t, Offset(inner.left, y));
    canvas.restore();
  }
  // The grip.
  final g = TranslationWindowSizes.grip * scale;
  final grip = Paint()
    ..color = ink.withValues(alpha: hovered == WindowPart.grip ? 0.9 : 0.45)
    ..strokeWidth = math.max(1, scale * 1.2);
  for (var k = 1; k <= 3; k++) {
    final d = g * k / 4;
    canvas.drawLine(
      Offset(size.width - d - 3 * scale, size.height - 3 * scale),
      Offset(size.width - 3 * scale, size.height - d - 3 * scale),
      grip,
    );
  }
}

/// The text of a window for [blocks]: their translations, one per line (in
/// the style's letter case), and what was read.
(String translation, String original) windowTexts(List<TextBlock> blocks, ScreenTextCase textCase) => (
  [
    for (final b in blocks)
      if (b.translation.trim().isNotEmpty) screenTextCase(b.translation.trim(), textCase, source: b.text),
  ].join('\n'),
  [
    for (final b in blocks)
      if (b.text.trim().isNotEmpty && b.text != onlyTranslationText) b.text.trim(),
  ].join('\n'),
);

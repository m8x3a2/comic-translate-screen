/// The picture shown over an area of the screen: for each block of text a
/// plate with its translation, sized to fit (the owner's idea of 2026-11-19:
/// a plate over the original, no cleaning, so it is quick; or a plate of the
/// background's colour, "in place"). Its colours, opacity, letter case and
/// text size come from the settings (2026-11-26); the same drawing serves
/// the preview in the settings, so what is seen there is what the screen
/// gets.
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

/// The whole screen's touches while a translation is shown
/// (`ScreenToolSettings.wholeScreenTouch`): below the ball, the menu and the
/// bar; never hidden while the screen is pictured (it is not seen).
const catcherOverlayId = 3000010;

/// Overlay ids of the outline of frame N while it is read, of its notice
/// ("no text found") and of its window of translations.
const readingOverlayBase = 4000000;
const noticeOverlayBase = 5000000;
const windowOverlayBase = 6000000;

/// Overlay ids of the outline of frame N whose translation is in a window.
const sourceOverlayBase = 7000000;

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

/// The cells of the buttons over a frame, left to right: move it, change it
/// (the chooser: moved, stretched by a corner), hide its translation, read
/// it again, remove it.
enum ChipCell { move, reshape, eye, again, close }

/// The cells of the buttons of a frame (all of them; one cell is [chipCellWidth]
/// logical pixels wide).
const chipCells = ChipCell.values;
const chipCellWidth = 26.0;

/// The cell under [x] (physical pixels from the left of the buttons).
ChipCell chipCellAt(double x, double scale) =>
    chipCells[(x / (chipCellWidth * scale)).floor().clamp(0, chipCells.length - 1)];

/// The buttons of a frame (premultiplied RGBA, [width] × [height]): move it,
/// hide or show its translation, read it again, and remove it.
Future<Uint8List> paintChip(int width, int height, {required bool hidden}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final rect = Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(height / 2)),
    Paint()..color = const Color(0xE0202020),
  );
  final cell = width / chipCells.length;
  for (var i = 1; i < chipCells.length; i++) {
    canvas.drawLine(
      Offset(cell * i, height * 0.2),
      Offset(cell * i, height * 0.8),
      Paint()
        ..color = const Color(0x66FFFFFF)
        ..strokeWidth = 1,
    );
  }
  final icon = height * 0.62;
  for (final (i, c) in chipCells.indexed) {
    final (IconData glyph, Color colour) = switch (c) {
      ChipCell.move => (Icons.open_with, const Color(0xFFFFFFFF)),
      ChipCell.reshape => (Icons.open_in_full, const Color(0xFFFFFFFF)),
      ChipCell.eye =>
        hidden
            ? (Icons.visibility_off_outlined, const Color(0xFFFFB74D))
            : (Icons.visibility_outlined, const Color(0xFFFFFFFF)),
      ChipCell.again => (Icons.refresh, const Color(0xFFFFFFFF)),
      ChipCell.close => (Icons.close, const Color(0xFFFFFFFF)),
    };
    _icon(canvas, glyph, Offset(cell * (i + 0.5), height / 2), icon, colour);
  }
  return _rgba(recorder.endRecording(), width, height);
}

/// Overlay ids of the outlines of a frame set (far from the frames' own).
const outlineOverlayBase = 1000000;

/// A frame of a remembered set shown as an outline with its [label], so the
/// user sees where the set will read (premultiplied RGBA, [width] × [height]).
/// [fill]: lightly tinted inside (not for a frame being read from: nothing
/// of ours inside what is pictured).
Future<Uint8List> paintOutline(int width, int height, String label, {bool watch = false, bool fill = true}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final colour = watch ? const Color(0xFF69F0AE) : const Color(0xFF4FC3F7);
  final rect = Rect.fromLTWH(1, 1, width - 2.0, height - 2.0);
  if (fill) canvas.drawRect(rect, Paint()..color = colour.withValues(alpha: 0.08));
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
  return _rgba(recorder.endRecording(), width, height);
}

/// Where the outline of a frame being read goes: just outside [frame] so
/// that it is never in the picture read, inside [screen] (the whole monitor:
/// along its edges). Returns the outline's rectangle and how far the frame
/// is inside it.
(int x, int y, int w, int h, int inset) readingOutlineRect(
  int x,
  int y,
  int w,
  int h, {
  required int screenX,
  required int screenY,
  required int screenW,
  required int screenH,
  required int border,
}) {
  final x1 = math.max(screenX, x - border), y1 = math.max(screenY, y - border);
  final x2 = math.min(screenX + screenW, x + w + border), y2 = math.min(screenY + screenH, y + h + border);
  return (x1, y1, x2 - x1, y2 - y1, math.min(x - x1, y - y1));
}

/// The outline of a frame while it is read (premultiplied RGBA, [width] ×
/// [height]): a band [border] wide at the edges, nothing inside, and a tag
/// with [label] in its corner.
Future<Uint8List> paintReadingOutline(int width, int height, String label, {required int border}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  const colour = Color(0xFFFFC107);
  final b = math.max(2, border).toDouble();
  canvas.drawRect(
    Rect.fromLTWH(b / 2, b / 2, width - b, height - b),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = b
      ..color = colour,
  );
  if (label.isNotEmpty && width > 60 && height > 30) {
    final size = math.max(11.0, b * 3.2);
    final tag =
        (ui.ParagraphBuilder(ui.ParagraphStyle(fontSize: size, maxLines: 1, ellipsis: '…'))
              ..pushStyle(ui.TextStyle(color: const Color(0xFF000000), fontSize: size, fontWeight: FontWeight.w600))
              ..addText(label))
            .build()
          ..layout(ui.ParagraphConstraints(width: math.max(20, width - 4 * b)));
    final rect = Rect.fromLTWH(b, b, math.min(tag.longestLine + 2 * b, width - 2 * b), tag.height + b);
    canvas.drawRect(rect, Paint()..color = colour);
    canvas.drawParagraph(tag, Offset(rect.left + b, rect.top + b / 2));
  }
  return _rgba(recorder.endRecording(), width, height);
}

/// A short notice over a frame ("no text found": why nothing is shown),
/// sized to its text: the picture and its size in physical pixels.
Future<(Uint8List, int, int)> paintNotice(String text, double scale, {bool error = false, int maxWidth = 0}) async {
  final size = 13.0 * scale, pad = 8.0 * scale, iconSize = 16.0 * scale;
  final limit = maxWidth > 0 ? maxWidth.toDouble() : 360 * scale;
  final para =
      (ui.ParagraphBuilder(ui.ParagraphStyle(fontSize: size, height: 1.2, maxLines: 4, ellipsis: '…'))
            ..pushStyle(ui.TextStyle(color: const Color(0xFFFFFFFF), fontSize: size, height: 1.2))
            ..addText(text))
          .build()
        ..layout(ui.ParagraphConstraints(width: math.max(40, limit - 3 * pad - iconSize)));
  final w = (para.longestLine + 3 * pad + iconSize).ceil();
  final h = (math.max(para.height, iconSize) + 2 * pad).ceil();
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final rect = Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble());
  canvas.drawRRect(
    RRect.fromRectAndRadius(rect, Radius.circular(8 * scale)),
    Paint()..color = error ? const Color(0xF0B3261E) : const Color(0xF0263238),
  );
  _icon(
    canvas,
    error ? Icons.error_outline : Icons.info_outline,
    Offset(pad + iconSize / 2, h / 2),
    iconSize,
    error ? const Color(0xFFFFFFFF) : const Color(0xFFFFD54F),
  );
  canvas.drawParagraph(para, Offset(2 * pad + iconSize, (h - para.height) / 2));
  return (await _rgba(recorder.endRecording(), w, h), w, h);
}

/// A translation laid out over the area: its plate and font size.
class ScreenPlate {
  const ScreenPlate(this.box, this.text, this.fontSize, {this.fits = true, this.family});

  /// The font family it is drawn with; null: the system's font.
  final String? family;

  final BBox box;
  final String text;
  final double fontSize;

  /// False when the text needs an ellipsis even at the smallest rendered size.
  final bool fits;
}

/// Height of [text] at [fontSize] wrapped to [maxWidth], in the font
/// [family] (null: the system's).
typedef MeasureText = double Function(String text, double fontSize, double maxWidth, {String? family});

/// The width of [text] on one line at [fontSize].
typedef MeasureWidth = double Function(String text, double fontSize, {String? family});

/// Padding inside a plate and around the block, px.
const plateInset = 3;
const minPlateFont = 10.0;
const maxPlateFont = 40.0;

/// Reduce the requested size until the measured text fits. One physical
/// pixel is the last resort for a very tight frame.
double fitScreenFontSize(double preferred, bool Function(double) fits) {
  var low = 1.0;
  var high = math.max(low, preferred);
  if (fits(high)) return high;
  for (var step = 0; step < 12 && high - low > 0.01; step++) {
    final mid = (low + high) / 2;
    if (fits(mid)) {
      low = mid;
    } else {
      high = mid;
    }
  }
  return low;
}

/// How the plates look and how big their text is, in the pixels of the
/// picture (physical ones: the settings' logical sizes times the monitor's
/// scale).
class PlateStyle {
  const PlateStyle({
    this.look = ScreenLook.plate,
    this.plate = const Color(ScreenToolSettings.darkPlate),
    this.ink = const Color(ScreenToolSettings.lightText),
    this.opacity = 0.9,
    this.textCase = ScreenTextCase.asIs,
    this.fontScale = 1,
    this.fontSize = 0,
    this.minFont = minPlateFont,
    this.alignLeft = false,
    this.sizeEach = false,
    this.fontFamily,
    this.familyOf,
    this.hyphenate = true,
    this.hyphenMark = '-',
  });

  /// The style of [s] on a monitor of [scale] (physical pixels per logical
  /// one).
  factory PlateStyle.of(ScreenToolSettings s, {double scale = 1}) => PlateStyle(
    look: s.look,
    plate: Color(s.plateColour),
    ink: Color(s.textColour),
    opacity: s.plateOpacity,
    textCase: s.textCase,
    fontScale: s.fontScale,
    fontSize: s.fontSize * scale,
    minFont: s.minFont * scale,
    alignLeft: s.alignLeft,
    sizeEach: s.sizeEach,
    hyphenate: s.hyphenate,
    hyphenMark: s.hyphenMark,
  );

  /// This style with the translations' font: [family] for all (null: the
  /// system's), or [of] a block's own (its original's lettering).
  PlateStyle withFont(String? family, {String? Function(TextBlock block)? of}) => PlateStyle(
    look: look,
    plate: plate,
    ink: ink,
    opacity: opacity,
    textCase: textCase,
    fontScale: fontScale,
    fontSize: fontSize,
    minFont: minFont,
    alignLeft: alignLeft,
    sizeEach: sizeEach,
    fontFamily: family,
    familyOf: of,
    hyphenate: hyphenate,
    hyphenMark: hyphenMark,
  );

  /// Russian words broken by syllables ([ScreenToolSettings.hyphenate]).
  final bool hyphenate;

  /// The sign of a broken word; empty: '-'.
  final String hyphenMark;

  /// The translations' font family (null: the system's).
  final String? fontFamily;

  /// A block's own font (the font most like its original); null for a
  /// block: [fontFamily].
  final String? Function(TextBlock block)? familyOf;

  final ScreenLook look;
  final Color plate;
  final Color ink;
  final double opacity;
  final ScreenTextCase textCase;

  /// The size found by itself times this.
  final double fontScale;

  /// A preferred size of its own; 0: found by itself.
  final double fontSize;

  /// The smallest preferred size in automatic mode, when it fits.
  final double minFont;
  final bool alignLeft;
  final bool sizeEach;

  /// The plate's colour as drawn ([opacity] applied).
  Color get paper => plate.withValues(alpha: opacity.clamp(0.0, 1.0));
}

/// [text] in the letter case [mode] asks for; [source] (what was read) for
/// [ScreenTextCase.source] — without it (only the translation came back) the
/// text stays as it is.
String screenTextCase(String text, ScreenTextCase mode, {String source = ''}) => switch (mode) {
  ScreenTextCase.asIs => text,
  ScreenTextCase.upper => pyUpper(text),
  ScreenTextCase.lower => pyLower(text),
  ScreenTextCase.normal => pyIsUpper(text) ? capsToSentences(text) : text,
  ScreenTextCase.source =>
    source.trim().isEmpty || source == onlyTranslationText
        ? text
        : isMostlyUpperCase(source)
        ? pyUpper(text)
        : (pyIsUpper(text) ? capsToSentences(text) : text),
};

final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);
final _englishI = RegExp(r"\bi\b(?=[\s,.!?'’]|$)");

/// [text] (in capitals) as ordinary sentences: lower case, each sentence
/// and line starting with a capital ("ГДЕ ТЫ? ЖДУ." → "Где ты? Жду.").
String capsToSentences(String text) {
  final out = StringBuffer();
  // The next letter starts a sentence; a sentence just ended (a space must
  // follow its mark: "т.е." stays one word).
  var capital = true, ended = false;
  for (final r in pyLower(text).runes) {
    final c = String.fromCharCode(r);
    if (_letterOrDigit.hasMatch(c)) {
      out.write(capital ? pyUpper(c) : c);
      capital = ended = false;
      continue;
    }
    if (c == '\n') {
      capital = true;
      ended = false;
    } else if ('.!?…'.contains(c)) {
      ended = true;
    } else if (c.trim().isEmpty && ended) {
      capital = true;
    }
    out.write(c);
  }
  // English: "I" stays a capital.
  return out.toString().replaceAll(_englishI, 'I');
}

/// Plates for the translated [blocks] of an area of [width] × [height]: over
/// each block with bounded padding. Wrap and reduce the font as needed to
/// keep all the lines inside that plate. Nearby blocks of one paragraph
/// may share a size.
List<ScreenPlate> layoutPlates(
  List<TextBlock> blocks,
  int width,
  int height,
  MeasureText measure, {
  bool sizeEach = false,
  PlateStyle style = const PlateStyle(),
  MeasureWidth? lineWidth,
}) {
  final each = sizeEach || style.sizeEach;
  final minFont = style.minFont;
  final found = <({BBox box, String text, double size, bool fits, double line, String? family})>[];
  for (final b in blocks) {
    final text = screenTextCase(b.translation.trim(), style.textCase, source: b.text);
    if (text.isEmpty) continue;
    var box = BBox(
      math.max(0, b.xyxy.x1 - plateInset),
      math.max(0, b.xyxy.y1 - plateInset),
      math.min(width, b.xyxy.x2 + plateInset),
      math.min(height, b.xyxy.y2 + plateInset),
    );
    if (box.width <= 2 * plateInset || box.height <= 2 * plateInset) continue;
    final lineHeight = b.xyxy.height / math.max(1, b.lines.length);
    var innerWidth = (box.width - 2 * plateInset).toDouble();
    var innerHeight = (box.height - 2 * plateInset).toDouble();
    final family = style.familyOf?.call(b) ?? style.fontFamily;
    // Lines made here (with [lineWidth]): words whole, or broken by syllables
    // with a sign — never cut anywhere by the drawing (2026-12-06).
    final sign = style.hyphenMark.isEmpty ? '-' : style.hyphenMark;
    String wrapped(double size) => lineWidth == null
        ? text
        : [
            for (final part in text.split('\n'))
              wrapTextGreedily(part, (t) => lineWidth(t, size, family: family), innerWidth, hyphenate: style.hyphenate, mark: sign),
          ].join('\n');
    bool fits(double size) {
      final t = wrapped(size);
      final measured = lineWidth;
      if (measured != null && t.split('\n').any((l) => measured(l, size, family: family) > innerWidth + 0.01)) {
        return false;
      }
      return measure(t, size, innerWidth, family: family) <= innerHeight;
    }
    var preferred = style.fontSize;
    if (preferred <= 0) {
      final top = (lineHeight * 0.85).clamp(minFont, math.max(minFont, maxPlateFont)).floorToDouble();
      final base = style.fontScale == 1 ? top : fitScreenFontSize(top, fits);
      preferred = math.max(minFont, (base * style.fontScale).floorToDouble());
    }
    var size = fitScreenFontSize(preferred, fits);
    // A+ past the frame (the owner's idea of 2026-12-06): text made larger
    // than its frame allows makes the plate larger — wider first (along the
    // line, up to the scale asked), then taller — about the same middle,
    // inside the area. A− back to the frame's size gives the frame back.
    if (style.fontScale > 1 && size < preferred && lineWidth != null) {
      void reshape(double w, double h) {
        final cx = (box.x1 + box.x2) / 2, cy = (box.y1 + box.y2) / 2;
        final x1 = (cx - w / 2).clamp(0.0, math.max(0.0, width - w)).round();
        final y1 = (cy - h / 2).clamp(0.0, math.max(0.0, height - h)).round();
        box = BBox(x1, y1, math.min(width, x1 + w.round()), math.min(height, y1 + h.round()));
        innerWidth = (box.width - 2 * plateInset).toDouble();
        innerHeight = (box.height - 2 * plateInset).toDouble();
      }

      reshape(math.min(width.toDouble(), box.width * style.fontScale), box.height.toDouble());
      if (!fits(preferred)) {
        final need = measure(wrapped(preferred), preferred, innerWidth, family: family);
        if (need.isFinite) reshape(box.width.toDouble(), math.min(height.toDouble(), need + 2 * plateInset));
      }
      size = fitScreenFontSize(preferred, fits);
    }
    found.add((box: box, text: wrapped(size), size: size, fits: size > 1 || fits(size), line: lineHeight, family: family));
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
      if (!each && similar && overlap >= narrower * 0.3 && gap <= line * 1.2) group[root(i)] = root(j);
    }
  }
  // A dense piece that needed smaller letters keeps its own size, so that
  // unrelated text in neighbouring pieces stays readable.
  bool shared(int i) => found[i].fits && found[i].size >= minFont;
  final smallest = <int, double>{};
  for (var i = 0; i < found.length; i++) {
    if (!shared(i)) continue;
    final r = root(i);
    smallest[r] = math.min(smallest[r] ?? double.infinity, found[i].size);
  }
  return [
    for (var i = 0; i < found.length; i++)
      ScreenPlate(
        found[i].box,
        found[i].text,
        shared(i) ? smallest[root(i)]! : found[i].size,
        fits: found[i].fits,
        family: found[i].family,
      ),
  ];
}

ui.Paragraph _paragraph(
  String text,
  double size,
  Color color,
  double width, {
  bool left = false,
  int? maxLines,
  String? family,
}) {
  final builder =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(
            textAlign: left ? TextAlign.left : TextAlign.center,
            fontFamily: family,
            fontSize: size,
            height: 1.15,
            maxLines: maxLines,
            ellipsis: maxLines == null ? null : '…',
          ),
        )
        ..pushStyle(ui.TextStyle(color: color, fontFamily: family, fontSize: size, height: 1.15))
        ..addText(text);
  return builder.build()..layout(ui.ParagraphConstraints(width: width));
}

/// [MeasureWidth] with the system font (or [family]), as the plates are drawn.
double widthWithSystemFont(String text, double fontSize, {String? family}) {
  final paragraph = _paragraph(text, fontSize, const Color(0xFFFFFFFF), double.infinity, family: family);
  return paragraph.maxIntrinsicWidth;
}

/// [MeasureText] with the system font, as the plates are drawn.
double measureWithSystemFont(String text, double fontSize, double maxWidth, {String? family}) {
  final paragraph = _paragraph(text, fontSize, const Color(0xFFFFFFFF), maxWidth, family: family);
  if (paragraph.longestLine > maxWidth + 0.01) return double.infinity;
  return paragraph.height;
}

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
  return (Color.fromARGB(255, r, g, b), inkOn(Color.fromARGB(255, r, g, b)));
}

/// A text colour that reads on [paper]: near-black on light, near-white on
/// dark.
Color inkOn(Color paper) {
  final r = (paper.r * 255).round(), g = (paper.g * 255).round(), b = (paper.b * 255).round();
  final light = (r * 299 + g * 587 + b * 114) / 1000 > 140;
  return light ? const Color(0xFF111111) : const Color(0xFFF5F5F5);
}

/// The paper and text colours of a plate at [box] ("in place": taken from
/// the screen under it).
typedef PaperAt = (Color, Color) Function(BBox box);

/// Draws [plates] on [canvas] as [style] says; [paperAt] gives the colours
/// "in place" (white paper without it).
void drawPlates(Canvas canvas, List<ScreenPlate> plates, PlateStyle style, {PaperAt? paperAt}) {
  for (final p in plates) {
    final rect = Rect.fromLTRB(p.box.x1.toDouble(), p.box.y1.toDouble(), p.box.x2.toDouble(), p.box.y2.toDouble());
    final (Color paper, Color ink) = switch (style.look) {
      ScreenLook.plate => (style.paper, style.ink),
      ScreenLook.inPlace => paperAt?.call(p.box) ?? (const Color(0xFFFFFFFF), const Color(0xFF000000)),
    };
    final radius = math.min(4.0, math.max(2.0, p.fontSize / 5));
    canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)), Paint()..color = paper);
    final inner = rect.deflate(plateInset.toDouble());
    final maxLines = p.fits
        ? null
        : math.max(1, (inner.height / _paragraph('…', p.fontSize, ink, inner.width, family: p.family).height).floor());
    final para = _paragraph(
      p.text,
      p.fontSize,
      ink,
      inner.width,
      left: style.alignLeft,
      maxLines: maxLines,
      family: p.family,
    );
    final dy = math.max(0.0, (inner.height - para.height) / 2);
    canvas.save();
    canvas.clipRect(rect);
    canvas.drawParagraph(para, Offset(inner.left, inner.top + dy));
    canvas.restore();
  }
}

/// The plates drawn on a transparent picture of [width] × [height], as
/// premultiplied RGBA (what the overlay window shows). [area] is the
/// screen under it, for the "in place" colours.
Future<Uint8List> paintPlates(
  List<ScreenPlate> plates,
  int width,
  int height,
  PlateStyle style, {
  RgbImage? area,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  drawPlates(canvas, plates, style, paperAt: area == null ? null : (box) => inPlaceColours(area, box));
  return _rgba(recorder.endRecording(), width, height);
}

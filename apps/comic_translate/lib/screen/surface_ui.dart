/// A small kit for the Screen Translator's own windows drawn as pictures
/// (the ball's menu, the bar of several frames): a panel is a list of items
/// laid out once; the same rectangles are painted and hit-tested, so what is
/// under the mouse is what is drawn there. Sizes are logical pixels; the
/// picture is made at the monitor's scale.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show IconData;
import 'package:flutter/painting.dart';

enum PanelKind {
  /// The panel's name (bold).
  title,

  /// A big square-ish button: an icon above its label.
  tile,

  /// A small rounded button with an optional icon (a switch when [PanelItem.selected]).
  chip,

  /// A flat button of the bottom row.
  button,

  /// A small button with an icon only.
  icon,

  /// Plain text (wrapped); [PanelItem.error] in red.
  text,

  /// A thin line.
  divider,
}

class PanelItem {
  PanelItem(
    this.rect,
    this.kind, {
    this.id,
    this.label = '',
    this.icon,
    this.help,
    this.enabled = true,
    this.selected = false,
    this.error = false,
    this.dim = false,
    this.colour,
  });

  final Rect rect;
  final PanelKind kind;

  /// What a click does (null: not a button).
  final String? id;
  final String label;
  final IconData? icon;

  /// Shown at the panel's bottom while the mouse is over it.
  final String? help;
  final bool enabled;
  final bool selected;
  final bool error;

  /// Text in a softer colour.
  final bool dim;

  /// A colour swatch instead of an icon.
  final Color? colour;

  bool get clickable => id != null && enabled && kind != PanelKind.text && kind != PanelKind.title;
}

class PanelLayout {
  const PanelLayout(this.size, this.items, {this.helpRect});

  final Size size;
  final List<PanelItem> items;

  /// Where the help of the item under the mouse goes (null: no help line).
  final Rect? helpRect;

  /// The button at [p] (logical pixels), if any.
  PanelItem? hit(Offset p) {
    for (final item in items.reversed) {
      if (item.clickable && item.rect.contains(p)) return item;
    }
    return null;
  }

  PanelItem? byId(String? id) => id == null ? null : items.where((i) => i.id == id).firstOrNull;
}

/// The colours of the panels (dark, like the ball).
abstract final class PanelColours {
  static const background = Color(0xF2232731);
  static const border = Color(0xFF3A4150);
  static const tile = Color(0xFF323846);
  static const hover = Color(0xFF414959);
  static const pressed = Color(0xFF4C5568);
  static const selected = Color(0xFF3949AB);
  static const text = Color(0xFFF2F4F8);
  static const soft = Color(0xFFAAB2C0);
  static const disabled = Color(0x55FFFFFF);
  static const error = Color(0xFFFF8A80);
  static const accent = Color(0xFF8C9EFF);
}

ui.Paragraph _paragraph(
  String text,
  double size,
  Color colour,
  double width, {
  FontWeight weight = FontWeight.normal,
  TextAlign align = TextAlign.left,
  int? maxLines,
}) {
  final builder =
      ui.ParagraphBuilder(
          ui.ParagraphStyle(textAlign: align, fontSize: size, height: 1.2, maxLines: maxLines, ellipsis: '…'),
        )
        ..pushStyle(ui.TextStyle(color: colour, fontSize: size, height: 1.2, fontWeight: weight))
        ..addText(text);
  return builder.build()..layout(ui.ParagraphConstraints(width: math.max(1, width)));
}

double _textWidth(String text, double size, {FontWeight weight = FontWeight.normal}) =>
    _paragraph(text, size, const Color(0xFFFFFFFF), double.infinity, weight: weight).maxIntrinsicWidth;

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

/// One of a row of equal buttons, or a chip in a wrapped row.
class PanelSpec {
  const PanelSpec(this.id, this.label, {this.icon, this.help, this.enabled = true, this.selected = false, this.colour});

  final String id;
  final String label;
  final IconData? icon;
  final String? help;
  final bool enabled;
  final bool selected;
  final Color? colour;
}

/// Lays a panel out from the top down.
class PanelBuilder {
  PanelBuilder(this.width, {this.pad = 10, this.gap = 6});

  final double width;
  final double pad;
  final double gap;
  final _items = <PanelItem>[];
  late double _y = pad;
  Rect? _help;

  double get _inner => width - 2 * pad;

  static const textSize = 13.0;
  static const smallSize = 12.0;

  /// The title with small icon buttons at the right ([buttons]: id, icon, help).
  void title(String text, {List<(String, IconData, String)> buttons = const []}) {
    const h = 26.0;
    var right = width - pad;
    for (final (id, icon, help) in buttons.reversed) {
      _items.add(PanelItem(Rect.fromLTWH(right - h, _y, h, h), PanelKind.icon, id: id, icon: icon, help: help));
      right -= h + 2;
    }
    _items.add(PanelItem(Rect.fromLTRB(pad, _y, right - 4, _y + h), PanelKind.title, label: text));
    _y += h + gap;
  }

  /// Wrapped text ([lines] at most).
  void text(String text, {bool error = false, bool dim = false, int lines = 3}) {
    final p = _paragraph(text, smallSize, PanelColours.text, _inner, maxLines: lines);
    _items.add(
      PanelItem(Rect.fromLTWH(pad, _y, _inner, p.height), PanelKind.text, label: text, error: error, dim: dim),
    );
    _y += p.height + gap;
  }

  /// Big buttons, [perRow] in a row.
  void tiles(List<PanelSpec> specs, {int perRow = 2, double height = 54}) {
    final w = (_inner - gap * (perRow - 1)) / perRow;
    for (var i = 0; i < specs.length; i++) {
      final col = i % perRow;
      if (i > 0 && col == 0) _y += height + gap;
      final s = specs[i];
      _items.add(
        PanelItem(
          Rect.fromLTWH(pad + col * (w + gap), _y, w, height),
          PanelKind.tile,
          id: s.id,
          label: s.label,
          icon: s.icon,
          help: s.help,
          enabled: s.enabled,
          selected: s.selected,
        ),
      );
    }
    if (specs.isNotEmpty) _y += height + gap;
  }

  /// Small icon buttons in the top right corner of tile [id] laid out
  /// before (its own icon is in the middle, its label at the bottom): a
  /// second action of the same thing that takes no room of its own.
  void cornerIcons(String id, List<PanelSpec> specs, {double size = 22}) {
    final tile = _items.where((i) => i.id == id && i.kind == PanelKind.tile).firstOrNull;
    if (tile == null) return;
    var right = tile.rect.right - 3;
    for (final s in specs) {
      _items.add(
        PanelItem(
          Rect.fromLTWH(right - size, tile.rect.top + 3, size, size),
          PanelKind.icon,
          id: s.id,
          icon: s.icon,
          help: s.help,
          enabled: s.enabled,
          selected: s.selected,
        ),
      );
      right -= size + 2;
    }
  }

  /// Small buttons, wrapped to the width.
  void chips(List<PanelSpec> specs, {double height = 28}) {
    var x = pad;
    var any = false;
    for (final s in specs) {
      final iconW = s.icon != null || s.colour != null ? 20.0 : 0.0;
      final w = math.min(_inner, _textWidth(s.label, smallSize) + iconW + 20);
      if (any && x + w > width - pad) {
        x = pad;
        _y += height + gap;
      }
      _items.add(
        PanelItem(
          Rect.fromLTWH(x, _y, w, height),
          PanelKind.chip,
          id: s.id,
          label: s.label,
          icon: s.icon,
          help: s.help,
          enabled: s.enabled,
          selected: s.selected,
          colour: s.colour,
        ),
      );
      x += w + gap;
      any = true;
    }
    if (any) _y += height + gap;
  }

  /// A line of text with small icon buttons at its right.
  void row(String text, List<PanelSpec> buttons, {double height = 28}) {
    var right = width - pad;
    for (final b in buttons.reversed) {
      _items.add(
        PanelItem(
          Rect.fromLTWH(right - height, _y, height, height),
          PanelKind.icon,
          id: b.id,
          icon: b.icon,
          help: b.help,
          enabled: b.enabled,
          selected: b.selected,
          colour: b.colour,
        ),
      );
      right -= height + 2;
    }
    final p = _paragraph(text, textSize, PanelColours.text, right - pad - 4, maxLines: 1);
    _items.add(
      PanelItem(
        Rect.fromLTWH(pad, _y + (height - p.height) / 2, right - pad - 4, p.height),
        PanelKind.text,
        label: text,
      ),
    );
    _y += height + 2;
  }

  /// A button as wide as the panel, of one line: [s]'s icon and label (cut
  /// with "…" when too long; its help tells all).
  void link(PanelSpec s, {double height = 28, bool error = false}) {
    _items.add(
      PanelItem(
        Rect.fromLTWH(pad, _y, _inner, height),
        PanelKind.chip,
        id: s.id,
        label: s.label,
        icon: s.icon,
        help: s.help,
        enabled: s.enabled,
        selected: s.selected,
        error: error,
      ),
    );
    _y += height + gap;
  }

  /// Equal flat buttons in one row; when a label would not fit, each in a
  /// row of its own (a longer translation of the program, a larger font).
  void buttons(List<PanelSpec> specs, {double height = 32}) {
    if (specs.isEmpty) return;
    final w = (_inner - gap * (specs.length - 1)) / specs.length;
    final fit = specs.every((s) => _labelWidth(s.label, s.icon != null) <= w);
    if (!fit && specs.length > 1) {
      for (final s in specs) {
        buttons([s], height: height);
      }
      return;
    }
    for (final (i, s) in specs.indexed) {
      _items.add(
        PanelItem(
          Rect.fromLTWH(pad + i * (w + gap), _y, w, height),
          PanelKind.button,
          id: s.id,
          label: s.label,
          icon: s.icon,
          help: s.help,
          enabled: s.enabled,
          selected: s.selected,
        ),
      );
    }
    _y += height + gap;
  }

  /// The width a chip or a button needs for [label] (with an icon: [icon]).
  static double _labelWidth(String label, bool icon) => _textWidth(label, smallSize) + (icon ? 20 : 0) + 16;

  void divider() {
    _items.add(PanelItem(Rect.fromLTWH(pad, _y + 2, _inner, 1), PanelKind.divider));
    _y += 5 + gap;
  }

  /// Room for the help of the item under the mouse ([lines] of small text).
  void help({int lines = 3}) {
    final h = _paragraph('A', smallSize, PanelColours.text, _inner).height * lines;
    _help = Rect.fromLTWH(pad, _y, _inner, h);
    _y += h + gap;
  }

  PanelLayout build() => PanelLayout(Size(width, (_y - gap + pad).ceilToDouble()), [..._items], helpRect: _help);
}

/// Whether the label of [item] is drawn whole (not cut with "…"), as
/// [paintPanel] draws it.
bool panelLabelFits(PanelItem item) {
  final r = item.rect;
  switch (item.kind) {
    case PanelKind.tile:
      return _textWidth(item.label, PanelBuilder.smallSize) <= r.width - 8;
    case PanelKind.chip || PanelKind.button:
      final lead = item.icon != null || item.colour != null ? 20.0 : 0.0;
      return _textWidth(item.label, PanelBuilder.smallSize) <= r.width - lead - 16;
    case PanelKind.title:
      return _textWidth(item.label, 14, weight: FontWeight.w600) <= r.width;
    case PanelKind.text || PanelKind.icon || PanelKind.divider:
      return true;
  }
}

/// The panel as premultiplied RGBA at [scale] (physical pixels per logical
/// one): its size is `(layout.size * scale).ceil()`. [hovered] and [pressed]
/// are item ids; [idleHelp] is shown when nothing with help is under the mouse.
Future<Uint8List> paintPanel(
  PanelLayout layout,
  double scale, {
  String? hovered,
  String? pressed,
  String? idleHelp,
}) async {
  final (w, h) = panelPixels(layout, scale);
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..scale(scale);
  final outer = RRect.fromRectAndRadius(Offset.zero & layout.size, const Radius.circular(14));
  canvas.drawRRect(outer, Paint()..color = PanelColours.background);
  canvas.drawRRect(
    outer.deflate(0.5),
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = PanelColours.border,
  );
  for (final item in layout.items) {
    _paintItem(
      canvas,
      item,
      hovered: item.id != null && item.id == hovered,
      pressed: item.id != null && item.id == pressed,
    );
  }
  final helpRect = layout.helpRect;
  if (helpRect != null) {
    final help = layout.byId(hovered)?.help ?? idleHelp;
    if (help != null && help.isNotEmpty) {
      final lines = math.max(1, (helpRect.height / (PanelBuilder.smallSize * 1.2)).floor());
      final p = _paragraph(help, PanelBuilder.smallSize, PanelColours.soft, helpRect.width, maxLines: lines);
      canvas.drawParagraph(p, helpRect.topLeft);
    }
  }
  final picture = recorder.endRecording();
  final image = await picture.toImage(w, h);
  final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  picture.dispose();
  return data!.buffer.asUint8List();
}

Color _inkOn(Color c) =>
    (c.r * 299 + c.g * 587 + c.b * 114) / 1000 > 0.55 ? const Color(0xFF111111) : const Color(0xFFFFFFFF);

/// The picture's size in physical pixels.
(int, int) panelPixels(PanelLayout layout, double scale) =>
    ((layout.size.width * scale).ceil(), (layout.size.height * scale).ceil());

void _paintItem(Canvas canvas, PanelItem item, {required bool hovered, required bool pressed}) {
  final r = item.rect;
  final ink = !item.enabled
      ? PanelColours.disabled
      : item.error
      ? PanelColours.error
      : item.dim
      ? PanelColours.soft
      : PanelColours.text;
  Color? fill;
  switch (item.kind) {
    case PanelKind.tile || PanelKind.chip || PanelKind.button:
      fill = item.selected
          ? PanelColours.selected
          : !item.enabled
          ? PanelColours.tile.withValues(alpha: 0.5)
          : pressed
          ? PanelColours.pressed
          : hovered
          ? PanelColours.hover
          : item.kind == PanelKind.button
          ? const Color(0x00000000)
          : PanelColours.tile;
    case PanelKind.icon:
      fill = item.selected
          ? PanelColours.selected
          : pressed
          ? PanelColours.pressed
          : hovered && item.enabled
          ? PanelColours.hover
          : null;
    case PanelKind.title || PanelKind.text || PanelKind.divider:
      fill = null;
  }
  final radius = switch (item.kind) {
    PanelKind.tile => 10.0,
    PanelKind.chip => r.height / 2,
    _ => 8.0,
  };
  if (fill != null && fill.a > 0) {
    canvas.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)), Paint()..color = fill);
  }
  if (item.kind == PanelKind.button && !item.selected) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(r.deflate(0.5), Radius.circular(radius)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = PanelColours.border,
    );
  }
  switch (item.kind) {
    case PanelKind.title:
      final p = _paragraph(item.label, 14, PanelColours.text, r.width, weight: FontWeight.w600, maxLines: 1);
      canvas.drawParagraph(p, Offset(r.left, r.center.dy - p.height / 2));
    case PanelKind.text:
      final lines = math.max(1, (r.height / (PanelBuilder.smallSize * 1.2)).round());
      final size = r.height > PanelBuilder.smallSize * 1.4 && lines == 1
          ? PanelBuilder.textSize
          : PanelBuilder.smallSize;
      final p = _paragraph(item.label, size, ink, r.width, maxLines: lines);
      canvas.drawParagraph(p, r.topLeft);
    case PanelKind.divider:
      canvas.drawRect(r, Paint()..color = PanelColours.border);
    case PanelKind.tile:
      if (item.icon != null) {
        _icon(canvas, item.icon!, Offset(r.center.dx, r.top + r.height * 0.36), math.min(22, r.height * 0.42), ink);
      }
      final p = _paragraph(item.label, PanelBuilder.smallSize, ink, r.width - 8, align: TextAlign.center, maxLines: 1);
      canvas.drawParagraph(p, Offset(r.left + 4, r.bottom - p.height - 6));
    case PanelKind.chip || PanelKind.button:
      final lead = item.icon != null || item.colour != null ? 20.0 : 0.0;
      final p = _paragraph(item.label, PanelBuilder.smallSize, ink, math.max(1, r.width - lead - 16), maxLines: 1);
      final contentW = lead + math.min(p.maxIntrinsicWidth, r.width - lead - 16);
      var x = item.kind == PanelKind.button ? r.center.dx - contentW / 2 : r.left + 10;
      if (item.colour != null) {
        final c = Offset(x + 8, r.center.dy);
        canvas.drawCircle(c, 7, Paint()..color = item.colour!);
        canvas.drawCircle(
          c,
          7,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = const Color(0x88FFFFFF),
        );
      } else if (item.icon != null) {
        _icon(canvas, item.icon!, Offset(x + 8, r.center.dy), 16, ink);
      }
      x += lead;
      canvas.drawParagraph(p, Offset(x, r.center.dy - p.height / 2));
    case PanelKind.icon:
      if (item.colour != null) {
        // A colour to choose: its swatch (with the icon over it, when given).
        canvas.drawCircle(r.center, 8, Paint()..color = item.colour!);
        canvas.drawCircle(
          r.center,
          8,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = const Color(0x99FFFFFF),
        );
        if (item.icon != null) _icon(canvas, item.icon!, r.center, 12, _inkOn(item.colour!));
      } else if (item.icon != null) {
        _icon(canvas, item.icon!, r.center, 18, ink);
      }
  }
}

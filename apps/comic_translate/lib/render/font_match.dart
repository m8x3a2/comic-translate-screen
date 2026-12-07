/// The fonts most like a bubble's lettering, by the letters' silhouettes
/// (2026-12-06; [silhouetteDistance]): the bubble's text drawn in each font
/// of the set the user picks from ([FontSet]) and laid over the original.
/// Used by "Suggest a font", "Auto look" and the Screen Translator's "Match
/// the original's font". Not in the original.
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:ct_core/ct_core.dart';

import 'text_renderer.dart';

/// A font and how unlike the lettering it is (lower: more alike).
class FontMatch {
  const FontMatch(this.setting, this.family, this.distance);

  /// The font setting (a family, '' the default font, or a font file).
  final String setting;

  /// The family it is drawn with.
  final String family;
  final double distance;
}

/// A block's lettering to match: its lines' ink and its text by lines.
class Lettering {
  const Lettering(this.lines, this.texts);

  final List<InkMask> lines;
  final List<String> texts;
}

/// The lettering of [crop] (the picture of a block, its text only) reading
/// [text]; null when there is nothing to compare (no ink, no text, a single
/// letter).
Lettering? letteringOf(RgbImage crop, String text) {
  if (text.trim().length < 2) return null;
  final lines = InkMask.of(crop).lines();
  if (lines.isEmpty) return null;
  final texts = splitTextLike(text, [for (final l in lines) l.width], wordWidth: _wordWidth);
  final keptLines = <InkMask>[], keptTexts = <String>[];
  for (var i = 0; i < lines.length && i < texts.length; i++) {
    if (texts[i].trim().isEmpty || lines[i].height < 4) continue;
    keptLines.add(lines[i]);
    keptTexts.add(texts[i]);
  }
  return keptLines.isEmpty ? null : Lettering(keptLines, keptTexts);
}

/// How wide [word] is in the default font (laid out, not drawn): its
/// proportions to the other words, to cut a bubble's text into its lines.
double _wordWidth(String word) {
  final paragraph =
      (ui.ParagraphBuilder(ui.ParagraphStyle(maxLines: 1))
            ..pushStyle(ui.TextStyle(fontFamily: defaultFontFamily, fontSize: 32))
            ..addText(word))
          .build()
        ..layout(const ui.ParagraphConstraints(width: double.infinity));
  final w = paragraph.maxIntrinsicWidth;
  paragraph.dispose();
  return w;
}

/// The picture of [block] on [image] (a little around it), or null for a
/// vertical block or one outside the picture.
RgbImage? blockPicture(RgbImage image, TextBlock block) {
  if (block.direction == TextDirection.vertical) return null;
  final box = block.xyxy.inflate(2, 2).clampTo(image.width, image.height);
  if (box.width < 4 || box.height < 4) return null;
  return image.crop(box);
}

/// Drawn lines, by family and text (the same bubbles and fonts come again).
final _drawn = <String, InkMask?>{};

Future<InkMask?> _drawnLine(String family, String text) async {
  final key = '$family\u0000$text';
  if (_drawn.containsKey(key)) return _drawn[key];
  if (_drawn.length > 2000) _drawn.clear();
  final image = await renderSample(text, family, size: 40);
  return _drawn[key] = image == null ? null : InkMask.of(image).trimmed();
}

/// [settings] (font settings), the most like [lettering] first; fonts that
/// cannot be drawn are left out.
Future<List<FontMatch>> matchFonts(Lettering lettering, List<String> settings) async {
  final out = <FontMatch>[];
  for (final setting in settings) {
    final String family;
    try {
      family = await resolveFontFamily(setting);
    } on Object {
      continue;
    }
    final drawn = <InkMask>[];
    for (final t in lettering.texts) {
      final m = await _drawnLine(family, t);
      if (m == null) break;
      drawn.add(m);
    }
    if (drawn.length != lettering.lines.length) continue;
    final d = silhouetteDistance(lettering.lines, drawn);
    if (d.isFinite) out.add(FontMatch(setting, family, d));
    // The screen stays responsive between fonts.
    await Future<void>.delayed(Duration.zero);
  }
  return out..sort((a, b) => a.distance.compareTo(b.distance));
}

/// The font of [settings] most like [block]'s lettering on [image]; null
/// when it cannot be measured.
Future<FontMatch?> closestFontOf(RgbImage image, TextBlock block, List<String> settings) async {
  final picture = blockPicture(image, block);
  final lettering = picture == null ? null : letteringOf(picture, block.text);
  if (lettering == null) return null;
  return (await matchFonts(lettering, settings)).firstOrNull;
}

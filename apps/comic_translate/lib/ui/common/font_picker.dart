/// Fonts seen as they look (the owner's wish of 2026-12-05): a font's name
/// drawn in the font itself, and a sample of the translation's text with
/// the text settings, its words the user's own.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../render/bundled_fonts.dart' show systemFontSetting;
import '../../render/text_renderer.dart' show defaultFontFamily;
import 'fonts.dart';
import 'labels.dart';

/// The words of the samples (empty: the program's own), for this run.
final fontSampleProvider = NotifierProvider<FontSample, String>(FontSample.new);

class FontSample extends Notifier<String> {
  @override
  String build() => '';

  void set(String text) => state = text;
}

/// The sample's words: the user's, else the program's.
String fontSampleText(WidgetRef ref, AppLocalizations l) {
  final own = ref.watch(fontSampleProvider);
  return own.trim().isEmpty ? l.fontSampleDefault : own;
}

/// [setting]'s name ([label] when given) in the font itself; in the
/// default style while a font file loads.
class FontName extends ConsumerWidget {
  const FontName(this.setting, {super.key, this.label, this.style, this.maxLines = 1, this.starred = false});

  /// A star before the name (a favourite font).
  final bool starred;

  /// A font setting: a family, a font file, or empty (the default font).
  final String setting;
  final String? label;
  final TextStyle? style;
  final int maxLines;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final family = ref.watch(fontFamilyOfProvider(setting == defaultFontFamily ? '' : setting)).value;
    final name = Text(
      label ?? (setting == systemFontSetting ? context.l10n.systemFont : fontLabel(setting)),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: (style ?? const TextStyle()).copyWith(fontFamily: family),
    );
    if (!starred) return name;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star, size: 14, color: Colors.amber.shade700),
        const SizedBox(width: 4),
        Flexible(child: name),
      ],
    );
  }
}

/// The sample drawn as the translation would be: [render]'s font, colour,
/// outline, case, alignment and faces; [font] instead of its font when
/// given.
class FontSampleView extends ConsumerWidget {
  const FontSampleView({super.key, required this.render, this.font, this.size = 26});

  final RenderSettings render;
  final String? font;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final r = render;
    final setting = font ?? (r.fontFamily == defaultFontFamily ? '' : r.fontFamily);
    final family = ref.watch(fontFamilyOfProvider(setting)).value;
    var text = fontSampleText(ref, l);
    if (r.textCase == TextCase.upper) text = text.toUpperCase();
    final color = Color(r.color);
    final style = TextStyle(
      fontFamily: family,
      fontSize: size,
      height: r.lineSpacing.clamp(0.8, 2.0),
      fontWeight: r.bold ? FontWeight.bold : FontWeight.normal,
      fontStyle: r.italic ? FontStyle.italic : FontStyle.normal,
      decoration: r.underline ? TextDecoration.underline : null,
      decorationColor: color,
    );
    final align = switch (r.alignment) {
      TextAlignment.left => TextAlign.left,
      TextAlignment.right => TextAlign.right,
      _ => TextAlign.center,
    };
    // Light text on a dark sheet, dark text on a light one.
    final dark = color.computeLuminance() > 0.6;
    return Container(
      key: const ValueKey('font/sample'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF303030) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Stack(
        children: [
          // The same width as the fill: aligned right or centred, the
          // outline stays on its letters (Codex's review of c85a87e).
          if (r.outline && r.outlineWidth > 0)
            SizedBox(
              width: double.infinity,
              child: Text(
                text,
                textAlign: align,
                style: style.copyWith(
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = r.outlineWidth * 2
                    ..strokeJoin = StrokeJoin.round
                    ..color = Color(r.outlineColor),
                ),
              ),
            ),
          SizedBox(
            width: double.infinity,
            child: Text(
              text,
              textAlign: align,
              style: style.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

/// A field for the sample's words (shared by every sample of this run).
class FontSampleField extends ConsumerStatefulWidget {
  const FontSampleField({super.key, this.dense = false});

  final bool dense;

  @override
  ConsumerState<FontSampleField> createState() => _FontSampleFieldState();
}

class _FontSampleFieldState extends ConsumerState<FontSampleField> {
  late final _text = TextEditingController(text: ref.read(fontSampleProvider));

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return TextField(
      key: const ValueKey('font/sample_text'),
      controller: _text,
      decoration: InputDecoration(
        isDense: widget.dense,
        labelText: l.fontSampleLabel,
        hintText: l.fontSampleDefault,
        prefixIcon: const Icon(Icons.edit_note),
      ),
      onChanged: (v) => ref.read(fontSampleProvider.notifier).set(v),
    );
  }
}

/// "Suggest a font": the fonts of the chosen set whose letters look most
/// like the source lettering of a bubble (its text drawn in each and laid
/// over it: [matchFonts]), to pick from. The font is never changed without
/// the user's choice. Not in the original.
library;

import 'dart:isolate';
import 'dart:typed_data';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../render/font_match.dart';
import '../../state/app_state.dart';
import '../../state/workspace.dart';
import '../common/font_sets.dart';
import '../common/fonts.dart';
import '../common/labels.dart';

/// How many fonts are suggested.
const _shown = 3;

/// The fonts the comics' set picks from ("Suggest a font", "Auto look").
List<String> comicsMatchFonts(WidgetRef ref) {
  final s = ref.read(settingsProvider);
  return fontsOfSet(s, s.fontMatchSet, ref.read(addedFontsProvider));
}

/// [box] of the page at [path] (a little around it), as PNG to show and as
/// pixels to compare, cut in another isolate. A function of its own: a
/// closure takes along every variable of the function it is made in, and a
/// widget ref cannot be sent to an isolate.
Future<(Uint8List, RgbImage)> _cut(String path, BBox box) => Isolate.run(() async {
  final image = await ImageCodec.readFile(path);
  final shown = image.crop(box.inflate(8, 8).clampTo(image.width, image.height));
  final compared = image.crop(box.inflate(2, 2).clampTo(image.width, image.height));
  return (ImageCodec.encodePng(shown), compared);
});

/// The page at [path], read in another isolate (to compare its bubbles).
Future<RgbImage> readPagePicture(String path) => Isolate.run(() => ImageCodec.readFile(path));

/// Opens the suggestions for the current page: for bubble [block], or the
/// one with the longest text; with [block], the choice can be for that
/// bubble only.
Future<void> showFontSuggestions(BuildContext context, WidgetRef ref, {int? block}) async {
  final l = context.l10n;
  final page = ref.read(workspaceProvider).currentPage;
  final read = [
    for (final b in page?.blocks ?? const <TextBlock>[])
      if (b.text.trim().length >= 2 && b.direction != TextDirection.vertical) b,
  ]..sort((a, b) => b.text.length.compareTo(a.text.length));
  if (page == null || read.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_noLetteringReason(l, page?.blocks))));
    return;
  }
  final chosen = block != null && block < page.blocks.length ? page.blocks[block] : null;
  final shown = chosen != null && read.contains(chosen) ? chosen : read.first;
  final cut = _cut(page.path, shown.xyxy);
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => _SuggestDialog(
      cut: cut,
      text: shown.text,
      // As drawn: capitals where the page has them.
      preview: shown.translation.trim().isEmpty
          ? shown.text
          : casedTranslation(shown, ref.read(settingsProvider).textCase, upperCase: shown.style?.upperCase),
      block: block,
    ),
  );
}

/// Why [blocks] give no lettering to compare fonts with.
String _noLetteringReason(AppLocalizations l, List<TextBlock>? blocks) {
  final read = [
    for (final b in blocks ?? const <TextBlock>[])
      if (b.text.trim().isNotEmpty) b,
  ];
  return read.isEmpty ? l.fontSuggestNoText : l.fontSuggestUnmeasured;
}

class _SuggestDialog extends ConsumerStatefulWidget {
  const _SuggestDialog({required this.cut, required this.text, required this.preview, this.block});

  final Future<(Uint8List, RgbImage)> cut;

  /// The bubble's text as read (drawn in each font to compare).
  final String text;
  final String preview;
  final int? block;

  @override
  ConsumerState<_SuggestDialog> createState() => _SuggestDialogState();
}

class _SuggestDialogState extends ConsumerState<_SuggestDialog> {
  late Future<List<FontMatch>> _ranked = _rank();

  Future<List<FontMatch>> _rank() async {
    final fonts = comicsMatchFonts(ref);
    final (_, picture) = await widget.cut;
    final lettering = letteringOf(picture, widget.text);
    if (lettering == null) return const [];
    return matchFonts(lettering, fonts);
  }

  void _choose(FontMatch c, {required bool all}) {
    if (all) {
      ref.read(settingsProvider.notifier).change((s) => s.render = s.render.copyWith(fontFamily: c.setting));
    } else {
      ref.read(workspaceProvider.notifier).styleBlock(widget.block!, (s) => s.copyWith(fontFamily: c.setting));
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final setId = ref.watch(settingsProvider.select((s) => s.fontMatchSet));
    return AlertDialog(
      title: Text(l.fontSuggestTitle),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.fontSuggestHint, style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              FontSetChoice(
                value: setId,
                onChanged: (v) async {
                  await ref.read(settingsProvider.notifier).change((s) => s.fontMatchSet = v);
                  if (mounted) setState(() => _ranked = _rank());
                },
              ),
              const SizedBox(height: 12),
              Text(l.fontSuggestOriginal, style: theme.textTheme.labelLarge),
              const SizedBox(height: 4),
              FutureBuilder(
                future: widget.cut,
                builder: (context, snap) => snap.hasData
                    ? ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 160),
                        child: Image.memory(snap.data!.$1, fit: BoxFit.contain, alignment: Alignment.centerLeft),
                      )
                    : const SizedBox(height: 60, child: Center(child: CircularProgressIndicator())),
              ),
              const SizedBox(height: 12),
              FutureBuilder(
                future: _ranked,
                builder: (context, snap) {
                  if (snap.connectionState != ConnectionState.done) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final ranked = snap.data ?? const <FontMatch>[];
                  if (ranked.isEmpty) return Text(l.fontSuggestUnmeasured);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final c in ranked.take(_shown))
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(fontLabel(c.setting), style: theme.textTheme.titleSmall),
                                const SizedBox(height: 4),
                                Text(widget.preview, style: TextStyle(fontFamily: c.family, fontSize: 22, height: 1.2)),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    FilledButton.tonal(
                                      onPressed: () => _choose(c, all: true),
                                      child: Text(l.fontSuggestForAll),
                                    ),
                                    if (widget.block != null)
                                      OutlinedButton(
                                        onPressed: () => _choose(c, all: false),
                                        child: Text(l.fontSuggestForBlock),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l.close))],
    );
  }
}

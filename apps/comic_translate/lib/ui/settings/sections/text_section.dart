/// Settings → Text.
library;

import 'package:ct_core/ct_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../render/text_renderer.dart' show defaultFontFamily;
import '../../../state/app_state.dart';
import '../../common/font_gallery.dart';
import '../../common/font_picker.dart';
import '../../common/font_sets.dart';
import '../../common/fonts.dart';
import '../../common/labels.dart';
import '../../shell_full/font_suggest.dart';
import '../settings_controls.dart';

class TextSection extends ConsumerWidget {
  const TextSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final r = ref.watch(settingsProvider.select((s) => s.render));
    void set(RenderSettings Function(RenderSettings r) f) => changeSettings(ref, (s) => s.render = f(s.render));
    final added = ref.watch(addedFontsProvider);
    final favorites = ref.watch(settingsProvider.select((s) => s.fontFavorites));
    final choices = favoritesFirst([...availableFonts().skip(1), ...added], favorites);
    final font = r.fontFamily == defaultFontFamily ? '' : r.fontFamily;
    // A family typed by hand in older versions stays in the list.
    if (font.isNotEmpty && !choices.contains(font)) choices.add(font);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          children: [
            // Each font's name in the font itself.
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: DropdownButtonFormField<String>(
                key: ValueKey('font/dropdown/$font'),
                initialValue: font,
                isExpanded: true,
                decoration: InputDecoration(labelText: l.font),
                items: [
                  DropdownMenuItem(
                    value: '',
                    child: FontName('', label: l.fontDefault),
                  ),
                  for (final f in choices)
                    DropdownMenuItem(
                      value: f,
                      child: FontName(f, starred: favorites.contains(f)),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) set((r) => r.copyWith(fontFamily: v));
                },
              ),
            ),
            const FontSampleField(dense: true),
            const SizedBox(height: 8),
            FontSampleView(render: r),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  FilledButton.tonalIcon(
                    key: const ValueKey('font/all'),
                    icon: const Icon(Icons.grid_view_outlined),
                    label: Text(l.fontAll),
                    onPressed: () async {
                      final chosen = await showFontGallery(context, selected: font);
                      if (chosen != null) set((r) => r.copyWith(fontFamily: chosen));
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.font_download_outlined),
                    label: Text(l.fontAdd),
                    onPressed: () async {
                      final files = await openFiles(
                        acceptedTypeGroups: [const XTypeGroup(label: 'Fonts', extensions: fontExtensions)],
                      );
                      if (files.isEmpty) return;
                      final fonts = await ref.read(addedFontsProvider.notifier).add([for (final f in files) f.path]);
                      if (context.mounted && fonts.isNotEmpty) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(l.fontsAdded('${fonts.length}'))));
                      }
                    },
                  ),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.auto_awesome_outlined),
                    label: Text(l.fontSuggest),
                    onPressed: () => showFontSuggestions(context, ref),
                  ),
                  for (final f in added)
                    InputChip(
                      label: Text(fontLabel(f)),
                      onDeleted: () {
                        if (ref.read(addedFontsProvider.notifier).remove(f)) return;
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(l.fontDeleteBusy(fontLabel(f)))));
                      },
                      deleteButtonTooltipMessage: l.fontRemove,
                    ),
                ],
              ),
            ),
            Text(l.fontAddHelp, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 12),
            // Which fonts "Suggest a font" and "Auto look" pick from.
            FontSetChoice(
              value: ref.watch(settingsProvider.select((s) => s.fontMatchSet)),
              onChanged: (v) => changeSettings(ref, (s) => s.fontMatchSet = v),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: settingsNumber(
                    'min_font',
                    l.minFontSize,
                    r.minFontSize,
                    (v) => set((r) => r.copyWith(minFontSize: v.toInt().clamp(4, r.maxFontSize))),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: settingsNumber(
                    'max_font',
                    l.maxFontSize,
                    r.maxFontSize,
                    (v) => set((r) => r.copyWith(maxFontSize: v.toInt().clamp(r.minFontSize, 200))),
                    info: l.fontSizeInfo,
                  ),
                ),
              ],
            ),
            settingsNumber(
              'line_spacing',
              l.lineSpacing,
              r.lineSpacing,
              (v) => set((r) => r.copyWith(lineSpacing: v.toDouble().clamp(0.5, 3.0))),
              info: l.lineSpacingInfo,
            ),
            _ColorRow(
              label: l.textColor,
              value: r.color,
              onChanged: (c) => set((r) => r.copyWith(color: c)),
            ),
            SettingsDropdown(
              label: l.alignment,
              value: r.alignment,
              options: {
                TextAlignment.left: l.alignLeft,
                TextAlignment.center: l.alignCenter,
                TextAlignment.right: l.alignRight,
              },
              onChanged: (v) => set((r) => r.copyWith(alignment: v)),
            ),
            settingsSwitch(l.placeInBlock, r.placeInBlock, (v) => set((r) => r.copyWith(placeInBlock: v))),
            SettingsDropdown(
              label: l.textCase,
              value: r.textCase,
              options: {
                TextCase.asIs: l.textCaseAsIs,
                TextCase.source: l.textCaseSource,
                TextCase.normal: l.textCaseNormal,
                TextCase.upper: l.textCaseUpper,
                TextCase.lower: l.textCaseLower,
              },
              onChanged: (v) => set((r) => r.copyWith(textCase: v)),
              info: l.textCaseInfo,
            ),
            settingsSwitch(
              l.matchSource,
              r.matchSource,
              (v) => set((r) => r.copyWith(matchSource: v)),
              info: l.matchSourceInfo,
            ),
            settingsSwitch(
              l.hyphenate,
              r.hyphenate,
              (v) => set((r) => r.copyWith(hyphenate: v)),
              info: l.hyphenateInfo,
            ),
            if (r.hyphenate)
              HyphenMarkField(
                label: l.hyphenMark,
                help: l.hyphenMarkHelp,
                value: r.hyphenMark,
                onChanged: (v) => set((r) => r.copyWith(hyphenMark: v)),
              ),
            settingsSwitch(l.shapeFit, r.shapeFit, (v) => set((r) => r.copyWith(shapeFit: v)), info: l.shapeFitInfo),
            settingsSwitch(l.bold, r.bold, (v) => set((r) => r.copyWith(bold: v))),
            settingsSwitch(l.italic, r.italic, (v) => set((r) => r.copyWith(italic: v))),
            settingsSwitch(l.underline, r.underline, (v) => set((r) => r.copyWith(underline: v))),
          ],
        ),
        SettingsGroup(
          title: l.outline,
          children: [
            settingsSwitch(l.outline, r.outline, (v) => set((r) => r.copyWith(outline: v))),
            if (r.outline) ...[
              _ColorRow(
                label: l.outlineColor,
                value: r.outlineColor,
                onChanged: (c) => set((r) => r.copyWith(outlineColor: c)),
              ),
              settingsNumber(
                'outline_width',
                l.outlineWidth,
                r.outlineWidth,
                (v) => set((r) => r.copyWith(outlineWidth: v.toDouble().clamp(0.0, 10.0))),
                info: l.outlineWidthInfo,
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Colour presets for text and outline.
class _ColorRow extends StatelessWidget {
  const _ColorRow({required this.label, required this.value, required this.onChanged});

  static const presets = [
    0xFF000000, 0xFFFFFFFF, 0xFF424242, 0xFF9E9E9E, 0xFFD32F2F, 0xFFF57C00, //
    0xFFFBC02D, 0xFF388E3C, 0xFF1976D2, 0xFF7B1FA2,
  ];

  final String label;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          SizedBox(width: 160, child: Text(label)),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in presets)
                  InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => onChanged(c),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Color(c),
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: c == value ? scheme.primary : scheme.outlineVariant,
                          width: c == value ? 3 : 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

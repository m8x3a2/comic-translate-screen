/// Sets of fonts (the owner's idea of 2026-12-06): which fonts "match the
/// original's font" picks from — a set chosen beside it ([FontSetChoice]),
/// the sets made and changed in [showFontSetsEditor]. Not in the original.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import 'font_picker.dart';
import 'fonts.dart';
import 'info_hint.dart';
import 'labels.dart';

/// The name of [set]: the user's, or a built-in set's own.
String fontSetName(AppLocalizations l, FontSet set) {
  if (set.name.isNotEmpty) return set.name;
  return switch (set.id) {
    'manga' => l.fontSetManga,
    'manhwa' => l.fontSetManhwa,
    'comics' => l.fontSetComics,
    'screen' => l.fontSetScreen,
    _ => set.id,
  };
}

/// "Pick from the set": "All fonts" or one of the sets, and a button to
/// change the sets.
class FontSetChoice extends ConsumerWidget {
  const FontSetChoice({super.key, required this.value, required this.onChanged, this.enabled = true});

  /// The chosen set's id ([allFontsSet]: all fonts).
  final String value;
  final ValueChanged<String> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final sets = ref.watch(settingsProvider.select((s) => s.fontSets));
    final known = value == allFontsSet || sets.any((s) => s.id == value);
    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            key: ValueKey('fontset/$value/${sets.length}'),
            initialValue: known ? value : allFontsSet,
            isExpanded: true,
            decoration: InputDecoration(labelText: l.fontSetMatchFrom),
            items: [
              DropdownMenuItem(value: allFontsSet, child: Text(l.fontSetAll)),
              for (final s in sets)
                DropdownMenuItem(
                  value: s.id,
                  child: Text('${fontSetName(l, s)} (${s.fonts.length})', overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: enabled
                ? (v) {
                    if (v != null) onChanged(v);
                  }
                : null,
          ),
        ),
        IconButton(
          tooltip: l.fontSets,
          icon: const Icon(Icons.library_books_outlined),
          onPressed: () => showFontSetsEditor(context),
        ),
        InfoHint(l.fontSetsHelp),
      ],
    );
  }
}

/// The sets of fonts: each opened to change its fonts and name, new ones,
/// deleted ones, the built-in ones back.
Future<void> showFontSetsEditor(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _SetsDialog());

class _SetsDialog extends ConsumerWidget {
  const _SetsDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final sets = ref.watch(settingsProvider.select((s) => s.fontSets));
    void save(List<FontSet> next) => ref.read(settingsProvider.notifier).change((s) => s.fontSets = next);
    return AlertDialog(
      title: Text(l.fontSets),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.fontSetsHelp, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final (i, set) in sets.indexed)
                    ListTile(
                      key: ValueKey('fontset/${set.id}'),
                      contentPadding: EdgeInsets.zero,
                      title: Text(fontSetName(l, set)),
                      subtitle: Text(
                        set.fonts.isEmpty
                            ? l.fontSetEmpty
                            : [for (final f in set.fonts.take(6)) fontLabel(f)].join(', ') +
                                  (set.fonts.length > 6 ? '…' : ''),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      onTap: () async {
                        final changed = await _editSet(context, set);
                        if (changed != null) save([...sets]..[i] = changed);
                      },
                      trailing: IconButton(
                        tooltip: l.fontSetDelete,
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => save([...sets]..removeAt(i)),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                content: Text(l.fontSetResetConfirm),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.fontSetReset)),
                ],
              ),
            );
            if (ok == true) save(defaultFontSets);
          },
          child: Text(l.fontSetReset),
        ),
        TextButton.icon(
          icon: const Icon(Icons.add),
          label: Text(l.fontSetNew),
          onPressed: () async {
            final made = await _editSet(
              context,
              FontSet(id: 'set${DateTime.now().millisecondsSinceEpoch}', name: l.fontSetNew),
            );
            if (made != null) save([...sets, made]);
          },
        ),
        FilledButton(onPressed: () => Navigator.pop(context), child: Text(l.close)),
      ],
    );
  }
}

/// [set] changed (its name and fonts), or null when not saved.
Future<FontSet?> _editSet(BuildContext context, FontSet set) =>
    showDialog<FontSet>(context: context, builder: (_) => _SetEditor(set));

class _SetEditor extends ConsumerStatefulWidget {
  const _SetEditor(this.set);

  final FontSet set;

  @override
  ConsumerState<_SetEditor> createState() => _SetEditorState();
}

class _SetEditorState extends ConsumerState<_SetEditor> {
  late final _name = TextEditingController(text: fontSetName(context.l10n, widget.set));
  late final _picked = {...widget.set.fonts};

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final all = matchableFonts(ref.watch(addedFontsProvider));
    // A font of the set no longer there (a removed file) stays listed.
    final fonts = [
      ...all,
      for (final f in widget.set.fonts)
        if (!all.contains(f)) f,
    ];
    return AlertDialog(
      title: TextField(
        controller: _name,
        decoration: InputDecoration(labelText: l.fontSetName),
      ),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l.fontSetCount('${_picked.length}')),
                TextButton(
                  onPressed: () => setState(() => _picked.addAll(all.where((f) => !effectFonts.contains(f)))),
                  child: Text(l.fontSetPickAll),
                ),
                TextButton(onPressed: () => setState(_picked.clear), child: Text(l.fontSetPickNone)),
              ],
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final f in fonts)
                    CheckboxListTile(
                      key: ValueKey('fontset/font/$f'),
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: _picked.contains(f),
                      title: FontName(f, label: f.isEmpty ? l.fontDefault : null),
                      onChanged: (v) => setState(() => v == true ? _picked.add(f) : _picked.remove(f)),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          onPressed: () {
            final typed = _name.text.trim();
            // A built-in set keeps its own name (in any language) until renamed.
            final name = typed == fontSetName(l, widget.set.copyWith(name: '')) ? '' : typed;
            Navigator.pop(
              context,
              widget.set.copyWith(
                name: name.isEmpty && !builtInFontSetIds.contains(widget.set.id) ? l.fontSetNew : name,
                // In the order of the list.
                fonts: [
                  for (final f in fonts)
                    if (_picked.contains(f)) f,
                ],
              ),
            );
          },
          child: Text(l.save),
        ),
      ],
    );
  }
}

/// Language menus: a language by its own name and, in a calmer colour, by its
/// English name — beside it where the menu is wide enough, under it where it
/// is not (a narrow menu, a large text scale). The closed field keeps the
/// short label, so the field and its panel do not grow.
///
/// A menu shows "Auto" first (sources), the languages chosen last, the
/// popular ones and "All languages…", a list with a search (by the native,
/// English or Russian name, or the code). A source language the chosen OCR
/// cannot read is marked "needs another OCR", with the program's OCRs that
/// read it (PaddleOCR reads Korean when manga-ocr is chosen).
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';

import 'labels.dart';
import 'plugin_strings.dart';

/// [Language.nativeLabel], then [Language.name] (the English name, which is
/// also the saved value) when the two differ: English is named once.
/// [note]: a word about the language here (the OCR cannot read it).
class LanguageMenuLabel extends StatelessWidget {
  const LanguageMenuLabel(this.language, {super.key, this.note});

  final Language language;
  final String? note;

  /// The room between the two names when they share a line.
  static const gap = 12.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final native = Text(language.nativeLabel);
    final mark = note == null
        ? null
        : Text(
            note!,
            style: TextStyle(color: theme.colorScheme.error, fontSize: theme.textTheme.bodySmall?.fontSize),
          );
    if (language.name == language.nativeLabel && mark == null) return native;
    // A Wrap puts the English name on the next line when the line is full;
    // each name wraps within the menu's width, so nothing is cut or overflows.
    return Wrap(
      spacing: gap,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        native,
        if (language.name != language.nativeLabel)
          Text(language.name, style: TextStyle(color: theme.colorScheme.onSurfaceVariant)),
        ?mark,
      ],
    );
  }
}

/// What a language menu shows for [value]: a language of [Languages] by both
/// its names; any other value (the "Auto" entry) by its own [label], as before.
Widget languageMenuEntry(String value, String label) {
  final language = Languages.byName(value);
  return language == null ? Text(label, overflow: TextOverflow.ellipsis) : LanguageMenuLabel(language);
}

/// What the closed field shows for [value] (a `selectedItemBuilder` entry):
/// the short [label] laid out as the menu item used to be, so the field
/// looks and measures as before.
Widget languageSelectedEntry<T>(T value, String label) => DropdownMenuItem<T>(
  value: value,
  child: Text(label, overflow: TextOverflow.ellipsis),
);

/// The value of the menu's "All languages…" (it opens the list with a search).
const languageMenuAll = '\u0000all';

/// Names in Russian, for the search (people type "немецкий", not "Deutsch").
const _russianNames = <String, String>{
  'en': 'английский',
  'ko': 'корейский',
  'ja': 'японский',
  'fr': 'французский',
  'zh': 'китайский',
  'zh-CN': 'китайский упрощённый',
  'zh-TW': 'китайский традиционный',
  'ru': 'русский',
  'de': 'немецкий',
  'nl': 'нидерландский голландский',
  'es': 'испанский',
  'it': 'итальянский',
  'tr': 'турецкий',
  'pl': 'польский',
  'pt': 'португальский',
  'pt-br': 'бразильский португальский',
  'th': 'тайский',
  'vi': 'вьетнамский',
  'hu': 'венгерский',
  'id': 'индонезийский',
  'fi': 'финский',
  'ar': 'арабский',
  'he': 'иврит',
  'cs': 'чешский',
  'hr': 'хорватский',
  'fa': 'персидский фарси',
  'ro': 'румынский',
  'mn': 'монгольский',
  'uk': 'украинский',
  'hi': 'хинди',
  'el': 'греческий',
  'sv': 'шведский',
  'da': 'датский',
  'no': 'норвежский',
  'bg': 'болгарский',
  'sr': 'сербский',
  'kk': 'казахский',
  'uz': 'узбекский',
  'ms': 'малайский',
  'fil': 'филиппинский тагальский',
};

/// Whether [language] fits what the user typed ([query], lower case).
bool languageMatches(Language language, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return [
    language.nativeLabel,
    language.name,
    _russianNames[language.code] ?? '',
    language.code,
  ].any((s) => s.toLowerCase().contains(q));
}

/// The entries of a language menu for [value] among [languages]: "Auto"
/// ([autoLabel], sources), the recent ones ([recent], [value] first), the
/// [popular] ones and "All languages…". [reads]: whether the chosen OCR
/// reads a language (sources; the others are marked). [readers]: the names
/// of the program's other OCRs that read it ([ocrReaders]).
class LanguageMenu {
  LanguageMenu({
    required this.value,
    required this.languages,
    required this.recent,
    required this.popular,
    this.autoLabel,
    this.reads,
    this.readers,
  });

  final String value;
  final List<Language> languages;
  final List<String> recent;
  final List<String> popular;
  final String? autoLabel;
  final bool Function(String language)? reads;
  final List<String> Function(String language)? readers;

  /// The recent languages shown: [value] and the ones chosen before it.
  List<Language> get shownRecent {
    final known = {for (final l in languages) l.name: l};
    return [
      for (final name in {if (value != Languages.auto) value, ...recent}) ?known[name],
    ].take(AppSettings.recentLanguages).toList();
  }

  List<Language> get shownPopular {
    final recentNames = {for (final l in shownRecent) l.name};
    final known = {for (final l in languages) l.name: l};
    return [
      for (final name in popular)
        if (!recentNames.contains(name) && known[name] != null) known[name]!,
    ];
  }

  bool marked(Language language) => reads != null && !reads!(language.name);

  String? noteFor(BuildContext context, Language language) =>
      marked(language) ? context.l10n.languageNeedsOtherOcr : null;

  /// "Read by: …" for a marked language another OCR of the program reads.
  String? readByFor(BuildContext context, Language language) {
    if (!marked(language)) return null;
    final names = readers?.call(language.name) ?? const [];
    return names.isEmpty ? null : context.l10n.languageReadBy(names.length, names.join(', '));
  }

  /// The menu's items (headers and "All languages…" cannot be chosen as a
  /// value; "All languages…" reports [languageMenuAll]).
  List<DropdownMenuItem<String>> items(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    DropdownMenuItem<String> header(String key, String text) => DropdownMenuItem(
      value: '\u0000$key',
      enabled: false,
      child: Text(text, style: theme.textTheme.labelMedium?.copyWith(color: theme.colorScheme.primary)),
    );
    DropdownMenuItem<String> entry(Language language) {
      final label = LanguageMenuLabel(language, note: noteFor(context, language));
      final readBy = readByFor(context, language);
      return DropdownMenuItem(
        value: language.name,
        child: readBy == null ? label : Tooltip(message: readBy, child: label),
      );
    }

    final recentShown = shownRecent;
    final popularShown = shownPopular;
    return [
      if (autoLabel != null)
        DropdownMenuItem(
          value: Languages.auto,
          child: Text(autoLabel!, overflow: TextOverflow.ellipsis),
        ),
      if (recentShown.isNotEmpty) header('recent', l.languageRecent),
      for (final language in recentShown) entry(language),
      if (popularShown.isNotEmpty) header('popular', l.languagePopular),
      for (final language in popularShown) entry(language),
      DropdownMenuItem(
        value: languageMenuAll,
        child: Row(
          children: [
            Icon(Icons.search, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 8),
            Flexible(child: Text(l.languageAll)),
          ],
        ),
      ),
    ];
  }

  /// The closed field's entries, one per item: the short label of a language
  /// (as before), nothing for the others.
  List<Widget> selectedItems(BuildContext context) => [
    for (final item in items(context))
      switch (item.value) {
        Languages.auto => languageSelectedEntry(Languages.auto, autoLabel ?? ''),
        final String v when !v.startsWith('\u0000') => languageSelectedEntry(v, Languages.byName(v)?.nativeLabel ?? v),
        _ => const SizedBox.shrink(),
      },
  ];

  /// "All languages…": the list with a search; the language chosen, or null.
  Future<String?> showAll(BuildContext context) => showDialog<String>(
    context: context,
    builder: (_) => _LanguageSearch(menu: this),
  );
}

/// The program's OCRs other than [chosen] (on this computer) that read a
/// language and say which they read: their names. A model that sees
/// pictures reads every language and is not named (the menu's help says
/// so).
List<String> Function(String language) ocrReaders(BuildContext context, PluginRegistry registry, String chosen) {
  final others = [
    for (final info in registry.available(
      PluginKind.ocr,
      platform: PlatformId.fromOperatingSystem(Platform.operatingSystem),
    ))
      if (info.id != chosen && info.readsLanguage != null) info,
  ];
  return (language) => [
    for (final info in others)
      if (info.reads(language)) pluginName(context, info),
  ];
}

class _LanguageSearch extends StatefulWidget {
  const _LanguageSearch({required this.menu});

  final LanguageMenu menu;

  @override
  State<_LanguageSearch> createState() => _LanguageSearchState();
}

class _LanguageSearchState extends State<_LanguageSearch> {
  var _query = '';

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final menu = widget.menu;
    // The popular ones first, then the rest by their English names.
    final order = {for (final (i, name) in menu.popular.indexed) name: i};
    final sorted = [...menu.languages]
      ..sort((a, b) {
        final pa = order[a.name], pb = order[b.name];
        if (pa != null || pb != null) return (pa ?? 1 << 20).compareTo(pb ?? 1 << 20);
        return a.name.compareTo(b.name);
      });
    final found = [
      for (final language in sorted)
        if (languageMatches(language, _query)) language,
    ];
    final autoFits =
        menu.autoLabel != null && (_query.isEmpty || menu.autoLabel!.toLowerCase().contains(_query.toLowerCase()));
    final marked = found.any(menu.marked);
    return AlertDialog(
      title: TextField(
        autofocus: true,
        decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: l.languageSearch),
        onChanged: (v) => setState(() => _query = v),
        onSubmitted: (_) {
          if (found.length == 1) Navigator.pop(context, found.single.name);
        },
      ),
      contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
      content: SizedBox(
        width: 440,
        height: 460,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: found.isEmpty && !autoFits
                  ? Center(child: Text(l.languageNoMatch))
                  : ListView(
                      children: [
                        if (autoFits)
                          ListTile(
                            dense: true,
                            selected: menu.value == Languages.auto,
                            title: Text(menu.autoLabel!),
                            onTap: () => Navigator.pop(context, Languages.auto),
                          ),
                        for (final language in found)
                          ListTile(
                            dense: true,
                            selected: menu.value == language.name,
                            title: LanguageMenuLabel(language, note: menu.noteFor(context, language)),
                            subtitle: switch (menu.readByFor(context, language)) {
                              final String readBy => Text(readBy),
                              null => null,
                            },
                            onTap: () => Navigator.pop(context, language.name),
                          ),
                      ],
                    ),
            ),
            if (marked)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                child: Text(l.languageNeedsOtherOcrHelp, style: Theme.of(context).textTheme.bodySmall),
              ),
          ],
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel))],
    );
  }
}

/// A language field of the settings (the screen's source language): the
/// menu of [LanguageMenu] in a form field with its [label] and [help].
class LanguageFormField extends StatefulWidget {
  const LanguageFormField({super.key, required this.menu, required this.label, this.help, required this.onChanged});

  final LanguageMenu menu;
  final String label;
  final String? help;
  final ValueChanged<String> onChanged;

  @override
  State<LanguageFormField> createState() => _LanguageFormFieldState();
}

class _LanguageFormFieldState extends State<LanguageFormField> {
  /// A new field after "All languages…" (the form field took its value).
  var _generation = 0;

  @override
  Widget build(BuildContext context) {
    final menu = widget.menu;
    final items = menu.items(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        key: ValueKey((menu.value, _generation)),
        initialValue: items.any((i) => i.value == menu.value) ? menu.value : null,
        isExpanded: true,
        decoration: InputDecoration(labelText: widget.label, helperText: widget.help, helperMaxLines: 3),
        items: items,
        selectedItemBuilder: menu.selectedItems,
        onChanged: (v) async {
          if (v == null) return;
          if (v == languageMenuAll) {
            final chosen = await menu.showAll(context);
            if (chosen != null) widget.onChanged(chosen);
            if (mounted) setState(() => _generation++);
            return;
          }
          widget.onChanged(v);
        },
      ),
    );
  }
}

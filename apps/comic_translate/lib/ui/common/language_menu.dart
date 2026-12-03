/// Language menus: a language by its own name and, in a calmer colour, by its
/// English name — beside it where the menu is wide enough, under it where it
/// is not (a narrow menu, a large text scale). The closed field keeps the
/// short label, so the field and its panel do not grow.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';

/// [Language.nativeLabel], then [Language.name] (the English name, which is
/// also the saved value) when the two differ: English is named once.
class LanguageMenuLabel extends StatelessWidget {
  const LanguageMenuLabel(this.language, {super.key});

  final Language language;

  /// The room between the two names when they share a line.
  static const gap = 12.0;

  @override
  Widget build(BuildContext context) {
    final native = Text(language.nativeLabel);
    if (language.name == language.nativeLabel) return native;
    // A Wrap puts the English name on the next line when the line is full;
    // each name wraps within the menu's width, so nothing is cut or overflows.
    return Wrap(
      spacing: gap,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        native,
        Text(language.name, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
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

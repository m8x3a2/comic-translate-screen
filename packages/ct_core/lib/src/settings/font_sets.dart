/// Sets of fonts (the owner's idea of 2026-12-06): the fonts "match the
/// original's font" picks from, as the user likes them — a set for manga,
/// one for manhwa, one for the Screen Translator… Each set is a name and a
/// list of font settings (a family, or a font file the user added). New in
/// this project.
library;

/// A set of fonts to pick the most similar one from.
class FontSet {
  const FontSet({required this.id, this.name = '', this.fonts = const []});

  /// Stays when the set is renamed. The built-in sets' ids are
  /// [builtInFontSetIds].
  final String id;

  /// The user's name for it; '' : a built-in set's own name (in the
  /// program's language).
  final String name;

  /// Font settings: families of the program, or files the user added.
  final List<String> fonts;

  FontSet copyWith({String? name, List<String>? fonts}) =>
      FontSet(id: id, name: name ?? this.name, fonts: fonts ?? this.fonts);

  Map<String, Object?> toJson() => {
    'id': id,
    if (name.isNotEmpty) 'name': name,
    'fonts': [...fonts],
  };

  /// Null when [json] is no set.
  static FontSet? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    if (id is! String || id.isEmpty) return null;
    return FontSet(
      id: id,
      name: json['name'] is String ? json['name'] as String : '',
      fonts: [...?(json['fonts'] as List?)?.whereType<String>()],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is FontSet && other.id == id && other.name == name && _same(other.fonts, fonts);

  @override
  int get hashCode => Object.hash(id, name, Object.hashAll(fonts));
}

bool _same(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// "All fonts" as the set to pick from: every font of the program and the
/// user's, but the effect fonts ([effectFonts]).
const allFontsSet = '';

/// The built-in sets, in their order.
const builtInFontSetIds = ['manga', 'manhwa', 'comics', 'screen'];

/// Fonts of effects (texture, cracks, drips, pixels): never picked from
/// "All fonts" (blurred, they look like any lettering); a set may still
/// have them when the user puts them in.
const effectFonts = {
  'Rubik Glitch',
  'Rubik Spray Paint',
  'Rubik Burned',
  'Rubik Dirt',
  'Rubik Puddles',
  'Rubik Wet Paint',
  'Rubik Bubbles',
  'Press Start 2P',
};

/// The sets a new install has (the user changes them as they like).
/// '' in a list is the program's default font (Pangolin).
const defaultFontSets = [
  FontSet(
    id: 'manga',
    fonts: [
      '',
      'Shantell Sans',
      'Balsamiq Sans',
      'Neucha',
      'Marmelad',
      'Comfortaa',
      'PT Sans Narrow',
      'Roboto Condensed',
      'Russo One',
      'Seymour One',
      'Caveat',
    ],
  ),
  FontSet(
    id: 'manhwa',
    fonts: [
      'Nunito',
      'Rubik',
      'Montserrat',
      'Open Sans',
      'Fira Sans',
      'PT Sans',
      'Comfortaa',
      'Roboto',
      'Balsamiq Sans',
      'Russo One',
    ],
  ),
  FontSet(
    id: 'comics',
    fonts: [
      '',
      'Shantell Sans',
      'Balsamiq Sans',
      'Underdog',
      'Neucha',
      'Marmelad',
      'Russo One',
      'Rubik Mono One',
      'Seymour One',
      'Caveat',
      'Amatic SC',
      'Oswald',
    ],
  ),
  FontSet(
    id: 'screen',
    fonts: [
      'Roboto',
      'Open Sans',
      'Fira Sans',
      'PT Sans',
      'Nunito',
      'Rubik',
      'Roboto Condensed',
      'Fira Sans Condensed',
      'PT Serif',
      '',
      'Balsamiq Sans',
    ],
  ),
];

/// The set [id] of [sets]; null for "All fonts" or a set no more there.
FontSet? fontSetById(List<FontSet> sets, String id) {
  if (id == allFontsSet) return null;
  for (final s in sets) {
    if (s.id == id) return s;
  }
  return null;
}

/// The fonts to pick from for the set [id]: its fonts that are among
/// [available] (in the set's order); for "All fonts", or a set gone or with
/// none of them left, [available] without the effect fonts.
List<String> fontsToMatch(List<FontSet> sets, String id, List<String> available) {
  final set = fontSetById(sets, id);
  if (set != null) {
    final have = available.toSet();
    final mine = [
      for (final f in set.fonts)
        if (have.contains(f)) f,
    ];
    if (mine.isNotEmpty) return mine;
  }
  return [
    for (final f in available)
      if (!effectFonts.contains(f)) f,
  ];
}

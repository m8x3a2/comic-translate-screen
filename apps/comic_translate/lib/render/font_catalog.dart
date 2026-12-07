/// Fonts to download by a button (the owner's wish of 2026-12-05: more
/// fonts, seen before they are chosen): free (SIL OFL 1.1), all with Latin
/// and Cyrillic letters, from the Google Fonts repository at one fixed
/// commit, each file checked by its size and sha256. Downloaded, a font is
/// a file of the program's `fonts` folder like a font the user added.
///
/// A picture of each (`assets/font_previews`, "Привет! Hello?") shows it
/// before it is downloaded.
library;

/// What a font suits best (the gallery's filters).
enum FontKind {
  /// Speech bubbles.
  speech,

  /// Captions and narration.
  captions,

  /// Handwriting.
  handwriting,

  /// Shouts and sound effects.
  shouts,

  /// Screens, robots, terminals.
  tech,

  /// Fonts the user added (unknown).
  own,
}

/// The commit of github.com/google/fonts the files are taken from.
const fontCatalogCommit = '4662aa00aa3cbe69de11428b65ead922c2ab9683';

class CatalogFont {
  const CatalogFont(this.family, this.kind, this.path, this.size, this.sha256);

  final String family;
  final FontKind kind;

  /// The file in the repository.
  final String path;
  final int size;
  final String sha256;

  /// Its name in the fonts folder (the font lists show the name).
  String get fileName => '$family.ttf';

  /// Where it is downloaded from.
  Uri get url => Uri.https('raw.githubusercontent.com', '/google/fonts/$fontCatalogCommit/$path');

  /// Its picture.
  String get preview => 'assets/font_previews/${family.toLowerCase().replaceAll(' ', '_')}.png';
}

/// The three large ones (8.5 MB); the rest come with the program
/// (`bundledFonts`, since 2026-12-05).
const fontCatalog = [
  CatalogFont(
    'Noto Sans',
    FontKind.speech,
    'ofl/notosans/NotoSans[wdth,wght].ttf',
    2049096,
    'bfb7bb691513f12e734dc346c03a03f784912432d7e3fa8e56efcf906fe86b3d',
  ),
  CatalogFont(
    'Noto Serif',
    FontKind.captions,
    'ofl/notoserif/NotoSerif[wdth,wght].ttf',
    1887192,
    '4d8e6761424656867019081a1a01336f3cb086982682698714054fc33f782713',
  ),
  CatalogFont(
    'Merriweather',
    FontKind.captions,
    'ofl/merriweather/Merriweather[opsz,wdth,wght].ttf',
    4628080,
    'd0ed0e359e396af7ad05e73dffd11a3a4c326ea0d0283c56bd9361cb2cc86a96',
  ),
];

/// The catalog font named [fileName] (a file of the fonts folder), if it is one.
CatalogFont? catalogFontOfFile(String fileName) {
  for (final f in fontCatalog) {
    if (f.fileName == fileName) return f;
  }
  return null;
}

/// What the program's own fonts and common Windows fonts suit.
const fontKinds = {
  'Comfortaa': FontKind.speech,
  'Nunito': FontKind.speech,
  'Rubik': FontKind.speech,
  'Montserrat': FontKind.speech,
  'Roboto': FontKind.speech,
  'Open Sans': FontKind.speech,
  'Fira Sans': FontKind.speech,
  'Arimo': FontKind.speech,
  'Didact Gothic': FontKind.speech,
  'Roboto Condensed': FontKind.captions,
  'Oswald': FontKind.captions,
  'Fira Sans Condensed': FontKind.captions,
  'Cuprum': FontKind.captions,
  'Sofia Sans Condensed': FontKind.captions,
  'PT Serif': FontKind.captions,
  'Lora': FontKind.captions,
  'Tinos': FontKind.captions,
  'Kurale': FontKind.captions,
  'Philosopher': FontKind.captions,
  'Marck Script': FontKind.handwriting,
  'Pacifico': FontKind.handwriting,
  'Lobster': FontKind.handwriting,
  'Gabriela': FontKind.handwriting,
  'Poiret One': FontKind.handwriting,
  'Seymour One': FontKind.shouts,
  'Yeseva One': FontKind.shouts,
  'Ruslan Display': FontKind.shouts,
  'Prosto One': FontKind.shouts,
  'Stalinist One': FontKind.shouts,
  'Rubik Glitch': FontKind.shouts,
  'Rubik Spray Paint': FontKind.shouts,
  'Rubik Burned': FontKind.shouts,
  'Rubik Dirt': FontKind.shouts,
  'Rubik Puddles': FontKind.shouts,
  'Play': FontKind.tech,
  'Jura': FontKind.tech,
  'PT Mono': FontKind.tech,
  'Pangolin': FontKind.speech,
  'Shantell Sans': FontKind.speech,
  'Balsamiq Sans': FontKind.speech,
  'Neucha': FontKind.handwriting,
  'Underdog': FontKind.handwriting,
  'Marmelad': FontKind.speech,
  'Russo One': FontKind.shouts,
  'Rubik Mono One': FontKind.shouts,
  'Rubik Wet Paint': FontKind.shouts,
  'Rubik Bubbles': FontKind.shouts,
  'Caveat': FontKind.handwriting,
  'Amatic SC': FontKind.handwriting,
  'Bad Script': FontKind.handwriting,
  'PT Sans': FontKind.captions,
  'PT Sans Narrow': FontKind.captions,
  'Press Start 2P': FontKind.tech,
  'Comic Sans MS': FontKind.speech,
  'Segoe Print': FontKind.handwriting,
  'Segoe UI': FontKind.captions,
  'Arial': FontKind.captions,
  'Arial Black': FontKind.shouts,
  'Calibri': FontKind.captions,
  'Candara': FontKind.captions,
  'Georgia': FontKind.captions,
  'Impact': FontKind.shouts,
  'Tahoma': FontKind.captions,
  'Times New Roman': FontKind.captions,
  'Trebuchet MS': FontKind.captions,
  'Verdana': FontKind.captions,
  'Courier New': FontKind.tech,
  'Yu Gothic': FontKind.captions,
  'Microsoft YaHei': FontKind.captions,
  'Malgun Gothic': FontKind.captions,
};

/// Lettering fonts that come with the program: free (SIL OFL 1.1), all
/// with Latin and Cyrillic letters. Declared in pubspec.yaml under the same
/// family names; files and licences are in `assets/fonts`.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:path/path.dart' as p;

class BundledFont {
  const BundledFont(
    this.family,
    this.regular, {
    required this.licence,
    this.bold,
    this.italic,
    this.boldItalic,
    this.variable = false,
  });

  final String family;

  /// File names in `assets/fonts`.
  final String regular;
  final String? bold;
  final String? italic;
  final String? boldItalic;
  final String licence;

  /// The weight is an axis of the font (bold is drawn by setting it).
  final bool variable;

  List<String> get files => [regular, ?bold, ?italic, ?boldItalic];

  /// The file of the face closest to [isBold] and [isItalic].
  String fileFor({required bool isBold, required bool isItalic}) =>
      (isBold && isItalic ? boldItalic : null) ?? (isBold ? bold : null) ?? (isItalic ? italic : null) ?? regular;
}

/// The default font first, then speech, shouts and sound effects,
/// handwriting, captions, pixel text.
const bundledFonts = [
  BundledFont('Pangolin', 'Pangolin-Regular.ttf', licence: 'Pangolin-OFL.txt'),
  BundledFont(
    'Shantell Sans',
    'ShantellSans-Regular.ttf',
    italic: 'ShantellSans-Italic.ttf',
    licence: 'ShantellSans-OFL.txt',
    variable: true,
  ),
  BundledFont(
    'Balsamiq Sans',
    'BalsamiqSans-Regular.ttf',
    bold: 'BalsamiqSans-Bold.ttf',
    italic: 'BalsamiqSans-Italic.ttf',
    boldItalic: 'BalsamiqSans-BoldItalic.ttf',
    licence: 'BalsamiqSans-OFL.txt',
  ),
  BundledFont('Neucha', 'Neucha-Regular.ttf', licence: 'Neucha-OFL.txt'),
  BundledFont('Underdog', 'Underdog-Regular.ttf', licence: 'Underdog-OFL.txt'),
  BundledFont('Marmelad', 'Marmelad-Regular.ttf', licence: 'Marmelad-OFL.txt'),
  BundledFont('Russo One', 'RussoOne-Regular.ttf', licence: 'RussoOne-OFL.txt'),
  BundledFont('Rubik Mono One', 'RubikMonoOne-Regular.ttf', licence: 'RubikMonoOne-OFL.txt'),
  BundledFont('Rubik Wet Paint', 'RubikWetPaint-Regular.ttf', licence: 'RubikWetPaint-OFL.txt'),
  BundledFont('Rubik Bubbles', 'RubikBubbles-Regular.ttf', licence: 'RubikBubbles-OFL.txt'),
  BundledFont('Caveat', 'Caveat-Regular.ttf', licence: 'Caveat-OFL.txt', variable: true),
  BundledFont('Amatic SC', 'AmaticSC-Regular.ttf', bold: 'AmaticSC-Bold.ttf', licence: 'AmaticSC-OFL.txt'),
  BundledFont('Bad Script', 'BadScript-Regular.ttf', licence: 'BadScript-OFL.txt'),
  BundledFont(
    'PT Sans',
    'PTSans-Regular.ttf',
    bold: 'PTSans-Bold.ttf',
    italic: 'PTSans-Italic.ttf',
    boldItalic: 'PTSans-BoldItalic.ttf',
    licence: 'PTSans-OFL.txt',
  ),
  BundledFont(
    'PT Sans Narrow',
    'PTSansNarrow-Regular.ttf',
    bold: 'PTSansNarrow-Bold.ttf',
    licence: 'PTSansNarrow-OFL.txt',
  ),
  BundledFont('Press Start 2P', 'PressStart2P-Regular.ttf', licence: 'PressStart2P-OFL.txt'),
  // The catalog's fonts that come with the program (the owner's choice of
  // 2026-12-05: 37 built in, the three large ones downloaded).
  BundledFont('Comfortaa', 'Comfortaa-Catalog.ttf', licence: 'Comfortaa-OFL.txt', variable: true),
  BundledFont('Nunito', 'Nunito-Catalog.ttf', licence: 'Nunito-OFL.txt', variable: true),
  BundledFont('Rubik', 'Rubik-Catalog.ttf', licence: 'Rubik-OFL.txt', variable: true),
  BundledFont('Montserrat', 'Montserrat-Catalog.ttf', licence: 'Montserrat-OFL.txt', variable: true),
  BundledFont('Roboto', 'Roboto-Catalog.ttf', licence: 'Roboto-OFL.txt', variable: true),
  BundledFont('Open Sans', 'OpenSans-Catalog.ttf', licence: 'OpenSans-OFL.txt', variable: true),
  BundledFont('Fira Sans', 'FiraSans-Catalog.ttf', licence: 'FiraSans-OFL.txt'),
  BundledFont('Arimo', 'Arimo-Catalog.ttf', licence: 'Arimo-OFL.txt', variable: true),
  BundledFont('Didact Gothic', 'DidactGothic-Catalog.ttf', licence: 'DidactGothic-OFL.txt'),
  BundledFont('Roboto Condensed', 'RobotoCondensed-Catalog.ttf', licence: 'RobotoCondensed-OFL.txt', variable: true),
  BundledFont('Oswald', 'Oswald-Catalog.ttf', licence: 'Oswald-OFL.txt', variable: true),
  BundledFont('Fira Sans Condensed', 'FiraSansCondensed-Catalog.ttf', licence: 'FiraSansCondensed-OFL.txt'),
  BundledFont('Cuprum', 'Cuprum-Catalog.ttf', licence: 'Cuprum-OFL.txt', variable: true),
  BundledFont('Sofia Sans Condensed', 'SofiaSansCondensed-Catalog.ttf', licence: 'SofiaSansCondensed-OFL.txt', variable: true),
  BundledFont('PT Serif', 'PTSerif-Catalog.ttf', licence: 'PTSerif-OFL.txt'),
  BundledFont('Lora', 'Lora-Catalog.ttf', licence: 'Lora-OFL.txt', variable: true),
  BundledFont('Tinos', 'Tinos-Catalog.ttf', licence: 'Tinos-OFL.txt'),
  BundledFont('Kurale', 'Kurale-Catalog.ttf', licence: 'Kurale-OFL.txt'),
  BundledFont('Philosopher', 'Philosopher-Catalog.ttf', licence: 'Philosopher-OFL.txt'),
  BundledFont('Marck Script', 'MarckScript-Catalog.ttf', licence: 'MarckScript-OFL.txt'),
  BundledFont('Pacifico', 'Pacifico-Catalog.ttf', licence: 'Pacifico-OFL.txt'),
  BundledFont('Lobster', 'Lobster-Catalog.ttf', licence: 'Lobster-OFL.txt'),
  BundledFont('Gabriela', 'Gabriela-Catalog.ttf', licence: 'Gabriela-OFL.txt'),
  BundledFont('Poiret One', 'PoiretOne-Catalog.ttf', licence: 'PoiretOne-OFL.txt'),
  BundledFont('Seymour One', 'SeymourOne-Catalog.ttf', licence: 'SeymourOne-OFL.txt'),
  BundledFont('Yeseva One', 'YesevaOne-Catalog.ttf', licence: 'YesevaOne-OFL.txt'),
  BundledFont('Ruslan Display', 'RuslanDisplay-Catalog.ttf', licence: 'RuslanDisplay-OFL.txt'),
  BundledFont('Prosto One', 'ProstoOne-Catalog.ttf', licence: 'ProstoOne-OFL.txt'),
  BundledFont('Stalinist One', 'StalinistOne-Catalog.ttf', licence: 'StalinistOne-OFL.txt'),
  BundledFont('Rubik Glitch', 'RubikGlitch-Catalog.ttf', licence: 'RubikGlitch-OFL.txt'),
  BundledFont('Rubik Spray Paint', 'RubikSprayPaint-Catalog.ttf', licence: 'RubikSprayPaint-OFL.txt'),
  BundledFont('Rubik Burned', 'RubikBurned-Catalog.ttf', licence: 'RubikBurned-OFL.txt'),
  BundledFont('Rubik Dirt', 'RubikDirt-Catalog.ttf', licence: 'RubikDirt-OFL.txt'),
  BundledFont('Rubik Puddles', 'RubikPuddles-Catalog.ttf', licence: 'RubikPuddles-OFL.txt'),
  BundledFont('Play', 'Play-Catalog.ttf', licence: 'Play-OFL.txt'),
  BundledFont('Jura', 'Jura-Catalog.ttf', licence: 'Jura-OFL.txt', variable: true),
  BundledFont('PT Mono', 'PTMono-Catalog.ttf', licence: 'PTMono-OFL.txt'),
];

/// The setting of the system's own font (Roboto or the phone maker's on
/// Android, Segoe UI on Windows): drawn by the system, by no family name.
const systemFontSetting = 'system';

/// A family no font has: the system's font draws it.
const systemFontFamily = '.cts-system';

/// Fonts of the catalog downloaded before they came with the program
/// (2026-12-05): the settings use the bundled one, the file goes (the
/// owner is short of room). Returns the settings' changes to make.
List<(String file, String family)> catalogCopiesOfBundled(Directory fonts) {
  if (!fonts.existsSync()) return const [];
  return [
    for (final f in fonts.listSync().whereType<File>())
      if (bundledFont(p.basenameWithoutExtension(f.path)) case final b?) (f.path, b.family),
  ];
}

/// The bundled font of [family], if it is one.
BundledFont? bundledFont(String family) {
  for (final f in bundledFonts) {
    if (f.family == family) return f;
  }
  return null;
}

/// Where the bundled font files are next to the program (in the project's
/// `assets/fonts` when run from it, as in tests).
String bundledFontDir() {
  final installed = p.join(p.dirname(Platform.resolvedExecutable), 'data', 'flutter_assets', 'assets', 'fonts');
  if (Directory(installed).existsSync()) return installed;
  final project = p.join(Directory.current.path, 'assets', 'fonts');
  return Directory(project).existsSync() ? project : installed;
}

Map<String, (String file, String licence)>? _byPostScript;

/// PostScript name → file and licence of every bundled face (read once from
/// the files; empty when they are not found).
Map<String, (String file, String licence)> bundledFacesByPostScript() => _byPostScript ??= {
  for (final f in bundledFonts)
    for (final file in f.files)
      for (final face in readFontFaces(p.join(bundledFontDir(), file))) face.postScript: (file, f.licence),
};

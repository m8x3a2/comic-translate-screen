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

/// About 21 MB in all; one font 50 KB to 4.6 MB (Merriweather).
const fontCatalog = [
  CatalogFont(
    'Comfortaa',
    FontKind.speech,
    'ofl/comfortaa/Comfortaa[wght].ttf',
    201756,
    '0fc3f45dc48b614db9c39181502544b37217ecbf8bee2fb35886992bc96c5bd3',
  ),
  CatalogFont(
    'Nunito',
    FontKind.speech,
    'ofl/nunito/Nunito[wght].ttf',
    276932,
    'bb55a5ca5c2042335b3991af27c4d0705d0ef41cac6164ac737fd8f2a1e85207',
  ),
  CatalogFont(
    'Rubik',
    FontKind.speech,
    'ofl/rubik/Rubik[wght].ttf',
    359804,
    '1b3a7437ba2af80e465e773ed60c5036d1ba6ace492d89046dbcf18fb31e4e88',
  ),
  CatalogFont(
    'Montserrat',
    FontKind.speech,
    'ofl/montserrat/Montserrat[wght].ttf',
    744936,
    '0f7b311b2f3279e4eef9b2f968bcdbab6e28f4daeb1f049f4f278a902bcd82f7',
  ),
  CatalogFont(
    'Roboto',
    FontKind.speech,
    'ofl/roboto/Roboto[wdth,wght].ttf',
    488584,
    'd7598e12c5dbef095ff8272cfc55da0250bd07fbdecbac8a530b9b277872a134',
  ),
  CatalogFont(
    'Open Sans',
    FontKind.speech,
    'ofl/opensans/OpenSans[wdth,wght].ttf',
    532636,
    '36643644f318a812aab2d2ed3bb98f8cf0872527f835fe9398d95fe6b9adb878',
  ),
  CatalogFont(
    'Noto Sans',
    FontKind.speech,
    'ofl/notosans/NotoSans[wdth,wght].ttf',
    2049096,
    'bfb7bb691513f12e734dc346c03a03f784912432d7e3fa8e56efcf906fe86b3d',
  ),
  CatalogFont(
    'Fira Sans',
    FontKind.speech,
    'ofl/firasans/FiraSans-Regular.ttf',
    456996,
    'c29556a2719bf613ef3d5e070e40d903a8965d9c081beca1375dc1e6e0f93c23',
  ),
  CatalogFont(
    'Arimo',
    FontKind.speech,
    'ofl/arimo/Arimo[wght].ttf',
    496268,
    'e43898b143ec826ac8cb4034816458a7047fbe0836558de2a1f8c6223ae3e0ca',
  ),
  CatalogFont(
    'Didact Gothic',
    FontKind.speech,
    'ofl/didactgothic/DidactGothic-Regular.ttf',
    194200,
    'b98f9e091b6337a86f4e0f69c94c31905e1e287782853f472e176b4e28d3f81f',
  ),
  CatalogFont(
    'Roboto Condensed',
    FontKind.captions,
    'ofl/robotocondensed/RobotoCondensed[wght].ttf',
    371616,
    'dace262afcee68a5276f200d8026c57221735c0118ab5fda8c2c0d3dc409a8d0',
  ),
  CatalogFont(
    'Oswald',
    FontKind.captions,
    'ofl/oswald/Oswald[wght].ttf',
    172088,
    '5b38c246e255a12f5712d640d56bcced0472466fc68983d2d0410ec0457c2817',
  ),
  CatalogFont(
    'Fira Sans Condensed',
    FontKind.captions,
    'ofl/firasanscondensed/FiraSansCondensed-Regular.ttf',
    459804,
    'c67609f14fc9d328442bfffcc31988b0f76e5575cf460fcc1f3dd8e4912fe257',
  ),
  CatalogFont(
    'Cuprum',
    FontKind.captions,
    'ofl/cuprum/Cuprum[wght].ttf',
    84324,
    'be75585aa57a5f1c1d10de61305bb4266effa1b9083722d20c26adf97e911534',
  ),
  CatalogFont(
    'Sofia Sans Condensed',
    FontKind.captions,
    'ofl/sofiasanscondensed/SofiaSansCondensed[wght].ttf',
    346828,
    '3282c4e1a09d14e91c5fdb10aadee93048d017fa00f857f43fdcc29c989221fd',
  ),
  CatalogFont(
    'PT Serif',
    FontKind.captions,
    'ofl/ptserif/PT_Serif-Web-Regular.ttf',
    359048,
    'a4951fade06ff8f09b7673aa81ffb65a8cd409e24d3289a6dc670bc4dda2557a',
  ),
  CatalogFont(
    'Noto Serif',
    FontKind.captions,
    'ofl/notoserif/NotoSerif[wdth,wght].ttf',
    1887192,
    '4d8e6761424656867019081a1a01336f3cb086982682698714054fc33f782713',
  ),
  CatalogFont(
    'Lora',
    FontKind.captions,
    'ofl/lora/Lora[wght].ttf',
    212196,
    '822a6621ccbe8d97d20ac88c1c41f5615c9c2c202eaa75f272cd452aac6475a7',
  ),
  CatalogFont(
    'Merriweather',
    FontKind.captions,
    'ofl/merriweather/Merriweather[opsz,wdth,wght].ttf',
    4628080,
    'd0ed0e359e396af7ad05e73dffd11a3a4c326ea0d0283c56bd9361cb2cc86a96',
  ),
  CatalogFont(
    'Tinos',
    FontKind.captions,
    'ofl/tinos/Tinos-Regular.ttf',
    521588,
    '60a0e8ef0c04dd5dd69ffe91025fa2ae5836cbd35600a82ba031977557e2cb61',
  ),
  CatalogFont(
    'Kurale',
    FontKind.captions,
    'ofl/kurale/Kurale-Regular.ttf',
    265304,
    '6055aaca6870ca64210dd81fa47f8bb71595a9c8fbe570351ed45a15f1a0820d',
  ),
  CatalogFont(
    'Philosopher',
    FontKind.captions,
    'ofl/philosopher/Philosopher-Regular.ttf',
    111676,
    'e1cba0b5003b5694f1d6cc0fbe629f78362ad38a9ffd4d0cb7abfd9698a575ed',
  ),
  CatalogFont(
    'Marck Script',
    FontKind.handwriting,
    'ofl/marckscript/MarckScript-Regular.ttf',
    83664,
    '504de8cc6f919163bc9afb67b9bc208d258230c5e8d00cb82ec52474f9fafc3b',
  ),
  CatalogFont(
    'Pacifico',
    FontKind.handwriting,
    'ofl/pacifico/Pacifico-Regular.ttf',
    329380,
    '5b6c0d5334a7bf77dea52b975c5a0c408878c0f7115ed5b6fb151f634b7bf701',
  ),
  CatalogFont(
    'Lobster',
    FontKind.handwriting,
    'ofl/lobster/Lobster-Regular.ttf',
    406076,
    'd6568e697fd50cedc0be04d8aae4127fe95add607e7bff954ca88604be80c205',
  ),
  CatalogFont(
    'Gabriela',
    FontKind.handwriting,
    'ofl/gabriela/Gabriela-Regular.ttf',
    70984,
    'c38334bfff10cc97fa6e5c5ddf1f12dd54428bb218d7a423fb3c07bf8180bfd8',
  ),
  CatalogFont(
    'Poiret One',
    FontKind.handwriting,
    'ofl/poiretone/PoiretOne-Regular.ttf',
    130176,
    '457f2d03263f58e5a6dbcc1b607b10dff6581e7cf9c4ebdf330ec3e6772a3558',
  ),
  CatalogFont(
    'Seymour One',
    FontKind.shouts,
    'ofl/seymourone/SeymourOne-Regular.ttf',
    93576,
    '8699709245074a91a64b43495bf864f6df6d43648d7e9d0d09144ca74433c3d4',
  ),
  CatalogFont(
    'Yeseva One',
    FontKind.shouts,
    'ofl/yesevaone/YesevaOne-Regular.ttf',
    108016,
    '88362b33820f0011e163e67b1d570fecd442aa8c05eaac89d5162f9c40d9dac3',
  ),
  CatalogFont(
    'Ruslan Display',
    FontKind.shouts,
    'ofl/ruslandisplay/RuslanDisplay-Regular.ttf',
    55048,
    '6fb5f4db06869e886ca5da3760c547c6d3ebec82aebd3678f314e99ae3347b09',
  ),
  CatalogFont(
    'Prosto One',
    FontKind.shouts,
    'ofl/prostoone/ProstoOne-Regular.ttf',
    96868,
    '745974a4c404cc1fd646d4134940ed359657d6c28634b544f9cbc0f830791ea6',
  ),
  CatalogFont(
    'Stalinist One',
    FontKind.shouts,
    'ofl/stalinistone/StalinistOne-Regular.ttf',
    48808,
    '73cc48eefa01543b09fd3df9bab6af2a302e52e292b8625f4b62c868bc152eeb',
  ),
  CatalogFont(
    'Rubik Glitch',
    FontKind.shouts,
    'ofl/rubikglitch/RubikGlitch-Regular.ttf',
    407304,
    '260245012483d56956269100ebece747aa95b4b67e5a9411a81a36e91f55e653',
  ),
  CatalogFont(
    'Rubik Spray Paint',
    FontKind.shouts,
    'ofl/rubikspraypaint/RubikSprayPaint-Regular.ttf',
    941576,
    'e608af93c514f2ba78c9ecfb08e90a206a6f5fd4fc3afbd2db1e65bc65129ca1',
  ),
  CatalogFont(
    'Rubik Burned',
    FontKind.shouts,
    'ofl/rubikburned/RubikBurned-Regular.ttf',
    605348,
    '149705177b7fe352b54227b05121c030520a55e1cc8a4cdd7f8d0af324e6f00d',
  ),
  CatalogFont(
    'Rubik Dirt',
    FontKind.shouts,
    'ofl/rubikdirt/RubikDirt-Regular.ttf',
    1492292,
    '9de3d928e434a47ec85d759012c8a0ebfeab0860076eea4e3989a47c5e213123',
  ),
  CatalogFont(
    'Rubik Puddles',
    FontKind.shouts,
    'ofl/rubikpuddles/RubikPuddles-Regular.ttf',
    404956,
    'ac690b0790b890a24c54997cfc66bde14d4648cb1a914e9b8754e9023bb0d342',
  ),
  CatalogFont(
    'Play',
    FontKind.tech,
    'ofl/play/Play-Regular.ttf',
    199020,
    'eed0da79005cab35d6ed0eacab594ed67cc643be0b2632fa9e440b3bc5078dc4',
  ),
  CatalogFont(
    'Jura',
    FontKind.tech,
    'ofl/jura/Jura[wght].ttf',
    258404,
    '188b415d44810d68b4d6b4a8c281f864184c2b8edc5e88e6357c89f7b44075bf',
  ),
  CatalogFont(
    'PT Mono',
    FontKind.tech,
    'ofl/ptmono/PTM55FT.ttf',
    185912,
    'cbe732b3b8fd211fd986ebdfc9b870ddeca4faab0bb5425fc509b37f9b4ac804',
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

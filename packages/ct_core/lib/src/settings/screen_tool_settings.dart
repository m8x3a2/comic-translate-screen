/// Settings of the Screen Translator (step 12, 2026-11-20): how translations
/// are shown over other programs, which translator it uses, how often a
/// watched area is looked at, and where the ball sits. The look of the
/// plates, the size and case of their text, the window of translations,
/// the keys and the simple / full view of the settings came on 2026-11-26;
/// its own recognition ([ScreenOcrSettings]) on 2026-11-27; the profile
/// "as in the editor" ([ScreenProfile]) on 2026-11-28.
library;

import 'font_sets.dart';

/// Where the Screen Translator's reading settings come from (2026-11-28: the
/// owner's screen read a Japanese paragraph with another OCR than the editor
/// and translated with OPUS-MT where the editor used Index-Translate).
enum ScreenProfile {
  /// "As in the editor": the editor's settings as they are now — how text is
  /// found, the OCR (engine, model, connection, its way of reading), the
  /// recognition level, the preparation of small text, the check of lines,
  /// the reading order, the language of the text and the translator with its
  /// level. Followed live: a change in the editor is the screen's too.
  editor,

  /// "Own settings for the screen": [ScreenToolSettings.content],
  /// [ScreenToolSettings.ocr], the detector, level, preparation and check of
  /// lines below, the language and the translator chosen for the screen.
  own,
}

/// How a translation is shown over the screen.
enum ScreenLook {
  /// A plate of [ScreenToolSettings.plateColour] over the original with text
  /// of [ScreenToolSettings.textColour] (the owner's idea: quick, the
  /// picture is not cleaned). Dark by default.
  plate,

  /// A plate of the background's colour with dark or light text, as if the
  /// text were replaced in place.
  inPlace,
}

/// Where a translation is shown.
enum ScreenDisplay {
  /// Over the text it translates.
  over,

  /// In a window of its own that can be moved and stretched (the owner's
  /// idea of 2026-11-26: read in one place, the translation in another).
  window,
}

/// What the screen shows, for finding its text.
enum ScreenContent {
  /// Sites, games, programs: lines of text ("Sites and games").
  screens,

  /// Comics and manga in a reader or a browser: speech bubbles, vertical
  /// text (the comics' detector, as in the editor).
  comics,
}

/// How a watched frame is read again.
enum ScreenWatchMode {
  /// By itself, when its picture changed and settled.
  auto,

  /// Only when asked: "Again" in the ball's menu, its key or the frame's ⟳.
  manual,
}

/// The letter case of the translations on the screen.
enum ScreenTextCase {
  /// As the translator wrote it.
  asIs,

  /// A translation in capitals becomes ordinary sentences (comics and games
  /// often write in capitals and the translators copy them).
  normal,

  /// Everything in capitals.
  upper,

  /// Capitals where the source text is in capitals, ordinary letters
  /// elsewhere (as [TextCase.source]).
  source,

  /// All small letters.
  lower,
}

/// The actions of the Screen Translator's keys (global hot keys).
enum ScreenKeyAction {
  once('once', 1),
  watch('watch', 2),
  again('again', 3),
  clear('clear', 4),
  multi('multi', 5),
  whole('whole', 6),
  original('original', 7);

  const ScreenKeyAction(this.id, this.hotKey);

  /// Stored in the settings.
  final String id;

  /// The id of the hot key the native half reports.
  final int hotKey;

  static ScreenKeyAction? ofHotKey(int id) => values.where((a) => a.hotKey == id).firstOrNull;
}

/// A frame of the screen to translate: where it is, and how.
class ScreenFrame {
  const ScreenFrame(this.x, this.y, this.w, this.h, {this.watch = false, this.whole = false});

  /// Physical pixels of the screen.
  final int x;
  final int y;
  final int w;
  final int h;

  /// Read again whenever its picture changes (else once).
  final bool watch;

  /// Everything in the frame is one text with one translation (else each
  /// block of text found in it gets its own).
  final bool whole;

  Map<String, Object?> toJson() => {'x': x, 'y': y, 'w': w, 'h': h, 'watch': watch, 'whole': whole};

  static ScreenFrame? fromJson(Object? json) {
    if (json is! Map) return null;
    int? n(String k) => (json[k] as num?)?.toInt();
    final x = n('x'), y = n('y'), w = n('w'), h = n('h');
    if (x == null || y == null || w == null || h == null || w <= 0 || h <= 0) return null;
    return ScreenFrame(x, y, w, h, watch: json['watch'] == true, whole: json['whole'] == true);
  }
}

/// A part of the screen as shares of its width and height (0 to 1), so it
/// still fits when the resolution changes: the area "the whole screen"
/// stands for ([ScreenToolSettings.wholeAreas]).
class ScreenShare {
  const ScreenShare(this.x, this.y, this.w, this.h);

  final double x;
  final double y;
  final double w;
  final double h;

  List<double> toJson() => [x, y, w, h];

  static ScreenShare? fromJson(Object? json) {
    if (json is! List || json.length != 4 || json.any((v) => v is! num)) return null;
    final [x, y, w, h] = [for (final v in json) (v as num).toDouble()];
    if (x < 0 || y < 0 || w <= 0 || h <= 0 || x + w > 1.0001 || y + h > 1.0001) return null;
    return ScreenShare(x, y, w, h);
  }

  @override
  bool operator ==(Object other) =>
      other is ScreenShare && other.x == x && other.y == y && other.w == w && other.h == h;

  @override
  int get hashCode => Object.hash(x, y, w, h);
}

/// How the Screen Translator reads (2026-11-27): its own recognition engine,
/// model, connection and way of translating, apart from the comics' (the
/// owner had to look for them under "Comics"). The connections of "Own
/// server" and the keys in the protected storage are the program's, shared.
class ScreenOcrSettings {
  const ScreenOcrSettings({
    this.engine = 'default',
    this.profile,
    this.values = const {},
    this.fromImage = false,
    this.onlyTranslation = true,
  });

  /// The OCR plugin.
  final String engine;

  /// The connection of "Own server" that [ownServerOcrId] reads through: ''
  /// the first one, the id of a named one; null: an address of its own (as
  /// the comics' settings from before the connections).
  final String? profile;

  /// The screen's own settings of the engines (model, limits, prompt): plugin
  /// id → key → value. Never keys: they stay in the protected storage.
  final Map<String, Map<String, Object?>> values;

  /// "From the picture": the model that sees pictures gets the frame and
  /// translates it in the same request (off: "OCR + translation", the text
  /// read goes to the screen's translator). Only with a [byModel] engine.
  final bool fromImage;

  /// With [fromImage]: the model writes only the translation, not the text
  /// it read (a shorter answer; nothing to compare with the original).
  final bool onlyTranslation;

  /// The engines that are language models by key (they can translate while
  /// reading).
  static const modelReaders = {openRouterOcrId, ownServerOcrId};
  static const openRouterOcrId = 'openrouter_ocr';
  static const ownServerOcrId = 'openai_compatible_ocr';

  /// Engines the screen cannot use: the exchange with a chat by hand.
  static const unfit = {'chat_ocr'};

  /// Settings of the plugin that the screen sets by itself (the mode above,
  /// and no whole pages: a frame is its own picture).
  static const ownKeys = {'together', 'only_translation', 'page_pictures'};

  /// The engine is a model by key.
  bool get byModel => modelReaders.contains(engine);

  /// The engines that can read and translate in one request: a model by
  /// key. [fromImage] is their one switch, for the settings, the ball's menu
  /// and the request alike.
  static const togetherReaders = modelReaders;

  bool get canTogether => togetherReaders.contains(engine);

  /// The engine reads and translates in one request.
  bool get together => canTogether && fromImage;

  Map<String, Object?> valuesOf(String id) => values[id] ?? const {};

  /// The model chosen for [engine] (empty: none).
  String get model => '${valuesOf(engine)['model'] ?? ''}'.trim();

  /// [key] of [id]'s values set to [value].
  ScreenOcrSettings withValue(String id, String key, Object? value) => copyWith(
    values: {
      ...values,
      id: {...valuesOf(id), key: value},
    },
  );

  ScreenOcrSettings copyWith({
    String? engine,
    String? profile,
    bool clearProfile = false,
    Map<String, Map<String, Object?>>? values,
    bool? fromImage,
    bool? onlyTranslation,
  }) => ScreenOcrSettings(
    engine: engine ?? this.engine,
    profile: clearProfile ? null : profile ?? this.profile,
    values: values ?? this.values,
    fromImage: fromImage ?? this.fromImage,
    onlyTranslation: onlyTranslation ?? this.onlyTranslation,
  );

  Map<String, Object?> toJson() => {
    'engine': engine,
    if (profile != null) 'profile': profile,
    if (values.isNotEmpty)
      'values': {
        for (final e in values.entries) e.key: {...e.value},
      },
    'from_image': fromImage,
    'only_translation': onlyTranslation,
  };

  static ScreenOcrSettings? fromJson(Object? json) {
    if (json is! Map || json['engine'] is! String || (json['engine'] as String).isEmpty) return null;
    final values = json['values'];
    return ScreenOcrSettings(
      engine: json['engine'] as String,
      profile: json['profile'] is String ? json['profile'] as String : null,
      values: {
        if (values is Map)
          for (final e in values.entries)
            if (e.key is String && e.value is Map) e.key as String: (e.value as Map).cast<String, Object?>(),
      },
      fromImage: json['from_image'] == true,
      onlyTranslation: json['only_translation'] != false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ScreenOcrSettings &&
      other.engine == engine &&
      other.profile == profile &&
      other.fromImage == fromImage &&
      other.onlyTranslation == onlyTranslation &&
      _sameValues(other.values, values);

  @override
  int get hashCode => Object.hash(engine, profile, fromImage, onlyTranslation, values.length);

  static bool _sameValues(Map<String, Map<String, Object?>> a, Map<String, Map<String, Object?>> b) {
    if (a.length != b.length) return false;
    for (final e in a.entries) {
      final other = b[e.key];
      if (other == null || other.length != e.value.length) return false;
      for (final v in e.value.entries) {
        if (!other.containsKey(v.key) || other[v.key] != v.value) return false;
      }
    }
    return true;
  }
}

/// Frames remembered under a name, translated again with one click.
class ScreenFrameSet {
  const ScreenFrameSet(this.name, this.frames);

  final String name;
  final List<ScreenFrame> frames;

  Map<String, Object?> toJson() => {
    'name': name,
    'frames': [for (final f in frames) f.toJson()],
  };

  static ScreenFrameSet? fromJson(Object? json) {
    if (json is! Map || json['name'] is! String) return null;
    final frames = [for (final f in (json['frames'] as List?) ?? const []) ?ScreenFrame.fromJson(f)];
    return frames.isEmpty ? null : ScreenFrameSet(json['name'] as String, frames);
  }
}

class ScreenToolSettings {
  const ScreenToolSettings({
    this.look = ScreenLook.plate,
    this.translator = sameTranslator,
    this.watchMs = 500,
    this.hotKeys = true,
    this.ballRight = true,
    this.ballY = 0.4,
    this.showInShots = true,
    this.whole = false,
    this.sets = const [],
    this.sizeEach = false,
    this.history = true,
    this.historyErrors = true,
    this.maxTokens = defaultMaxTokens,
    this.keyButton = true,
    this.plateColour = darkPlate,
    this.textColour = lightText,
    this.quickPlate1 = darkPlate,
    this.quickText1 = lightText,
    this.quickPlate2 = lightPlate,
    this.quickText2 = darkText,
    this.plateOpacity = 0.9,
    this.textCase = ScreenTextCase.asIs,
    this.fontScale = 1.0,
    this.fontSize = 0,
    this.minFont = 12,
    this.font = '',
    this.autoFont = false,
    this.fontSet = allFontsSet,
    this.alignLeft = false,
    this.display = ScreenDisplay.over,
    this.windowRect,
    this.windowOriginal = false,
    this.frameButtons = true,
    this.tapToClose = true,
    this.hyphenate = true,
    this.hyphenMark = '-',
    this.swipeToClose = false,
    this.wholeScreenTouch = false,
    this.wholeAreas = const {},
    this.wholeNoBars = false,
    this.menuShrink = false,
    this.escToClose = true,
    this.highlight = true,
    this.watchMode = ScreenWatchMode.auto,
    this.oneRequest = true,
    this.sourceLanguage = '',
    this.keys = const {},
    this.content = ScreenContent.screens,
    this.ocr,
    this.profile = ScreenProfile.editor,
    this.detector,
    this.readLevel,
    this.textPrep,
    this.checkLines,
    this.translatorValues = const {},
  });

  /// [translator]: the program's own translator.
  static const sameTranslator = 'same';

  /// [translator] of a named connection of "Own server": this prefix and the
  /// connection's id (the empty id: the first connection).
  static const ownServerPrefix = 'openai_compatible@';

  /// The colours of the dark plate (the default) and of the light one.
  static const darkPlate = 0xFF202020;
  static const lightText = 0xFFFFFFFF;
  static const lightPlate = 0xFFF7F7F2;
  static const darkText = 0xFF111111;

  /// The bounds of [fontScale], [fontSize] and [minFont].
  static const minScale = 0.5;

  /// 500 % (the owner, 2026-12-08: 300 % was right for very small text, and
  /// smaller still may come); the text stays within its frame anyway (it is
  /// drawn on a picture of the frame's size).
  static const maxScale = 5.0;
  static const smallestFont = 8;
  static const largestFont = 96;

  /// The bounds of [watchMs] (0.2 s to a minute).
  static const fastestWatch = 200;
  static const slowestWatch = 60000;

  /// The keys of the actions until the user changes them.
  static const defaultKeys = {
    ScreenKeyAction.once: 'Alt+Q',
    ScreenKeyAction.watch: 'Alt+W',
    ScreenKeyAction.again: 'Alt+R',
    ScreenKeyAction.clear: 'Alt+X',
    ScreenKeyAction.multi: 'Alt+E',
    ScreenKeyAction.whole: '',
    ScreenKeyAction.original: '',
  };

  final ScreenLook look;

  /// Translator plugin of the screen, [sameTranslator] (the default since
  /// 2026-11-20: the owner chose his own server and the screen asked to
  /// download the offline one), or a connection of "Own server"
  /// ([ownServerPrefix]).
  final String translator;

  /// How often a watched area is looked at, in milliseconds.
  final int watchMs;

  /// The global keys ([keys]) are on.
  final bool hotKeys;

  /// The ball's edge (right or left) and height (0 = top, 1 = bottom of the
  /// work area).
  final bool ballRight;
  final double ballY;

  /// Our windows (ball, translations) are seen in screen pictures and
  /// recordings too; then they hide for a moment while we picture the screen.
  final bool showInShots;

  /// New frames are one text each ([ScreenFrame.whole]).
  final bool whole;

  /// Remembered frames ("sets").
  final List<ScreenFrameSet> sets;

  /// Each piece of text found gets the font size that fits its own place
  /// (as other screen translators do); off (the default): the pieces of one
  /// paragraph share a size.
  final bool sizeEach;

  /// What is read and translated is kept on this computer (Settings → Screen
  /// → History).
  final bool history;

  /// Failed readings go to the history too, with the error (the owner's
  /// wish of 2026-12-08; on by default).
  final bool historyErrors;

  /// The longest answer a model may give to one reading of the screen
  /// (tokens; 0: as in the model's own settings). The owner, 2026-12-08:
  /// about 2000, so one reading never costs much (a model that thinks
  /// stops at it instead of spending thousands).
  final int maxTokens;

  static const defaultMaxTokens = 2000;

  /// "Key details" on the ball's menu (the owner, 2026-12-09: the balance
  /// without opening the settings; it can be hidden).
  final bool keyButton;

  /// The choices of [maxTokens] (0: no limit of the screen's own).
  static const maxTokensChoices = [0, 500, 1000, 2000, 4000, 8000];

  /// The colours of [ScreenLook.plate] (ARGB; the plate's alpha comes from
  /// [plateOpacity]) and of its text.
  final int plateColour;
  final int textColour;

  /// The two quick plates (the two circles of the ball's menu and of the
  /// settings; the owner's idea 14 of 2026-12-06): their plate and text
  /// colours, dark and light at first, set by the user.
  final int quickPlate1, quickText1, quickPlate2, quickText2;

  /// How much the plate hides what is under it (0.3–1).
  final double plateOpacity;

  final ScreenTextCase textCase;

  /// The size the text gets by itself (about the original's) times this.
  final double fontScale;

  /// A size of its own (logical pixels, the monitor's scale applies); 0: by
  /// itself ([fontScale]).
  final int fontSize;

  /// Smaller than this (logical pixels) the text never gets: the plate grows.
  final int minFont;

  /// The font of the translations: a font setting as the comics' ('' the
  /// system's font, as before 2026-12-06; a family or a font file).
  final String font;

  /// Each translation in the font most like its original's lettering
  /// (weight, slant, width), from the program's fonts; off by default (the
  /// owner's wish of 2026-12-06), [font] then.
  final bool autoFont;

  /// The set of fonts [autoFont] picks from (a [FontSet]'s id of the
  /// settings; [allFontsSet], the default: every font but the effect ones).
  final String fontSet;

  /// Lines start at the left (off: centred).
  final bool alignLeft;

  final ScreenDisplay display;

  /// Where the window of translations was put last ([ScreenDisplay.window]).
  final ScreenFrame? windowRect;

  /// The window shows the text read too.
  final bool windowOriginal;

  /// Small buttons over each frame (move, hide, read again, remove).
  final bool frameButtons;

  /// A click on a translation takes it away.
  final bool tapToClose;

  /// Russian words of the plates may be broken by syllables, with
  /// [hyphenMark] (the owner's wish of 2026-12-06); off: words stay whole
  /// and the letters get smaller. Before, a word too long for its plate was
  /// cut anywhere, without a sign ("вчетв|ером", a comma on a line of its own).
  final bool hyphenate;

  /// The sign at the end of a broken part; empty: '-'.
  final String hyphenMark;

  /// With [tapToClose]: a swipe up on a translation takes it away instead of
  /// a tap, and a press held hides it while held (the original under it).
  final bool swipeToClose;

  /// The whole screen takes the touches while a translation is shown (the
  /// owner's wish of 2026-12-04, a phone held in one hand): a press held
  /// anywhere, the game too, hides every translation while held (the
  /// original); a swipe up anywhere takes them all away (a watched frame's
  /// hides until its text changes). The app under them gets no touches
  /// meanwhile. The translations themselves let the touches through.
  final bool wholeScreenTouch;

  /// What "Translate the whole screen" takes (the owner's idea of
  /// 2026-12-05: not the browser's bar, not the phone's battery and clock):
  /// an area of the user's per [wholeAreaKey], else the whole screen.
  final Map<String, ScreenShare> wholeAreas;

  /// Without an area of the user's, "the whole screen" leaves out the
  /// system bars and the cutout (Android; off at first: some phones report
  /// them oddly).
  final bool wholeNoBars;

  /// The key of [wholeAreas] for a screen [w] by [h]: a phone keeps one area
  /// upright and one on its side; a computer's screen is always the latter.
  static String wholeAreaKey(int w, int h) => w >= h ? 'landscape' : 'portrait';

  /// The user's area of "the whole screen" for a screen [w] by [h], if any.
  ScreenShare? wholeAreaFor(int w, int h) => wholeAreas[wholeAreaKey(w, h)];

  /// The same with the area for a screen [w] by [h] set to [area] (null: none).
  ScreenToolSettings withWholeArea(int w, int h, ScreenShare? area) {
    final key = wholeAreaKey(w, h);
    return copyWith(
      wholeAreas: {...wholeAreas}
        ..remove(key)
        ..addAll({key: ?area}),
    );
  }

  /// The menu taller than the screen (a phone on its side): drawn smaller to
  /// fit (true), or as large as ever and scrolled with a finger or the wheel.
  final bool menuShrink;

  /// Esc takes the one-time translations away (while there are some).
  final bool escToClose;

  /// The frame being read is outlined, so it is clear what goes to reading
  /// (and, with a translator over the network, what is sent).
  final bool highlight;

  /// Both frame aids on or off, or null when configured separately.
  bool? get frameControls => frameButtons == highlight ? frameButtons : null;

  ScreenToolSettings withFrameControls(bool enabled) => copyWith(frameButtons: enabled, highlight: enabled);

  final ScreenWatchMode watchMode;

  /// "Merge frames": several frames drawn at once (or a set) go in one
  /// request (a model by key takes them up to its "Pictures in one
  /// request"; more go in another request).
  final bool oneRequest;

  /// The language of the text on the screen: `Auto` — told by the letters,
  /// or a language name (empty, as older settings had it: as in the program;
  /// it is given the program's language once, see
  /// `AppSettings.settleScreenSettings`).
  final String sourceLanguage;

  /// The keys changed by the user ([ScreenKeyAction.id] → `Alt+Q`; empty:
  /// no key); the rest are [defaultKeys].
  final Map<String, String> keys;

  /// What the screen shows: how its text is found.
  final ScreenContent content;

  /// How the screen reads; null: not chosen yet (settings from before the
  /// screen had its own), see `AppSettings.screenOcr`.
  final ScreenOcrSettings? ocr;

  /// Where the reading settings come from: the editor's (the default of a new
  /// profile) or the screen's own. Settings saved before there was a choice
  /// keep their own (see [ScreenToolSettings.fromJson]).
  final ScreenProfile profile;

  /// [ScreenProfile.own]: the detector, the recognition level (a `ReadLevel`
  /// name), the preparation of small text and the check of lines chosen for
  /// the screen; null: the program's for [content] (as before they could be
  /// chosen apart, so settings of before read as they did).
  final String? detector;
  final String? readLevel;
  final String? textPrep;
  final bool? checkLines;

  /// [ScreenProfile.own]: settings of a translator chosen for the screen by
  /// name (not "as in the program"), over the program's: plugin id → key →
  /// value (the offline translator's `level` and `quick`). Never keys: they
  /// stay in the protected storage.
  final Map<String, Map<String, Object?>> translatorValues;

  /// The settings of translator [id] the screen sets apart from the program.
  Map<String, Object?> translatorValuesOf(String id) => translatorValues[id] ?? const {};

  /// [key] of translator [id] set to [value] for the screen alone.
  ScreenToolSettings withTranslatorValue(String id, String key, Object? value) => copyWith(
    translatorValues: {
      ...translatorValues,
      id: {...translatorValuesOf(id), key: value},
    },
  );

  /// The key of [action] as shown and stored (`Alt+Q`), empty for none.
  String keyOf(ScreenKeyAction action) => keys[action.id] ?? defaultKeys[action] ?? '';

  /// The connection of "Own server" chosen for the screen, or null.
  String? get ownServerProfile =>
      translator.startsWith(ownServerPrefix) ? translator.substring(ownServerPrefix.length) : null;

  ScreenToolSettings copyWith({
    ScreenLook? look,
    String? translator,
    int? watchMs,
    bool? hotKeys,
    bool? ballRight,
    double? ballY,
    bool? showInShots,
    bool? whole,
    List<ScreenFrameSet>? sets,
    bool? sizeEach,
    bool? history,
    bool? historyErrors,
    int? maxTokens,
    bool? keyButton,
    int? plateColour,
    int? textColour,
    int? quickPlate1,
    int? quickText1,
    int? quickPlate2,
    int? quickText2,
    double? plateOpacity,
    ScreenTextCase? textCase,
    double? fontScale,
    int? fontSize,
    int? minFont,
    String? font,
    bool? autoFont,
    String? fontSet,
    bool? alignLeft,
    ScreenDisplay? display,
    ScreenFrame? windowRect,
    bool? windowOriginal,
    bool? frameButtons,
    bool? tapToClose,
    bool? hyphenate,
    String? hyphenMark,
    bool? swipeToClose,
    bool? wholeScreenTouch,
    Map<String, ScreenShare>? wholeAreas,
    bool? wholeNoBars,
    bool? menuShrink,
    bool? escToClose,
    bool? highlight,
    ScreenWatchMode? watchMode,
    bool? oneRequest,
    String? sourceLanguage,
    Map<String, String>? keys,
    ScreenContent? content,
    ScreenOcrSettings? ocr,
    ScreenProfile? profile,
    String? detector,
    String? readLevel,
    String? textPrep,
    bool? checkLines,
    Map<String, Map<String, Object?>>? translatorValues,
  }) => ScreenToolSettings(
    look: look ?? this.look,
    translator: translator ?? this.translator,
    watchMs: (watchMs ?? this.watchMs).clamp(fastestWatch, slowestWatch),
    hotKeys: hotKeys ?? this.hotKeys,
    ballRight: ballRight ?? this.ballRight,
    ballY: ballY ?? this.ballY,
    showInShots: showInShots ?? this.showInShots,
    whole: whole ?? this.whole,
    sets: sets ?? this.sets,
    sizeEach: sizeEach ?? this.sizeEach,
    history: history ?? this.history,
    historyErrors: historyErrors ?? this.historyErrors,
    maxTokens: maxTokens ?? this.maxTokens,
    keyButton: keyButton ?? this.keyButton,
    plateColour: plateColour ?? this.plateColour,
    textColour: textColour ?? this.textColour,
    quickPlate1: quickPlate1 ?? this.quickPlate1,
    quickText1: quickText1 ?? this.quickText1,
    quickPlate2: quickPlate2 ?? this.quickPlate2,
    quickText2: quickText2 ?? this.quickText2,
    plateOpacity: (plateOpacity ?? this.plateOpacity).clamp(0.3, 1.0),
    textCase: textCase ?? this.textCase,
    fontScale: (fontScale ?? this.fontScale).clamp(minScale, maxScale),
    fontSize: fontSize ?? this.fontSize,
    minFont: (minFont ?? this.minFont).clamp(smallestFont, largestFont),
    font: font ?? this.font,
    autoFont: autoFont ?? this.autoFont,
    fontSet: fontSet ?? this.fontSet,
    alignLeft: alignLeft ?? this.alignLeft,
    display: display ?? this.display,
    windowRect: windowRect ?? this.windowRect,
    windowOriginal: windowOriginal ?? this.windowOriginal,
    frameButtons: frameButtons ?? this.frameButtons,
    tapToClose: tapToClose ?? this.tapToClose,
    hyphenate: hyphenate ?? this.hyphenate,
    hyphenMark: hyphenMark ?? this.hyphenMark,
    swipeToClose: swipeToClose ?? this.swipeToClose,
    wholeScreenTouch: wholeScreenTouch ?? this.wholeScreenTouch,
    wholeAreas: wholeAreas ?? this.wholeAreas,
    wholeNoBars: wholeNoBars ?? this.wholeNoBars,
    menuShrink: menuShrink ?? this.menuShrink,
    escToClose: escToClose ?? this.escToClose,
    highlight: highlight ?? this.highlight,
    watchMode: watchMode ?? this.watchMode,
    oneRequest: oneRequest ?? this.oneRequest,
    sourceLanguage: sourceLanguage ?? this.sourceLanguage,
    keys: keys ?? this.keys,
    content: content ?? this.content,
    ocr: ocr ?? this.ocr,
    profile: profile ?? this.profile,
    detector: detector ?? this.detector,
    readLevel: readLevel ?? this.readLevel,
    textPrep: textPrep ?? this.textPrep,
    checkLines: checkLines ?? this.checkLines,
    translatorValues: translatorValues ?? this.translatorValues,
  );

  /// Everything that changes how a translation shown looks: when it differs,
  /// the translations on the screen are drawn again.
  Object get lookKey => (
    look,
    plateColour,
    textColour,
    plateOpacity,
    textCase,
    fontScale,
    fontSize,
    minFont,
    font,
    autoFont,
    fontSet,
    alignLeft,
    sizeEach,
    display,
    windowOriginal,
    tapToClose,
    swipeToClose,
    wholeScreenTouch,
    hyphenate,
    hyphenMark,
    quickPlate1,
    quickText1,
    quickPlate2,
    quickText2,
  );

  Map<String, Object?> toJson() => {
    'look': look.name,
    // A new key: the first version saved 'opus_mt' by itself, not chosen.
    'translator_choice': translator,
    'watch_ms': watchMs,
    'hot_keys': hotKeys,
    'ball_right': ballRight,
    'ball_y': ballY,
    'show_in_shots': showInShots,
    'whole': whole,
    if (sizeEach) 'size_each': true,
    if (!history) 'history': false,
    if (!historyErrors) 'history_errors': false,
    if (maxTokens != defaultMaxTokens) 'max_tokens': maxTokens,
    if (!keyButton) 'key_button': false,
    if (sets.isNotEmpty) 'sets': [for (final s in sets) s.toJson()],
    'plate_colour': plateColour,
    'text_colour': textColour,
    'quick_colours': [
      [quickPlate1, quickText1],
      [quickPlate2, quickText2],
    ],
    'plate_opacity': plateOpacity,
    'text_case': textCase.name,
    'font_scale': fontScale,
    'font_size': fontSize,
    'min_font': minFont,
    if (font.isNotEmpty) 'font': font,
    if (autoFont) 'auto_font': true,
    if (fontSet != allFontsSet) 'font_set': fontSet,
    if (alignLeft) 'align_left': true,
    'display': display.name,
    if (windowRect != null) 'window': windowRect!.toJson(),
    if (windowOriginal) 'window_original': true,
    'frame_buttons': frameButtons,
    'tap_to_close': tapToClose,
    'hyphenate': hyphenate,
    'hyphen_mark': hyphenMark,
    'swipe_to_close': swipeToClose,
    'whole_screen_touch': wholeScreenTouch,
    if (wholeAreas.isNotEmpty) 'whole_areas': {for (final e in wholeAreas.entries) e.key: e.value.toJson()},
    if (wholeNoBars) 'whole_no_bars': true,
    'menu_shrink': menuShrink,
    'esc_to_close': escToClose,
    'highlight': highlight,
    'watch_mode': watchMode.name,
    'one_request': oneRequest,
    if (sourceLanguage.isNotEmpty) 'source_language': sourceLanguage,
    if (keys.isNotEmpty) 'keys': {...keys},
    'content': content.name,
    if (ocr != null) 'ocr': ocr!.toJson(),
    // Always written: a copy made through JSON keeps the choice.
    'profile': profile.name,
    'detector': ?detector,
    'read_level': ?readLevel,
    'text_prep': ?textPrep,
    'check_lines': ?checkLines,
    if (translatorValues.isNotEmpty)
      'translator_values': {
        for (final e in translatorValues.entries) e.key: {...e.value},
      },
  };

  factory ScreenToolSettings.fromJson(Map<String, Object?> json) {
    const d = ScreenToolSettings();
    final translator = json['translator_choice'];
    bool flag(String key, bool fallback) => json[key] is bool ? json[key] as bool : fallback;
    int colour(String key, int fallback) => (json[key] as num?)?.toInt() ?? fallback;
    final keys = json['keys'];
    String? text(String key) => json[key] is String && (json[key] as String).isNotEmpty ? json[key] as String : null;
    // Saved before the profiles: the screen keeps the settings it had (they
    // cannot tell a choice from a value moved over from the comics), and an
    // offline translator chosen by name keeps working as it did, "Low" and
    // quick, now shown and changeable. Nothing saved for the screen yet (a
    // new install, or never used): as in the editor.
    final profile =
        ScreenProfile.values.asNameMap()[json['profile']] ?? (json.isEmpty ? ScreenProfile.editor : ScreenProfile.own);
    final saved = json['translator_values'];
    var translatorValues = <String, Map<String, Object?>>{
      if (saved is Map)
        for (final e in saved.entries)
          if (e.key is String && e.value is Map) e.key as String: (e.value as Map).cast<String, Object?>(),
    };
    if (!json.containsKey('profile') && json.isNotEmpty && translator == 'opus_mt' && translatorValues.isEmpty) {
      translatorValues = {
        'opus_mt': {'level': 'low', 'quick': true},
      };
    }
    return ScreenToolSettings(
      look: ScreenLook.values.asNameMap()[json['look']] ?? d.look,
      translator: translator is String && translator.isNotEmpty ? translator : d.translator,
      watchMs: ((json['watch_ms'] as num?)?.toInt() ?? d.watchMs).clamp(fastestWatch, slowestWatch),
      hotKeys: flag('hot_keys', d.hotKeys),
      ballRight: flag('ball_right', d.ballRight),
      ballY: ((json['ball_y'] as num?)?.toDouble() ?? d.ballY).clamp(0.0, 1.0),
      showInShots: flag('show_in_shots', d.showInShots),
      whole: json['whole'] == true,
      sizeEach: json['size_each'] == true,
      history: json['history'] != false,
      historyErrors: json['history_errors'] != false,
      keyButton: json['key_button'] != false,
      maxTokens: switch (json['max_tokens']) {
        final num n when n >= 0 => n.toInt(),
        _ => defaultMaxTokens,
      },
      sets: [for (final s in (json['sets'] as List?) ?? const []) ?ScreenFrameSet.fromJson(s)],
      plateColour: colour('plate_colour', d.plateColour),
      textColour: colour('text_colour', d.textColour),
      quickPlate1: _quick(json, 0, 0, d.quickPlate1),
      quickText1: _quick(json, 0, 1, d.quickText1),
      quickPlate2: _quick(json, 1, 0, d.quickPlate2),
      quickText2: _quick(json, 1, 1, d.quickText2),
      plateOpacity: ((json['plate_opacity'] as num?)?.toDouble() ?? d.plateOpacity).clamp(0.3, 1.0),
      textCase: ScreenTextCase.values.asNameMap()[json['text_case']] ?? d.textCase,
      fontScale: ((json['font_scale'] as num?)?.toDouble() ?? d.fontScale).clamp(minScale, maxScale),
      fontSize: ((json['font_size'] as num?)?.toInt() ?? d.fontSize).clamp(0, largestFont),
      minFont: ((json['min_font'] as num?)?.toInt() ?? d.minFont).clamp(smallestFont, largestFont),
      font: json['font'] is String ? json['font'] as String : d.font,
      autoFont: json['auto_font'] == true,
      fontSet: json['font_set'] is String ? json['font_set'] as String : d.fontSet,
      alignLeft: json['align_left'] == true,
      display: ScreenDisplay.values.asNameMap()[json['display']] ?? d.display,
      windowRect: ScreenFrame.fromJson(json['window']),
      windowOriginal: json['window_original'] == true,
      frameButtons: flag('frame_buttons', d.frameButtons),
      tapToClose: flag('tap_to_close', d.tapToClose),
      hyphenate: flag('hyphenate', d.hyphenate),
      hyphenMark: json['hyphen_mark'] is String ? json['hyphen_mark'] as String : d.hyphenMark,
      swipeToClose: flag('swipe_to_close', d.swipeToClose),
      wholeScreenTouch: flag('whole_screen_touch', d.wholeScreenTouch),
      wholeAreas: {
        for (final MapEntry(:key, :value) in ((json['whole_areas'] as Map?) ?? const {}).entries)
          '$key': ?ScreenShare.fromJson(value),
      },
      wholeNoBars: flag('whole_no_bars', d.wholeNoBars),
      menuShrink: flag('menu_shrink', d.menuShrink),
      escToClose: flag('esc_to_close', d.escToClose),
      highlight: flag('highlight', d.highlight),
      watchMode: ScreenWatchMode.values.asNameMap()[json['watch_mode']] ?? d.watchMode,
      oneRequest: flag('one_request', d.oneRequest),
      sourceLanguage: json['source_language'] is String ? json['source_language'] as String : d.sourceLanguage,
      keys: keys is Map
          ? {
              for (final e in keys.entries)
                if (e.key is String && e.value is String) e.key as String: e.value as String,
            }
          : const {},
      content: ScreenContent.values.asNameMap()[json['content']] ?? d.content,
      ocr: ScreenOcrSettings.fromJson(json['ocr']),
      profile: profile,
      detector: text('detector'),
      readLevel: text('read_level'),
      textPrep: text('text_prep'),
      checkLines: json['check_lines'] is bool ? json['check_lines'] as bool : null,
      translatorValues: translatorValues,
    );
  }
}

/// A colour of the quick plates saved as `[[plate, text], [plate, text]]`.
int _quick(Map<String, Object?> json, int which, int part, int fallback) {
  final all = json['quick_colours'];
  if (all is! List || all.length <= which) return fallback;
  final pair = all[which];
  if (pair is! List || pair.length <= part) return fallback;
  final v = pair[part];
  return v is int ? v : fallback;
}

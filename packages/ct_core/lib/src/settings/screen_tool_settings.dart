/// Settings of the Screen Translator (step 12, 2026-11-20): how translations
/// are shown over other programs, which translator it uses, how often a
/// watched area is looked at, and where the ball sits.
library;

/// How a translation is shown over the screen.
enum ScreenLook {
  /// A dark plate over the original with white text (the owner's idea:
  /// quick, the picture is not cleaned).
  plate,

  /// A plate of the background's colour with dark or light text, as if the
  /// text were replaced in place.
  inPlace,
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
    this.showInShots = false,
    this.whole = false,
    this.sets = const [],
    this.sizeEach = false,
    this.history = true,
  });

  /// [translator]: the program's own translator.
  static const sameTranslator = 'same';

  final ScreenLook look;

  /// Translator plugin of the screen, or [sameTranslator] (the default since
  /// 2026-11-20: the owner chose his own server and the screen asked to
  /// download the offline one).
  final String translator;

  /// How often a watched area is looked at, in milliseconds.
  final int watchMs;

  /// Alt+Q (once), Alt+W (watch), Alt+R (again), Alt+X (clear all).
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
  }) => ScreenToolSettings(
    look: look ?? this.look,
    translator: translator ?? this.translator,
    watchMs: watchMs ?? this.watchMs,
    hotKeys: hotKeys ?? this.hotKeys,
    ballRight: ballRight ?? this.ballRight,
    ballY: ballY ?? this.ballY,
    showInShots: showInShots ?? this.showInShots,
    whole: whole ?? this.whole,
    sets: sets ?? this.sets,
    sizeEach: sizeEach ?? this.sizeEach,
    history: history ?? this.history,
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
    if (sets.isNotEmpty) 'sets': [for (final s in sets) s.toJson()],
  };

  factory ScreenToolSettings.fromJson(Map<String, Object?> json) {
    const d = ScreenToolSettings();
    final translator = json['translator_choice'];
    return ScreenToolSettings(
      look: ScreenLook.values.asNameMap()[json['look']] ?? d.look,
      translator: translator is String && translator.isNotEmpty ? translator : d.translator,
      watchMs: ((json['watch_ms'] as num?)?.toInt() ?? d.watchMs).clamp(200, 5000),
      hotKeys: json['hot_keys'] is bool ? json['hot_keys'] as bool : d.hotKeys,
      ballRight: json['ball_right'] is bool ? json['ball_right'] as bool : d.ballRight,
      ballY: ((json['ball_y'] as num?)?.toDouble() ?? d.ballY).clamp(0.0, 1.0),
      showInShots: json['show_in_shots'] == true,
      whole: json['whole'] == true,
      sizeEach: json['size_each'] == true,
      history: json['history'] != false,
      sets: [for (final s in (json['sets'] as List?) ?? const []) ?ScreenFrameSet.fromJson(s)],
    );
  }
}

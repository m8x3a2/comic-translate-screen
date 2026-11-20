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

class ScreenToolSettings {
  const ScreenToolSettings({
    this.look = ScreenLook.plate,
    this.translator = sameTranslator,
    this.watchMs = 500,
    this.hotKeys = true,
    this.ballRight = true,
    this.ballY = 0.4,
    this.showInShots = false,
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

  ScreenToolSettings copyWith({
    ScreenLook? look,
    String? translator,
    int? watchMs,
    bool? hotKeys,
    bool? ballRight,
    double? ballY,
    bool? showInShots,
  }) => ScreenToolSettings(
    look: look ?? this.look,
    translator: translator ?? this.translator,
    watchMs: watchMs ?? this.watchMs,
    hotKeys: hotKeys ?? this.hotKeys,
    ballRight: ballRight ?? this.ballRight,
    ballY: ballY ?? this.ballY,
    showInShots: showInShots ?? this.showInShots,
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
    );
  }
}

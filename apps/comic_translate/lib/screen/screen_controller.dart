/// The Screen Translator's brain: the ball, its menu, the buttons over the
/// frames, the area chooser, the frame sets, the windows of translations,
/// the notices and outlines, all in one place and without widgets. Its
/// windows are pictures shown by [ScreenNative]; the program window is never
/// changed (only shown or minimized), so nothing on the screen ever flashes
/// as an empty window.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color, Offset;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart' show Icons;

import '../l10n/app_localizations.dart';
import 'overlay_painter.dart';
import 'screen_keys.dart';
import 'screen_native.dart';
import 'screen_session.dart';
import 'surface_ui.dart';
import 'translation_window.dart';

/// Overlay ids of the menu and of the bar of several frames.
const menuOverlayId = ballOverlayId + 1;
const barOverlayId = ballOverlayId + 2;

/// Sizes, logical pixels.
const ballSize = 56.0;
const menuWidth = 340.0;
const barWidth = 600.0;
const chipHeight = 24.0;

/// The buttons over a frame, logical pixels wide.
double get chipWidth => chipCellWidth * chipCells.length;

/// A press held this long on a translation hides it while held (with
/// [ScreenToolSettings.swipeToClose]); a swipe up this long (logical
/// pixels) takes it away.
const platePeekAfter = Duration(milliseconds: 300);

/// How often the screen is looked at on a phone (a turn without an event).
const screenWatchEvery = Duration(seconds: 2);
const plateSwipeLength = 40.0;

/// A touch screen (Android): the hints speak of a finger, not a mouse.
bool touchScreen = Platform.isAndroid;

/// Clicks on the ball closer than this are a double click.
const doubleClickTime = Duration(milliseconds: 250);

/// How long a notice over a frame stays ("no text found").
const noticeTime = Duration(seconds: 6);

/// The hot key of Esc (see [ScreenNative.setEscape]).
const escapeKey = 10;

/// Android: capturing the screen was stopped (from the notification, or by
/// the system): the Screen Translator turns off.
const captureStoppedKey = 11;

/// Android: the screen turned (or changed its size): everything placed by
/// the old size is placed again.
const screenChangedKey = 12;

/// Android: "Ball back" in the notification (the ball was not to be seen):
/// the screen is read again and the ball placed at its default height.
const ballBackKey = 13;

/// The pages of the Screen Translator's settings the menu opens.
enum ScreenSettingsPage { main, recognition, history }

/// What reads the screen, for the menu's line: the engine's short name, its
/// model (or connection) and whether that model translates too.
class ScreenOcrLabel {
  const ScreenOcrLabel(
    this.engine, {
    this.model = '',
    this.connection = '',
    this.byModel = false,
    this.together = false,
    this.maxPictures,
    this.problem,
    this.editorProfile = false,
    this.detector = '',
    this.level = '',
    this.textPrep = '',
    this.source = '',
    this.translator = '',
  });

  /// "PP-OCR", "Own server", "OpenRouter" ("Default" tells its scheme:
  /// manga-ocr with PP-OCR for large text, by script with "Auto").
  final String engine;

  /// The settings are the editor's ("as in the editor").
  final bool editorProfile;

  /// How text is found, the recognition level (empty: not of this OCR), the
  /// preparation of small text and the language of the text, as shown.
  final String detector;
  final String level;
  final String textPrep;
  final String source;

  /// The translator with its level or model ("Offline · High ·
  /// index-translate-9b-q4"); empty when the model translates.
  final String translator;
  final String model;

  /// The connection of "Own server" (its name or address).
  final String connection;

  /// A model by key that sees pictures (it can translate while it reads).
  final bool byModel;

  /// "From the picture": the model reads and translates in one request.
  final bool together;

  /// The model's "Pictures in one request" (null: not a model).
  final int? maxPictures;

  /// What keeps it from reading ("the connection was deleted", "no model").
  final String? problem;
}

/// [name] shortened to [max] characters for one line: the vendor prefix of
/// a model id goes (`google/gemini-2.5-flash` → `gemini-2.5-flash`), then the
/// middle (`qwen2.5-vl-7b-instruct-q4_k_m` → `qwen2.5-vl-7…-q4_k_m`).
String shortModelName(String name, {int max = 20}) {
  var n = name.trim();
  final slash = n.lastIndexOf('/');
  if (n.length > max && slash > 0 && slash < n.length - 1) n = n.substring(slash + 1);
  if (n.length <= max) return n;
  final keep = max - 1;
  final head = (keep * 0.6).ceil(), tail = keep - head;
  return '${n.substring(0, head)}…${n.substring(n.length - tail)}';
}

/// The menu's line of what reads the screen ([full]: everything, for its
/// help: the profile, how text is found, the level, the language, the
/// translator and what the last reading used).
String ocrLine(AppLocalizations l, ScreenOcrLabel o, {bool full = false}) {
  final detail = o.model.isNotEmpty
      ? (full ? o.model : shortModelName(o.model))
      : (full ? o.connection : shortModelName(o.connection));
  final name = [o.engine, if (detail.isNotEmpty) detail, if (o.level.isNotEmpty) o.level, ?o.problem].join(' · ');
  if (!full) return o.together ? l.screenOcrLineImage(name) : l.screenOcrLine(name);
  final what = [
    o.engine,
    if (o.connection.isNotEmpty && o.model.isNotEmpty) l.screenOcrConnection(o.connection),
    if (o.model.isNotEmpty) l.screenOcrModel(o.model),
    if (o.level.isNotEmpty) l.screenOcrLevel(o.level),
  ].join(', ');
  // Four lines of help in the menu: the rest (how text is found, what the
  // last reading used) is in "Screen → Recognition" and "History".
  return [
    '${o.editorProfile ? l.screenProfileEditor : l.screenProfileOwn}.',
    o.together ? l.screenOcrHelpImage(what) : l.screenOcrHelp(what),
    if (!o.together && o.translator.isNotEmpty) l.screenDetailsTranslator(o.translator),
    ?o.problem,
    l.screenOcrOpen,
  ].join(' ');
}

/// What the controller needs from the program.
abstract interface class ScreenHost {
  AppLocalizations get l;
  ScreenToolSettings get settings;
  Future<void> change(ScreenToolSettings Function(ScreenToolSettings s) change);

  /// The name of translator [id] as the user knows it (a connection of
  /// "Own server": its name).
  String translatorName(String id);

  /// The translator of the program (for "as in the program").
  String get programTranslator;

  /// How the screen reads now ([AppSettings.screenOcr]).
  ScreenOcrSettings get ocr;

  /// What reads the screen, as the menu tells it.
  ScreenOcrLabel get ocrLabel;

  /// Whether the screen's translator may send text now (allowed "always").
  Future<bool> translatorApproved();

  /// The screen's reading and translating start again (another translator).
  void resetPipeline();

  ScreenSession newSession(void Function(ScreenSessionState state) onChange);

  /// The program window in front ([settings]: at the Screen Translator's
  /// settings).
  void openProgram({required bool settings});

  /// The program window in front at [page] of the Screen Translator's
  /// settings.
  void openSettings(ScreenSettingsPage page);

  /// The user turned the Screen Translator off.
  void turnOff();

  /// [text] to the clipboard.
  void copyText(String text);

  /// A bug report with what the Screen Translator did (its log), shown in
  /// its folder.
  Future<void> bugReport();

  /// The keys Windows refused (taken by another program): the settings say
  /// so.
  void keysRefused(List<ScreenKeyAction> actions);

  /// The program's browser window of a chat site is open (the chat site
  /// translates or reads), maybe hidden.
  bool get webChatOpen;

  /// That window shown as it is: what the site shows now.
  Future<void> showWebChat();

  /// The translation profiles saved (Settings → Profiles and templates).
  List<TranslationProfile> get profiles;

  /// The profile the screen translates and reads with now, if one is.
  TranslationProfile? get activeProfile;

  /// Profile [p] put in place for the screen: its own settings, or the
  /// editor's when it works "as in the editor".
  Future<void> useProfile(TranslationProfile p);
}

class ScreenController {
  ScreenController(this.native, this.host);

  final ScreenNative native;
  final ScreenHost host;

  ScreenSession? _session;
  MonitorInfo? _monitor;
  String? _error;
  var _state = const ScreenSessionState();
  var _disposed = false;
  final _subs = <StreamSubscription<Object?>>[];
  Timer? _ticker;

  /// The session's state now (tests).
  ScreenSessionState get state => _state;
  String? get error => _error;

  /// The session (tests).
  ScreenSession? get session => _session;

  // The ball.
  String? _ballKey;
  Offset? _ballDown;
  var _ballMoved = false;
  var _peeking = false;
  Timer? _peekTimer;
  Timer? _clickTimer;

  // The menu.
  var _menuOpen = false;
  PanelLayout? _menu;
  String? _hovered;
  String? _pressed;
  ScreenRect? _menuRect;
  var _menuPainting = false;
  var _menuDirty = false;

  bool get menuOpen => _menuOpen;

  /// The menu's buttons now (tests).
  PanelLayout get menuLayout => _menu ??= _buildMenu();

  /// The scale the menu was drawn at (smaller than the screen's when it
  /// would not fit its height).
  double? get menuScale => _menuScale;
  double? _menuScale;

  /// How far the menu is scrolled (pixels) and how far it can be.
  double get menuScroll => _menuScroll;
  double _menuScroll = 0;
  double _menuScrollMax = 0;

  /// The menu's whole picture (it may be taller than the window showing it).
  (Uint8List, int, int)? _menuPicture;

  /// A press on the menu: where (y) and the scroll then; a drag scrolls.
  (int, double)? _menuDragFrom;
  bool _menuDragging = false;

  // The chooser.
  var _choosing = false;
  var _chooseWatch = false;
  var _multi = false;

  /// The chooser draws the area "the whole screen" stands for (kept, not
  /// read).
  var _choosingWhole = false;

  /// The frames drawn can be changed in the chooser (several, "Advanced"):
  /// moved, stretched, taken away; ← and → on the bar step through what
  /// they were ([_back]) and back ([_forth]).
  var _chooseEdit = false;
  final _back = <List<ScreenRect>>[];
  final _forth = <List<ScreenRect>>[];

  /// The frame being changed in the chooser (⤡ on its buttons): what is
  /// drawn replaces it.
  int? _reshaping;
  var _drawn = <ScreenRect>[];
  var _barAtBottom = false;
  MonitorInfo? _chooserMonitor;
  PanelLayout? _bar;
  String? _barHovered;
  String? _barPressed;

  bool get choosing => _choosing;

  /// The bar's buttons now (tests).
  PanelLayout? get barLayout => _bar;

  // The buttons of the frames: what each shows (hidden, place).
  final _chips = <int, String>{};
  final _hiddenAreas = <int, String>{};
  int? _chipDown;
  ChipCell? _chipCell;
  Offset? _chipAt;
  Timer? _chipTimer;
  var _chipPeek = false;
  var _chipSwiped = false;

  // Clicks on the translations ("a click takes it away").
  /// The whole screen's catcher shown, on this screen (null: none).
  ScreenRect? _catcher;
  Offset? _catcherAt;
  bool _catcherPeeking = false;
  Timer? _catcherTimer;

  int? _plateDown;
  Offset? _plateAt;
  Timer? _platePeekTimer;
  int? _platePeeking;

  // The outlines of a frame set.
  int? _outlined;
  var _outlineCount = 0;

  // The outlines of the frames being read, and of the frames whose
  // translation is in a window.
  final _readingShown = <int, ScreenRect>{};
  String? _readingLabel;
  final _sourceShown = <int, ScreenRect>{};

  // The notices over the frames: what each tells and when it goes.
  final _notices = <int, String>{};
  final _noticeTimers = <int, Timer>{};

  // The windows of translations: where each is and what it shows.
  final _windows = <int, ScreenRect>{};
  final _windowKeys = <int, String>{};
  final _windowHover = <int, WindowPart?>{};
  int? _resizing;
  Offset? _resizeFrom;
  ScreenRect? _resizeStart;
  ScreenRect? _resizeTo;
  var _resizePainting = false;

  // Esc registered for the menu or the translations.
  var _escape = false;

  // Everything over the frames drawn again in turn.
  var _syncing = false;
  var _syncAgain = false;

  // The translator was changed from the menu (not to be asked about again).
  var _settingTranslator = false;
  var _forceShowInShots = false;

  AppLocalizations get _l => host.l;

  /// The screen as the native half tells it now, logged when it changed.
  Future<MonitorInfo> _readScreen() async {
    final m = await native.monitor();
    final before = _monitor;
    if (before == null || before.bounds != m.bounds || before.work != m.work) {
      _session?.log?.info('screen_monitor', {
        'bounds': '${m.bounds.w}x${m.bounds.h}',
        'work': '${m.work.x},${m.work.y} ${m.work.w}x${m.work.h}',
        'dpi': m.dpi,
        ...m.debug,
      });
    }
    return m;
  }

  /// Android: the screen looked at now and then, so a turn not told by an
  /// event still places everything anew.
  Timer? _screenWatch;

  Future<void> start({bool forceShowInShots = false}) async {
    try {
      _monitor = await native.monitor();
      if (touchScreen) {
        _screenWatch = Timer.periodic(screenWatchEvery, (_) async {
          if (_disposed || _choosing) return;
          final now = await native.monitor();
          final before = _monitor;
          if (before != null &&
              (before.bounds != now.bounds || before.work != now.work || _turnOf(before) != _turnOf(now))) {
            await screenChanged();
          }
        });
      }
      _session = host.newSession(_onSession);
      // Logged with what each source told (a turned phone told it wrong once).
      _monitor = null;
      _monitor = await _readScreen();
      _forceShowInShots = forceShowInShots;
      await _updateCaptureVisibility(forceShowInShots || host.settings.showInShots);
      await native.setActive(true);
      await _registerKeys();
      _subs
        ..add(native.hotKeys.listen(onHotKey))
        ..add(native.widgetEvents.listen(onWidget))
        ..add(native.chooserEvents.listen(onChooser));
      await _paintBall();
    } catch (e) {
      _error = '$e';
      await _paintBall();
    }
  }

  Future<void> _updateCaptureVisibility(bool showInShots) async {
    // Start hiding overlays for OCR before they become visible in captures.
    if (showInShots) {
      _session?.noteExcluded(false);
    } else {
      _session?.overlaysKeptOut();
    }
    await native.setExcludeFromCapture(!showInShots);
  }

  Future<void> _registerKeys() async {
    final keys = screenHotKeys(host.settings);
    final refused = await native.setHotKeys(keys);
    host.keysRefused([for (final id in refused) ?ScreenKeyAction.ofHotKey(id)]);
  }

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _screenWatch?.cancel();
    _ticker?.cancel();
    _peekTimer?.cancel();
    _clickTimer?.cancel();
    _chipTimer?.cancel();
    _platePeekTimer?.cancel();
    _catcherTimer?.cancel();
    for (final t in _noticeTimers.values) {
      t.cancel();
    }
    for (final s in _subs) {
      await s.cancel();
    }
    await _session?.dispose();
    await native.setHotKeys(const []);
    await native.closeChooser();
    await native.watchOutside(null);
    await native.setEscape(false);
    await native.removeAllOverlays();
    await native.setActive(false);
  }

  void _onSession(ScreenSessionState s) {
    if (_disposed) return;
    _state = s;
    unawaited(_sync());
    unawaited(_paintBall());
    _repaintMenu();
    if (s.busy) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _repaintMenu());
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  /// The buttons, outlines, notices and windows over the frames brought up
  /// to date (one pass at a time; changes meanwhile make another).
  Future<void> _sync() async {
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _syncAgain = false;
        if (_disposed) return;
        final s = _state;
        await _syncChips(s);
        await _syncReading(s);
        await _syncNotices(s);
        await _syncWindows(s);
        await _syncCatcher(s);
        await _syncEscape();
      } while (_syncAgain && !_disposed);
    } finally {
      _syncing = false;
    }
  }

  /// Settings changed in the program window. Returns whether the program
  /// should ask about the new translator (it sends text off the device and
  /// was changed there, not from the menu).
  Future<bool> settingsChanged(ScreenToolSettings before, ScreenToolSettings now) async {
    _session?.settings = now;
    if (before.showInShots != now.showInShots && !_forceShowInShots) {
      await _updateCaptureVisibility(now.showInShots);
    }
    if (before.hotKeys != now.hotKeys || !_sameKeys(before, now)) await _registerKeys();
    if (before.ballRight != now.ballRight || before.ballY != now.ballY) {
      _ballKey = null;
      await _paintBall();
    }
    // The way of touches or the display changed while a press held the
    // translations hidden: they come back, the catcher follows the new way.
    if ((before.wholeScreenTouch != now.wholeScreenTouch || before.display != now.display) &&
        (_catcherPeeking || _catcherAt != null)) {
      _catcherTimer?.cancel();
      _catcherAt = null;
      if (_catcherPeeking) {
        _catcherPeeking = false;
        await _peekAll(false);
      }
    }
    if (before.frameButtons != now.frameButtons ||
        before.lookKey != now.lookKey ||
        before.highlight != now.highlight ||
        before.escToClose != now.escToClose) {
      unawaited(_sync());
    }
    _repaintMenu();
    if (before.ocr != now.ocr || _readingOf(before) != _readingOf(now)) readingChanged();
    if (before.translator == now.translator &&
        before.sourceLanguage == now.sourceLanguage &&
        before.content == now.content) {
      return false;
    }
    readingChanged();
    host.resetPipeline();
    if (before.translator == now.translator || _settingTranslator) return false;
    if (await host.translatorApproved()) {
      _error = null;
      await _paintBall();
      return false;
    }
    return true;
  }

  /// What reading uses changed (the recognition, the translator or its
  /// settings, the languages): the next reading takes the new settings and
  /// shows its result; nothing is read by itself.
  void readingChanged() {
    _session?.readingChanged();
    _repaintMenu();
  }

  /// The screen's own settings of reading besides its recognition: the
  /// profile, how text is found, the translator's own level.
  static String _readingOf(ScreenToolSettings t) =>
      '${t.profile}|${t.detector}|${t.readLevel}|${t.textPrep}|${t.checkLines}|${t.translatorValues}';

  static bool _sameKeys(ScreenToolSettings a, ScreenToolSettings b) =>
      ScreenKeyAction.values.every((k) => a.keyOf(k) == b.keyOf(k));

  void onHotKey(int id) {
    if (id == captureStoppedKey) {
      host.turnOff();
      return;
    }
    if (id == screenChangedKey) {
      unawaited(screenChanged());
      return;
    }
    if (id == ballBackKey) {
      unawaited(ballBack());
      return;
    }
    if (id == escapeKey) {
      // Esc while the menu is open (frames being chosen: the chooser's own),
      // else the one-time translations go.
      if (_menuOpen) {
        unawaited(closeMenu());
      } else if (host.settings.escToClose) {
        unawaited(_session?.clearOnce());
      }
      return;
    }
    switch (ScreenKeyAction.ofHotKey(id)) {
      case ScreenKeyAction.once:
        unawaited(choose(watch: false));
      case ScreenKeyAction.watch:
        unawaited(choose(watch: true));
      case ScreenKeyAction.again:
        unawaited(_session?.again());
      case ScreenKeyAction.clear:
        unawaited(_session?.clear());
      case ScreenKeyAction.multi:
        unawaited(choose(watch: false, multi: true));
      case ScreenKeyAction.whole:
        unawaited(translateWholeScreen());
      case ScreenKeyAction.original:
        unawaited(_session?.showOriginal(!_state.originalShown));
      case null:
        break;
    }
  }

  void onWidget(WidgetEvent e) {
    if (_disposed) return;
    if (e.id == ballOverlayId) {
      _onBall(e);
    } else if (e.id == menuOverlayId) {
      _onMenu(e);
    } else if (e.id == barOverlayId) {
      _onBar(e);
    } else if (e.id == catcherOverlayId) {
      _onCatcher(e);
    } else if (e.id >= chipOverlayBase && e.id < ballOverlayId) {
      _onChip(e.id - chipOverlayBase, e);
    } else if (e.id >= windowOverlayBase && e.id < sourceOverlayBase) {
      _onWindow(e.id - windowOverlayBase, e);
    } else if (e.id > 0 && e.id < outlineOverlayBase) {
      _onPlate(e.id, e);
    }
  }

  // ---------------------------------------------------------------- the ball

  /// The ball's rectangle at the chosen edge and height.
  ScreenRect _ballRect() {
    final m = _monitor!;
    final s = host.settings;
    final size = (ballSize * m.scale).round();
    final margin = (4 * m.scale).round();
    final x = s.ballRight ? m.work.right - size - margin : m.work.x + margin;
    final y = (m.work.y + (s.ballY * (m.work.h - size)).round()).clamp(
      m.work.y,
      math.max<int>(m.work.y, m.work.bottom - size),
    );
    return ScreenRect(x, y.toInt(), size, size);
  }

  Future<void> _paintBall() async {
    final m = _monitor;
    if (m == null || _disposed) return;
    final s = _state;
    final ring = _error != null || s.areas.any((a) => a.status == AreaStatus.failed)
        ? const Color(0xFFE57373)
        : s.busy
        ? const Color(0xFF40C4FF)
        : s.areas.any((a) => a.status == AreaStatus.empty)
        ? const Color(0xFFFFB74D)
        : s.watching && !s.paused
        ? const Color(0xFF69F0AE)
        : const Color(0xFFB0BEC5);
    final rect = _ballRect();
    final key = '${rect.x},${rect.y},${rect.w},${ring.toARGB32()},${s.areas.length}';
    if (key == _ballKey) return;
    _ballKey = key;
    final rgba = await paintBall(rect.w, fill: const Color(0xFF3949AB), ring: ring, count: s.areas.length);
    if (_disposed) return;
    await native.showOverlay(ballOverlayId, rect, rgba, interactive: true);
  }

  /// A click opens or closes the menu, a double click translates the whole
  /// screen, a press held shows the original while held, a drag moves the
  /// ball (it sticks to the nearest side).
  void _onBall(WidgetEvent e) {
    final scale = _monitor?.scale ?? 1;
    final at = Offset(e.x.toDouble(), e.y.toDouble());
    switch (e.event) {
      case 'down':
        _ballDown = at;
        _ballMoved = false;
        _peekTimer?.cancel();
        _peekTimer = Timer(const Duration(milliseconds: 400), () {
          if (_ballDown == null || _ballMoved || _session == null) return;
          _clickTimer?.cancel();
          _clickTimer = null;
          _peeking = true;
          unawaited(_session!.showOriginal(true));
        });
      case 'move':
        final down = _ballDown;
        if (down == null || _peeking || _ballMoved) return;
        if ((at - down).distance > 5 * scale) {
          _ballMoved = true;
          _peekTimer?.cancel();
          unawaited(_dragBall());
        }
      case 'up':
        _peekTimer?.cancel();
        final was = _ballDown != null;
        _ballDown = null;
        if (_peeking) {
          _peeking = false;
          unawaited(_session?.showOriginal(false));
        } else if (was && !_ballMoved) {
          if (_clickTimer != null) {
            _clickTimer!.cancel();
            _clickTimer = null;
            unawaited(_ballAction('whole'));
          } else {
            _clickTimer = Timer(doubleClickTime, () {
              _clickTimer = null;
              unawaited(toggleMenu());
            });
          }
        }
      case 'right':
        unawaited(toggleMenu());
    }
  }

  Future<void> _ballAction(String id) async {
    await closeMenu();
    await _menuAction(id);
  }

  Future<void> _dragBall() async {
    if (_monitor == null) return;
    await closeMenu();
    final at = await native.dragOverlay(ballOverlayId);
    // The screen as it is now (it may have turned since the ball was put).
    final m = _monitor = await native.monitor(x: at.x + at.w ~/ 2, y: at.y + at.h ~/ 2);
    _ballDown = null;
    final right = at.x + at.w / 2 > m.work.x + m.work.w / 2;
    final span = math.max(1, m.work.h - at.h);
    final y = ((at.y - m.work.y) / span).clamp(0.0, 1.0);
    await host.change((s) => s.copyWith(ballRight: right, ballY: y));
    _ballKey = null;
    await _paintBall();
  }

  /// The screen turned or changed its size: the menu and a frame being
  /// chosen go, the ball is put by the new size, the one-time translations
  /// (placed for the old one) go; watched frames stay.
  Future<void> screenChanged() async {
    if (_disposed) return;
    final before = _monitor;
    final now = await _readScreen();
    // Only the system bars came or went (a game going full screen): the
    // screen is the same, the translations stay where they are; the ball
    // keeps to the new work area.
    // A turn by 180° keeps the size: the rotation tells it (Android).
    final barsOnly = before != null && before.bounds == now.bounds && _turnOf(before) == _turnOf(now);
    if (!barsOnly) {
      await closeMenu();
      if (_choosing) {
        await native.closeChooser();
        await _finish(const []);
      }
    }
    _monitor = now;
    _ballKey = null;
    await _paintBall();
    final m = _monitor;
    if (m != null) {
      final ball = _ballRect();
      _session?.log?.info('screen_ball', {
        'ball': [ball.x, ball.y, ball.w, ball.h],
        'work': [m.work.x, m.work.y, m.work.w, m.work.h],
        if (barsOnly) 'bars_only': true,
      });
    }
    if (barsOnly) {
      if (_menuOpen) unawaited(_paintMenu());
      return;
    }
    await _session?.clearOnce();
  }

  /// How the screen is turned, as Android tells it (null elsewhere).
  static Object? _turnOf(MonitorInfo m) => m.debug['rotation'];

  /// The ball placed again from scratch: the screen read anew, its window
  /// made again at the default height of its side (it was lost somewhere).
  Future<void> ballBack() async {
    if (_disposed) return;
    _session?.log?.info('screen_ball_back', {});
    await native.removeOverlay(ballOverlayId);
    if (host.settings.ballY != ScreenToolSettings().ballY) {
      await host.change((s) => s.copyWith(ballY: ScreenToolSettings().ballY));
    }
    await screenChanged();
  }

  // ---------------------------------------------------------------- the menu

  Future<void> toggleMenu() => _menuOpen ? closeMenu() : openMenu();

  Future<void> openMenu() async {
    if (_menuOpen || _choosing || _disposed) return;
    _monitor = await native.monitor(x: _ballRect().x, y: _ballRect().y);
    _menuOpen = true;
    _hovered = _pressed = null;
    await _paintMenu();
    if (!_menuOpen) return;
    await native.setOverlayShown(menuOverlayId, true);
    await native.watchOutside(menuOverlayId);
    await _syncEscape();
  }

  Future<void> closeMenu() async {
    if (!_menuOpen) return;
    _menuOpen = false;
    _hovered = _pressed = null;
    await native.setOverlayShown(menuOverlayId, false);
    await native.watchOutside(null);
    await _syncEscape();
  }

  void _repaintMenu() {
    _menu = null;
    if (_menuOpen) unawaited(_paintMenu());
    if (_choosing && _multi) unawaited(_paintBar());
  }

  /// Draws the menu (again while it changes; one drawing at a time).
  Future<void> _paintMenu() async {
    if (_menuPainting) {
      _menuDirty = true;
      return;
    }
    _menuPainting = true;
    try {
      do {
        _menuDirty = false;
        final m = _monitor;
        if (m == null || !_menuOpen || _disposed) return;
        final layout = _menu = _buildMenu();
        // Taller than the screen (a phone on its side): drawn smaller to fit,
        // or as large as ever and scrolled (the settings say which).
        final margin = (16 * m.scale).round();
        final room = m.work.h - margin;
        var scale = m.scale;
        final (_, full) = panelPixels(layout, scale);
        // "Smaller": whole on the screen's short side, so the same size
        // upright and on its side.
        final fit = math.min(m.work.h, m.work.w) - margin;
        if (host.settings.menuShrink && full > fit && fit > 0) scale = m.scale * fit / full;
        _menuScale = scale;
        final (w, fullH) = panelPixels(layout, scale);
        final h = room > 0 ? math.min(fullH, room) : fullH;
        _menuScrollMax = (fullH - h).toDouble();
        _menuScroll = _menuScroll.clamp(0, _menuScrollMax);
        final ball = _ballRect();
        final gap = (6 * m.scale).round();
        final x = host.settings.ballRight ? ball.x - w - gap : ball.right + gap;
        final y = (ball.y + ball.h ~/ 2 - h ~/ 3).clamp(m.work.y, math.max<int>(m.work.y, m.work.bottom - h));
        _menuRect = ScreenRect(x.clamp(m.work.x, math.max<int>(m.work.x, m.work.right - w)), y.toInt(), w, h);
        final rgba = await paintPanel(layout, scale, hovered: _hovered, pressed: _pressed, idleHelp: _l.screenBallTips);
        if (!_menuOpen || _disposed) return;
        _menuPicture = (rgba, w, fullH);
        // Taller than the window: the whole picture once, scrolled there.
        final top = _menuScroll.round();
        _menuTall = fullH > h && await native.showTallOverlay(menuOverlayId, _menuRect!, rgba, fullH: fullH, top: top);
        if (!_menuTall) await _showMenuPart();
      } while (_menuDirty);
    } finally {
      _menuPainting = false;
    }
  }

  /// The plates offered in the menu: dark, light (the user's colours too
  /// when they are another).
  static const _dark = (ScreenToolSettings.darkPlate, ScreenToolSettings.lightText);
  static const _light = (ScreenToolSettings.lightPlate, ScreenToolSettings.darkText);

  /// Whether [error] (as shown) is the chat site's refusal of pictures.
  bool _noPictures(String? error) {
    if (error == null) return false;
    final tail = _l.screenRecipeNoPictures('\u0001').split('\u0001').last;
    return error.contains(tail);
  }

  PanelLayout _buildMenu() {
    final l = _l;
    final s = _state;
    final tool = host.settings;
    final b = PanelBuilder(menuWidth)
      ..title(
        l.screenTool,
        buttons: [('report', Icons.bug_report_outlined, l.screenReport), ('close', Icons.remove, l.screenCollapse)],
      );
    // What reads, and how: from the picture (one request) or OCR, then the
    // translator (looked up once for the whole menu).
    final ocr = host.ocrLabel;
    final status = _status(ocr);
    if (status != null) b.text(status.$1, error: status.$2, lines: 3);
    if (s.areas.any((a) => a.status == AreaStatus.empty || a.status == AreaStatus.failed)) {
      b.chips([
        PanelSpec('details', l.screenDetails, icon: Icons.manage_search, help: l.screenDetailsHelp),
        // A request of several frames together failed: one by one.
        if (s.areas.any((a) => a.status == AreaStatus.failed && a.apart))
          PanelSpec('apart', l.screenReadApart, icon: Icons.call_split, help: l.screenReadApartHelp),
        // The recipe of the chat site takes no pictures: where another one
        // (or a local OCR) is chosen.
        if (s.areas.any((a) => a.status == AreaStatus.failed && _noPictures(a.error)))
          PanelSpec('ocr', l.screenOpenRecognition, icon: Icons.tune),
      ]);
    }
    b.tiles([
      PanelSpec('whole', l.screenWhole, icon: Icons.fullscreen, help: l.screenWholeHelp),
      PanelSpec('once', l.screenArea, icon: Icons.crop_free, help: l.screenOnceHelp),
      PanelSpec('multi', l.screenMulti, icon: Icons.dashboard_customize_outlined, help: l.screenMultiHelp),
      PanelSpec('watch', l.screenWatch, icon: Icons.visibility_outlined, help: l.screenWatchHelp),
      PanelSpec(
        'again',
        l.screenAgain,
        icon: Icons.replay,
        help: l.screenAgainHelp,
        enabled: _session?.canRepeat ?? false,
      ),
      PanelSpec('clear', l.screenClear, icon: Icons.clear_all, help: l.screenClearHelp, enabled: s.areas.isNotEmpty),
    ]);
    // What "the whole screen" stands for here, in the corner of its tile:
    // ✎ draws an area of the user's, × (when there is one) gives it up.
    final screen = _monitor?.bounds;
    final ownArea = screen == null ? tool.wholeAreas.isNotEmpty : tool.wholeAreaFor(screen.w, screen.h) != null;
    b.cornerIcons('whole', [
      PanelSpec('wholeArea', '', icon: Icons.edit_outlined, help: l.screenWholeAreaSet, selected: ownArea),
      if (ownArea) PanelSpec('wholeAreaReset', '', icon: Icons.close, help: l.screenWholeAreaReset),
    ]);
    b.link(
      PanelSpec(
        'ocr',
        ocrLine(l, ocr),
        icon: ocr.together ? Icons.image_search : Icons.document_scanner_outlined,
        help: ocrLine(l, ocr, full: true),
      ),
      error: ocr.problem != null,
    );
    // Chips: they wrap rather than cut a long label (another language, a
    // larger font). "As in the editor" the way is the editor's: the row
    // tells the profile instead and leads to the screen's own settings
    // (one row either way: the menu fits a 1080p monitor at 150 %).
    final editor = tool.profile == ScreenProfile.editor;
    b.chips([
      PanelSpec(
        'profile:editor',
        l.screenProfileEditor,
        icon: Icons.sync_alt,
        help: editor ? '${l.screenProfileEditorHelp} ${l.screenModeByEditor}' : l.screenProfileEditorHelp,
        selected: editor,
      ),
      PanelSpec(
        'profile:own',
        l.screenProfileOwnShort,
        icon: Icons.tune,
        help: l.screenProfileOwnHelp,
        selected: !editor,
      ),
    ]);
    if (!editor) {
      b.chips([
        PanelSpec(
          'mode:image',
          l.screenModeImage,
          icon: Icons.image_outlined,
          help: ocr.byModel ? l.screenModeImageHelp : l.screenModeNeedsModel,
          selected: ocr.together,
        ),
        PanelSpec(
          'mode:ocr',
          l.screenModeOcr,
          icon: Icons.text_fields,
          help: l.screenModeOcrHelp,
          selected: !ocr.together,
        ),
      ]);
    }
    // Where the translation goes: over the text, or a window of its own.
    b.chips([
      PanelSpec(
        'display:over',
        l.screenDisplayOver,
        icon: Icons.layers_outlined,
        help: l.screenDisplayOverHelp,
        selected: tool.display == ScreenDisplay.over,
      ),
      PanelSpec(
        'display:window',
        l.screenDisplayWindow,
        icon: Icons.picture_in_picture_alt_outlined,
        help: l.screenDisplayWindowHelp,
        selected: tool.display == ScreenDisplay.window,
      ),
    ]);
    b.chips([
      PanelSpec(
        'frames:simple',
        l.screenViewSimple,
        icon: Icons.tune,
        help: l.screenViewSimpleTip,
        selected: tool.frameControls == false,
      ),
      PanelSpec(
        'frames:advanced',
        l.screenViewFull,
        icon: Icons.settings_suggest_outlined,
        help: l.screenViewFullTip,
        selected: tool.frameControls == true,
      ),
    ]);
    final colours = (tool.plateColour, tool.textColour);
    final plate = tool.look == ScreenLook.plate;
    // The plate and the size of its text on one line (the menu fits a 1080p
    // monitor at 150 % with the profile row in both profiles).
    b.row('${l.screenPlateRow} · ${l.screenTextSizeRow(_sizeLabel(tool))}', [
      PanelSpec(
        'plate:dark',
        '',
        colour: const Color(ScreenToolSettings.darkPlate),
        help: l.screenLookPlate,
        selected: plate && colours == _dark,
      ),
      PanelSpec(
        'plate:light',
        '',
        colour: const Color(ScreenToolSettings.lightPlate),
        help: l.screenLookLight,
        selected: plate && colours == _light,
      ),
      PanelSpec('plate:inPlace', '', icon: Icons.format_color_fill, help: l.screenLookHelpInPlace, selected: !plate),
      if (colours != _dark && colours != _light)
        PanelSpec(
          'plate:mine',
          '',
          colour: Color(tool.plateColour),
          icon: Icons.text_fields,
          help: l.screenLookMine,
          selected: plate,
        ),
      PanelSpec('size:-', '', icon: Icons.text_decrease, help: l.screenTextSmaller),
      PanelSpec('size:+', '', icon: Icons.text_increase, help: l.screenTextLarger),
    ]);
    b.chips([
      PanelSpec(
        'wholeFrame',
        l.screenWholeFrame,
        icon: Icons.crop_square,
        help: l.screenWholeFrameHelp,
        selected: tool.whole,
      ),
      PanelSpec(
        'oneRequest',
        l.screenOneRequest,
        icon: Icons.merge_type,
        help: _mergeHelp(ocr),
        selected: tool.oneRequest,
      ),
      if (s.areas.isNotEmpty)
        PanelSpec(
          'original',
          l.screenOriginal,
          icon: Icons.image_outlined,
          help: l.screenOriginalHelp,
          selected: s.originalShown,
        ),
      if (s.watching)
        PanelSpec(
          'pause',
          s.paused ? l.screenResume : l.screenPause,
          icon: s.paused ? Icons.play_arrow : Icons.pause,
          selected: s.paused,
        ),
      // From the picture the model translates: no translator to switch.
      // "As in the editor" it is the editor's: the button opens the settings.
      if (!ocr.together)
        PanelSpec(
          'translator',
          l.screenTranslator(_translatorLabel(tool, ocr)),
          icon: Icons.translate,
          help: tool.profile == ScreenProfile.editor ? l.screenTranslatorByEditor : l.screenTranslatorSwitch,
        ),
    ]);
    // The translation profiles saved: one tap switches the translator and
    // the reader (the owner's idea: a key stopped working, DeepSeek then).
    final profiles = host.profiles;
    if (profiles.isNotEmpty) {
      final active = host.activeProfile;
      b.chips([
        for (final (i, p) in profiles.indexed)
          PanelSpec(
            'tprofile:$i',
            p.name,
            icon: Icons.bookmark_outline,
            help: l.screenProfileUse,
            selected: active?.name == p.name,
          ),
      ]);
    }
    // The chat site's browser window, hidden while it works: to see it.
    if (host.webChatOpen) {
      b.chips([
        PanelSpec('webchat', l.screenWebChatWindow, icon: Icons.open_in_browser, help: l.screenWebChatWindowHelp),
      ]);
    }
    if (s.areas.isNotEmpty || tool.sets.isNotEmpty) b.divider();
    if (s.areas.isNotEmpty) {
      b.chips([
        PanelSpec(
          'remember',
          l.screenRememberFrames,
          icon: Icons.bookmark_add_outlined,
          help: l.screenRememberFramesHelp,
        ),
      ]);
    }
    if (tool.sets.isNotEmpty) {
      b.text(l.screenSets, dim: true, lines: 1);
      for (final (i, set) in tool.sets.take(8).indexed) {
        b.row('${set.name} (${set.frames.length})', [
          PanelSpec('set:$i:go', '', icon: Icons.play_arrow, help: l.screenSetTranslate),
          PanelSpec('set:$i:show', '', icon: Icons.highlight_alt, help: l.screenSetShow, selected: _outlined == i),
          PanelSpec('set:$i:delete', '', icon: Icons.delete_outline, help: l.screenSetDelete),
        ]);
      }
    }
    b.divider();
    // Icons above their names: three Russian names do not fit side by side.
    b.tiles(perRow: 3, height: 46, [
      PanelSpec('program', l.screenProgram, icon: Icons.open_in_new, help: l.screenProgramOpenHelp),
      PanelSpec('settings', l.screenSettings, icon: Icons.settings_outlined, help: l.screenSettings),
      PanelSpec('off', l.screenBack, icon: Icons.power_settings_new, help: l.screenTurnOffHelp),
    ]);
    b.help(lines: 4);
    return b.build();
  }

  /// The help of "Merge frames": what it groups, and the model's limit of
  /// pictures in one request.
  String _mergeHelp(ScreenOcrLabel ocr) {
    final limit = ocr.byModel && ocr.maxPictures != null ? ' ${_l.screenMergeLimit(ocr.maxPictures!)}' : '';
    return '${_l.screenOneRequestHelp}$limit';
  }

  /// "From the picture" chosen from the menu or the bar: with a model that
  /// sees pictures it is switched on; without one, the settings open where
  /// one is chosen.
  Future<void> _setFromImage(bool on) async {
    if (on && !host.ocrLabel.byModel) {
      await closeMenu();
      host.openSettings(ScreenSettingsPage.recognition);
      return;
    }
    if (host.ocr.fromImage == on) return;
    await host.change((s) => s.copyWith(ocr: (s.ocr ?? host.ocr).copyWith(fromImage: on)));
  }

  /// "100 %" (by itself, its scale) or "18" (a size of its own).
  String _sizeLabel(ScreenToolSettings tool) =>
      tool.fontSize > 0 ? '${tool.fontSize}' : '${(tool.fontScale * 100).round()} %';

  /// The line under the menu's title: an error, what is being read, why
  /// nothing is shown, or how many frames there are.
  (String, bool)? _status(ScreenOcrLabel ocr) {
    final l = _l;
    if (_error != null) return (l.screenFailed(_error!), true);
    final s = _state;
    final reading = s.areas.where((a) => a.status == AreaStatus.reading).toList();
    // Waiting for the worker before reading (the editor works with it).
    if (reading.isNotEmpty && s.wait != null) return (_waitText(s.wait!), false);
    if (reading.isNotEmpty) {
      final since = reading
          .map((a) => a.since)
          .whereType<DateTime>()
          .fold<DateTime?>(null, (m, t) => m == null || t.isBefore(m) ? t : m);
      if (since == null) return (l.screenReading, false);
      final sec = DateTime.now().difference(since).inSeconds;
      return (sec < 15 ? l.screenReadingFor(sec) : l.screenReadingLong(sec), false);
    }
    final failed = s.areas.where((a) => a.status == AreaStatus.failed).firstOrNull;
    if (failed != null) return (l.screenFailed(shortError(failed.error ?? '')), true);
    if (ocr.problem case final problem?) return (l.screenOcrProblem(problem), true);
    if (s.areas.isEmpty) return null;
    final frames = l.screenFramesCount(s.areas.length);
    final outdated = _session?.outdated == true ? ' · ${l.screenSettingsNew}' : '';
    final empty = s.areas.where((a) => a.status == AreaStatus.empty && a.reason != null).toList();
    if (empty.isNotEmpty) {
      final n = s.areas.indexOf(empty.first) + 1;
      return ('$frames · ${l.screenEmptyFrame(n, emptyReasonShort(l, empty.first.reason!))}$outdated', false);
    }
    // Shown, but the answer was not whole: some blocks have no translation.
    final partial = s.areas.where((a) => a.status == AreaStatus.shown && a.missing > 0).firstOrNull;
    if (partial != null) {
      return ('$frames · ${l.screenPartial(s.areas.indexOf(partial) + 1, partial.missing)}$outdated', false);
    }
    return ('${s.watching ? '$frames · ${l.screenWatching}' : frames}$outdated', false);
  }

  /// The translator as the menu tells it, with its level or model ("as in
  /// the editor" / "as in the program": which one).
  String _waitText(ScreenWait wait) => wait == ScreenWait.editor ? _l.screenWaitingEditor : _l.screenWaitingWorker;

  String _translatorLabel(ScreenToolSettings tool, ScreenOcrLabel ocr) {
    final same = tool.profile == ScreenProfile.editor || tool.translator == ScreenToolSettings.sameTranslator;
    final now = ocr.translator.isNotEmpty
        ? ocr.translator
        : host.translatorName(same ? host.programTranslator : tool.translator);
    if (tool.profile == ScreenProfile.editor) return _l.screenTranslatorEditor(now);
    return tool.translator == ScreenToolSettings.sameTranslator ? _l.screenTranslatorSame(now) : now;
  }

  void _onMenu(WidgetEvent e) {
    final m = _monitor;
    final layout = _menu;
    if (m == null) return;
    final scale = _menuScale ?? m.scale;
    final at = Offset(e.x / scale, (e.y + _menuScroll) / scale);
    final item = layout?.hit(at);
    switch (e.event) {
      case 'wheel':
        _scrollMenu(-e.delta / 120 * 48 * m.scale);
        return;
      case 'move' when _menuScrollMax > 0 && _menuDragFrom != null:
        final (fromY, fromScroll) = _menuDragFrom!;
        if (!_menuDragging && (e.y - fromY).abs() > 8 * m.scale) {
          // A finger dragged on the menu scrolls it; no button is pressed.
          _menuDragging = true;
          if (_pressed != null) {
            _pressed = null;
            unawaited(_paintMenu());
          }
        }
        if (_menuDragging) _scrollMenu(fromScroll - (e.y - fromY) - _menuScroll);
        return;
      case 'up' when _menuDragging:
        _menuDragging = false;
        _menuDragFrom = null;
        return;
      case 'hover':
        if (item?.id != _hovered) {
          _hovered = item?.id;
          unawaited(_paintMenu());
        }
      case 'leave':
        if (_hovered != null || _pressed != null) {
          _hovered = _pressed = null;
          unawaited(_paintMenu());
        }
      case 'down':
        _menuDragFrom = (e.y, _menuScroll);
        _menuDragging = false;
        _pressed = item?.id;
        if (_pressed != null) unawaited(_paintMenu());
      case 'move':
        break;
      case 'up':
        final pressed = _pressed;
        _pressed = null;
        if (pressed != null && pressed == item?.id) {
          unawaited(_menuAction(pressed));
        } else if (pressed != null) {
          unawaited(_paintMenu());
        }
      case 'outside':
        unawaited(closeMenu());
    }
  }

  /// The part of the menu's picture in view (all of it when it fits).
  Future<void> _showMenuPart() async {
    // One picture on its way at a time; a finger moving on meanwhile sends
    // only where it is then (no queue of old places: smooth scrolling).
    if (_menuSending) {
      _menuSendAgain = true;
      return;
    }
    _menuSending = true;
    try {
      do {
        _menuSendAgain = false;
        final picture = _menuPicture;
        final rect = _menuRect;
        if (picture == null || rect == null || !_menuOpen || _disposed) return;
        final (rgba, w, fullH) = picture;
        final top = _menuScroll.round().clamp(0, math.max(0, fullH - rect.h)).toInt();
        if (_menuTall) {
          await native.scrollOverlay(menuOverlayId, top);
          continue;
        }
        final part = rect.h >= fullH ? rgba : Uint8List.sublistView(rgba, top * w * 4, (top + rect.h) * w * 4);
        await native.showOverlay(menuOverlayId, rect, Uint8List.fromList(part), interactive: true);
      } while (_menuSendAgain);
    } finally {
      _menuSending = false;
    }
  }

  bool _menuSending = false;

  /// The menu's whole picture is in its window, which scrolls it.
  bool _menuTall = false;
  bool _menuSendAgain = false;

  /// The menu scrolled by [by] pixels (down when positive).
  void _scrollMenu(double by) {
    final next = (_menuScroll + by).clamp(0.0, _menuScrollMax);
    if (next == _menuScroll) return;
    _menuScroll = next;
    unawaited(_showMenuPart());
  }

  /// What a button of the menu does; those that start something close it.
  Future<void> _menuAction(String id) async {
    final session = _session;
    switch (id) {
      case 'close':
        await closeMenu();
      case 'report':
        await closeMenu();
        await host.bugReport();
      case 'webchat':
        await closeMenu();
        await host.showWebChat();
      case final String profile when profile.startsWith('tprofile:'):
        final i = int.tryParse(profile.substring('tprofile:'.length));
        final list = host.profiles;
        if (i == null || i < 0 || i >= list.length) return;
        await host.useProfile(list[i]);
        await _paintMenu();
      case 'whole':
        await closeMenu();
        await translateWholeScreen();
      case 'wholeArea':
        await choose(watch: false, wholeArea: true);
      case 'wholeAreaReset':
        final m = _monitor ?? await native.monitor(x: _ballRect().x, y: _ballRect().y);
        await host.change((t) => t.withWholeArea(m.bounds.w, m.bounds.h, null));
        await _paintMenu();
      case 'once':
        await choose(watch: false);
      case 'multi':
        await choose(watch: false, multi: true);
      case 'watch':
        await choose(watch: true);
      case 'again':
        await closeMenu();
        await session?.again();
      case 'apart':
        await closeMenu();
        await session?.readApart();
      case 'clear':
        await session?.clear();
      case 'plate:dark':
        await host.change((s) => s.copyWith(look: ScreenLook.plate, plateColour: _dark.$1, textColour: _dark.$2));
      case 'plate:light':
        await host.change((s) => s.copyWith(look: ScreenLook.plate, plateColour: _light.$1, textColour: _light.$2));
      case 'plate:inPlace':
        await host.change((s) => s.copyWith(look: ScreenLook.inPlace));
      case 'plate:mine':
        await host.change((s) => s.copyWith(look: ScreenLook.plate));
      case 'size:-' || 'size:+':
        final up = id == 'size:+';
        await host.change(
          (s) => s.fontSize > 0
              ? s.copyWith(
                  fontSize: (s.fontSize + (up ? 2 : -2)).clamp(
                    ScreenToolSettings.smallestFont,
                    ScreenToolSettings.largestFont,
                  ),
                )
              : s.copyWith(fontScale: ((s.fontScale * 10).round() + (up ? 1 : -1)) / 10),
        );
      case 'wholeFrame':
        await host.change((s) => s.copyWith(whole: !s.whole));
      case 'oneRequest':
        await host.change((s) => s.copyWith(oneRequest: !s.oneRequest));
      case 'display:over':
        await host.change((s) => s.copyWith(display: ScreenDisplay.over));
      case 'display:window':
        await host.change((s) => s.copyWith(display: ScreenDisplay.window));
      case 'frames:simple' || 'frames:advanced':
        await host.change((s) => s.withFrameControls(id == 'frames:advanced'));
        await _sync();
      case 'mode:image' || 'mode:ocr':
        if (host.settings.profile == ScreenProfile.editor) return;
        await _setFromImage(id == 'mode:image');
      case 'profile:editor' || 'profile:own':
        await host.change(
          (s) => s.copyWith(profile: id == 'profile:editor' ? ScreenProfile.editor : ScreenProfile.own),
        );
      case 'ocr':
        await closeMenu();
        host.openSettings(ScreenSettingsPage.recognition);
      case 'details':
        await closeMenu();
        host.openSettings(ScreenSettingsPage.history);
      case 'original':
        await session?.showOriginal(!_state.originalShown);
      case 'pause':
        session?.setPaused(!_state.paused);
      case 'translator':
        if (host.settings.profile == ScreenProfile.editor) {
          await closeMenu();
          host.openSettings(ScreenSettingsPage.main);
          return;
        }
        await _nextTranslator();
      case 'remember':
        await _remember(session?.frames ?? const []);
      case 'program':
        await closeMenu();
        host.openProgram(settings: false);
      case 'settings':
        await closeMenu();
        host.openSettings(ScreenSettingsPage.main);
      case 'off':
        await closeMenu();
        host.turnOff();
      default:
        final parts = id.split(':');
        if (parts.length == 3 && parts[0] == 'set') {
          final i = int.tryParse(parts[1]);
          if (i == null) return;
          switch (parts[2]) {
            case 'go':
              await closeMenu();
              await _translateSet(i);
            case 'show':
              await _toggleOutlines(i);
            case 'delete':
              await _deleteSet(i);
          }
        }
    }
    // The look changed from the menu: the session draws again (the program's
    // settings provider tells the host too, which is not there in tests).
    _session?.settings = host.settings;
    _repaintMenu();
  }

  /// The screen's translator in turn: as in the program, offline, and the
  /// one chosen in the settings (if another).
  Future<void> _nextTranslator() async {
    final now = host.settings.translator;
    final order = [
      ScreenToolSettings.sameTranslator,
      'opus_mt',
      if (!const {ScreenToolSettings.sameTranslator, 'opus_mt'}.contains(now)) now,
    ];
    await setTranslator(order[(order.indexOf(now) + 1) % order.length]);
  }

  /// Another translator for the screen; one that sends text off the device
  /// must have been allowed "always" (the program asks when it starts).
  Future<void> setTranslator(String id) async {
    final before = host.settings.translator;
    _settingTranslator = true;
    try {
      await host.change((s) => s.copyWith(translator: id));
      if (!await host.translatorApproved()) {
        await host.change((s) => s.copyWith(translator: before));
        _error = _l.screenNeedsApproval;
      } else {
        host.resetPipeline();
        _error = null;
      }
    } finally {
      _settingTranslator = false;
    }
    await _paintBall();
  }

  // ------------------------------------------------------------- the chooser

  /// Freezes the monitor under the mouse and lets the user draw a frame on it
  /// ([multi]: several, translated together).
  Future<void> choose({required bool watch, bool multi = false, bool wholeArea = false, int? reshape}) async {
    if (_choosing || _session == null || _disposed) return;
    final old = reshape == null ? null : _area(reshape);
    if (reshape != null && old == null) return;
    await closeMenu();
    await _hideOutlines();
    _choosing = true;
    _chooseWatch = old?.watch ?? watch;
    _multi = (multi || old != null) && !wholeArea;
    _choosingWhole = wholeArea;
    _reshaping = old?.id;
    // "Advanced" (the buttons over the frames): what is drawn can be changed.
    _chooseEdit = _multi && (old != null || host.settings.frameButtons);
    _drawn = [?old?.rect];
    _back.clear();
    _forth.clear();
    try {
      // The bar over the chooser for one frame too: what to do, and "Cancel"
      // (a way out by mouse or finger, not only Esc).
      final bounds = await native.openChooser(multi: _multi, bar: barOverlayId, edit: _chooseEdit);
      if (old != null) await native.setChooserRects([old.rect]);
      _chooserMonitor = await native.monitor(x: bounds.x + bounds.w ~/ 2, y: bounds.y + bounds.h ~/ 2);
      await _paintBar();
    } catch (e) {
      _choosing = false;
      _error = '$e';
      await _paintBall();
    }
  }

  void onChooser(ChooserEvent e) {
    if (!_choosing) return;
    switch (e.event) {
      case 'rect':
        // A change (drawn, moved, stretched, taken away): a step to go back to.
        if (!_sameRects(e.rects, _drawn)) {
          _back.add(_drawn);
          _forth.clear();
        }
        _drawn = e.rects;
        unawaited(_paintBar());
      case 'done':
        unawaited(_finish(e.rects));
      case 'cancel':
        unawaited(_finish(const []));
    }
  }

  /// The frames drawn become frames of the screen and are read (in one
  /// request when the settings say so); [remember]: kept as a set too.
  Future<void> _finish(List<ScreenRect> rects, {bool remember = false}) async {
    if (!_choosing) return;
    _choosing = false;
    _bar = null;
    // Whoever ended it, the chooser goes (Windows' closes itself for one
    // frame; Android's too, but never left over the screen).
    await native.closeChooser();
    await native.removeOverlay(barOverlayId);
    final reshaping = _reshaping;
    _reshaping = null;
    _back.clear();
    _forth.clear();
    if (reshaping != null) {
      // The frame changed takes the first drawn; more drawn are frames of
      // their own. None (cancelled, or all taken away): it stays as it was.
      final kept = [
        for (final r in rects)
          if (r.w >= 12 && r.h >= 8) r,
      ];
      _drawn = [];
      if (kept.isEmpty || _area(reshaping) == null) return;
      await _session?.moveArea(reshaping, kept.first);
      final more = [
        for (final r in kept.skip(1)) ScreenFrame(r.x, r.y, r.w, r.h, watch: _chooseWatch, whole: host.settings.whole),
      ];
      if (more.isNotEmpty) await _session?.addFrames(more, together: host.settings.oneRequest);
      return;
    }
    if (_choosingWhole) {
      _choosingWhole = false;
      final m = _chooserMonitor;
      final r = rects.firstOrNull;
      if (m != null && r != null && r.w >= 12 && r.h >= 8) await _keepWholeArea(m, r);
      _drawn = [];
      return;
    }
    final whole = host.settings.whole;
    final frames = [
      for (final r in rects)
        if (r.w >= 12 && r.h >= 8) ScreenFrame(r.x, r.y, r.w, r.h, watch: _chooseWatch, whole: whole),
    ];
    _drawn = [];
    if (frames.isEmpty) return;
    if (remember) await _remember(frames);
    await _session?.addFrames(frames, together: host.settings.oneRequest);
  }

  /// The bar over the chooser while several frames are drawn.
  Future<void> _paintBar() async {
    final m = _chooserMonitor;
    if (m == null || !_choosing) return;
    final l = _l;
    final ocr = host.ocrLabel;
    // As wide as the screen allows (a phone is narrower than the bar).
    final width = math.min(barWidth, m.work.w / m.scale - 16);
    if (!_multi) {
      final one = PanelBuilder(width)
        ..text(
          _choosingWhole
              ? l.screenWholeAreaHint
              : '${_chooseWatch ? l.screenWatch : l.screenOnce}: ${touchScreen ? l.screenChooseHintTouch : l.screenChooseHint}',
          lines: 3,
        )
        ..chips([
          PanelSpec('bar:cancel', l.cancel, icon: Icons.close),
          PanelSpec(
            'bar:move',
            '',
            icon: _barAtBottom ? Icons.vertical_align_top : Icons.vertical_align_bottom,
            help: l.screenBarMove,
          ),
        ]);
      await _showBar(one, m);
      return;
    }
    final b = PanelBuilder(width)
      ..text(
        [
          if (_reshaping == null) touchScreen ? l.screenMultiHintTouch : l.screenMultiHint,
          if (_chooseEdit) touchScreen ? l.screenEditHintTouch : l.screenEditHint,
          l.screenFramesCount(_drawn.length),
        ].join('  '),
        lines: 4,
      )
      ..chips([
        // A step back and forth through the changes ("Advanced").
        if (_chooseEdit) ...[
          PanelSpec('bar:back', '', icon: Icons.undo, help: l.screenEditBack, enabled: _back.isNotEmpty),
          PanelSpec('bar:forth', '', icon: Icons.redo, help: l.screenEditForth, enabled: _forth.isNotEmpty),
        ],
        // A frame changed keeps its own way (once or watched).
        if (_reshaping == null) ...[
          PanelSpec('bar:once', l.screenOnce, selected: !_chooseWatch, help: l.screenOnceHelp),
          PanelSpec('bar:watch', l.screenWatch, selected: _chooseWatch, help: l.screenWatchHelp),
        ],
        PanelSpec(
          'bar:whole',
          l.screenWholeFrame,
          icon: Icons.crop_square,
          selected: host.settings.whole,
          help: l.screenWholeFrameHelp,
        ),
        PanelSpec(
          'bar:together',
          l.screenOneRequest,
          icon: Icons.merge_type,
          selected: host.settings.oneRequest,
          help: _mergeHelp(ocr),
        ),
        PanelSpec(
          'bar:image',
          l.screenModeImage,
          icon: Icons.image_outlined,
          selected: ocr.together,
          help: host.settings.profile == ScreenProfile.editor
              ? l.screenModeByEditor
              : (ocr.byModel ? l.screenModeImageHelp : l.screenModeNeedsModel),
          enabled: ocr.byModel && host.settings.profile == ScreenProfile.own,
        ),
        PanelSpec('bar:go', l.screenTranslateNow, icon: Icons.check, enabled: _drawn.isNotEmpty),
        if (_reshaping == null)
          PanelSpec(
            'bar:remember',
            l.screenRemember,
            icon: Icons.bookmark_add_outlined,
            enabled: _drawn.isNotEmpty,
            help: l.screenRememberFramesHelp,
          ),
        PanelSpec('bar:cancel', _l.cancel, icon: Icons.close),
        PanelSpec(
          'bar:move',
          '',
          icon: _barAtBottom ? Icons.vertical_align_top : Icons.vertical_align_bottom,
          help: l.screenBarMove,
        ),
      ]);
    await _showBar(b, m);
  }

  Future<void> _showBar(PanelBuilder b, MonitorInfo m) async {
    final layout = _bar = b.build();
    final (w, h) = panelPixels(layout, m.scale);
    final margin = (12 * m.scale).round();
    // Inside the part of the screen the system's bars leave.
    final x = m.work.x + math.max(0, (m.work.w - w) ~/ 2).toInt();
    final y = _barAtBottom ? m.work.bottom - h - margin * 4 : m.work.y + margin;
    final rgba = await paintPanel(layout, m.scale, hovered: _barHovered, pressed: _barPressed);
    if (!_choosing || _disposed) return;
    await native.showOverlay(barOverlayId, ScreenRect(x, y, w, h), rgba, interactive: true);
  }

  void _onBar(WidgetEvent e) {
    final m = _chooserMonitor;
    if (m == null || !_choosing) return;
    final item = _bar?.hit(Offset(e.x / m.scale, e.y / m.scale));
    switch (e.event) {
      case 'hover':
        if (item?.id != _barHovered) {
          _barHovered = item?.id;
          unawaited(_paintBar());
        }
      case 'leave':
        _barHovered = _barPressed = null;
        unawaited(_paintBar());
      case 'down':
        _barPressed = item?.id;
        unawaited(_paintBar());
      case 'up':
        final pressed = _barPressed;
        _barPressed = null;
        if (pressed != null && pressed == item?.id) {
          unawaited(_barAction(pressed));
        } else {
          unawaited(_paintBar());
        }
    }
  }

  Future<void> _barAction(String id) async {
    switch (id) {
      case 'bar:once':
        _chooseWatch = false;
      case 'bar:watch':
        _chooseWatch = true;
      case 'bar:whole':
        await host.change((s) => s.copyWith(whole: !s.whole));
      case 'bar:together':
        await host.change((s) => s.copyWith(oneRequest: !s.oneRequest));
      case 'bar:image':
        if (host.settings.profile == ScreenProfile.editor) return;
        await _setFromImage(!host.ocrLabel.together);
      case 'bar:go' || 'bar:remember':
        final drawn = _drawn;
        await native.closeChooser();
        await _finish(drawn, remember: id == 'bar:remember');
        return;
      case 'bar:cancel':
        await native.closeChooser();
        await _finish(const []);
        return;
      case 'bar:move':
        _barAtBottom = !_barAtBottom;
      case 'bar:back' || 'bar:forth':
        final from = id == 'bar:back' ? _back : _forth;
        final to = id == 'bar:back' ? _forth : _back;
        if (from.isEmpty) return;
        to.add(_drawn);
        _drawn = from.removeLast();
        await native.setChooserRects(_drawn);
    }
    await _paintBar();
  }

  static bool _sameRects(List<ScreenRect> a, List<ScreenRect> b) =>
      a.length == b.length && [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((x) => x);

  // ------------------------------------------------- the buttons of the frames

  MonitorInfo? get _screen => _monitor;

  /// The buttons over each frame (when the settings want them): move it,
  /// hide or show its translation (a press held shows the original while
  /// held), read it again, remove it (× or a swipe up).
  Future<void> _syncChips(ScreenSessionState s) async {
    final m = _screen;
    if (m == null) return;
    final want = host.settings.frameButtons;
    if (!want) {
      final id = _chipDown;
      _chipTimer?.cancel();
      _chipDown = null;
      final peek = _chipPeek;
      _chipPeek = false;
      if (id != null && peek && !_hiddenAreas.containsKey(id)) await _showTranslation(id, true);
    }
    final ids = {for (final a in s.areas) a.id};
    for (final id in [..._chips.keys]) {
      if (want && ids.contains(id)) continue;
      _chips.remove(id);
      await native.removeOverlay(chipOverlayBase + id);
    }
    _hiddenAreas.removeWhere((id, _) => !ids.contains(id));
    // A hidden translation shows again when a new one comes.
    for (final a in s.areas) {
      final was = _hiddenAreas[a.id];
      if (was == null || a.status != AreaStatus.shown || was == a.translation) continue;
      _hiddenAreas.remove(a.id);
      _chips.remove(a.id);
      await _showTranslation(a.id, true);
    }
    if (!want) return;
    for (final a in s.areas) {
      if (_disposed) return;
      final hidden = _hiddenAreas.containsKey(a.id);
      final w = (chipWidth * a.scale).round(), h = (chipHeight * a.scale).round();
      final x = (a.rect.right - w).clamp(m.bounds.x, math.max<int>(m.bounds.x, m.bounds.right - w));
      var y = a.rect.y - h - (2 * a.scale).round();
      if (y < m.bounds.y) y = a.rect.y + (2 * a.scale).round();
      final key = '$hidden,$x,$y,$w,$h';
      if (_chips[a.id] == key) continue;
      _chips[a.id] = key;
      final rgba = await paintChip(w, h, hidden: hidden);
      if (_disposed) return;
      if (!host.settings.frameButtons) return;
      await native.showOverlay(chipOverlayBase + a.id, ScreenRect(x, y, w, h), rgba, interactive: true);
    }
  }

  ScreenArea? _area(int id) => _state.areas.where((a) => a.id == id).firstOrNull;

  void _onChip(int id, WidgetEvent e) {
    if (!host.settings.frameButtons) return;
    final area = _area(id);
    final scale = area?.scale ?? _monitor?.scale ?? 1;
    final at = Offset(e.x.toDouble(), e.y.toDouble());
    switch (e.event) {
      case 'down':
        _chipDown = id;
        _chipAt = at;
        _chipSwiped = false;
        _chipPeek = false;
        _chipCell = chipCellAt(at.dx, scale);
        _chipTimer?.cancel();
        if (_chipCell == ChipCell.move) {
          _chipDown = null;
          unawaited(_moveFrame(id));
          return;
        }
        if (_chipCell == ChipCell.reshape) {
          _chipDown = null;
          unawaited(choose(watch: false, reshape: id));
          return;
        }
        _chipTimer = Timer(const Duration(milliseconds: 350), () {
          if (_chipDown != id || _chipSwiped) return;
          _chipPeek = true;
          unawaited(_showTranslation(id, false));
        });
      case 'move':
        final from = _chipAt;
        if (_chipDown != id || _chipSwiped || from == null) return;
        if (at.dy - from.dy < -18 * scale) {
          _chipSwiped = true;
          _chipTimer?.cancel();
          unawaited(_session?.remove(id));
        }
      case 'up':
        _chipTimer?.cancel();
        if (_chipDown != id) return;
        _chipDown = null;
        if (_chipSwiped) return;
        if (_chipPeek) {
          _chipPeek = false;
          unawaited(_showTranslation(id, !_hiddenAreas.containsKey(id)));
          return;
        }
        switch (_chipCell) {
          case ChipCell.eye:
            unawaited(_toggleHidden(id));
          case ChipCell.again:
            unawaited(_session?.readNow(id));
          case ChipCell.close:
            unawaited(_session?.remove(id));
          case ChipCell.move || ChipCell.reshape || null:
            break;
        }
    }
  }

  /// The translation of frame [id] shown or hidden (over it, or its window).
  Future<void> _showTranslation(int id, bool shown) async {
    await native.setOverlayShown(id, shown);
    await native.setOverlayShown(windowOverlayBase + id, shown);
  }

  Future<void> _toggleHidden(int id) async {
    final hide = !_hiddenAreas.containsKey(id);
    if (hide) {
      _hiddenAreas[id] = _area(id)?.translation ?? '';
    } else {
      _hiddenAreas.remove(id);
    }
    await _showTranslation(id, !hide);
    await _sync();
  }

  /// Drags the buttons of frame [id] with the mouse; the frame moves as far
  /// and is read where it ends up.
  Future<void> _moveFrame(int id) async {
    final area = _area(id);
    if (area == null) return;
    final moved = await native
        .dragOverlay(chipOverlayBase + id, frame: area.rect)
        .then<ScreenRect?>((r) => r, onError: (_) => null);
    if (moved == null || _disposed || _area(id)?.rect != area.rect) return;
    await _session?.moveArea(id, moved);
  }

  /// A click on the translation of frame [id] ([ScreenToolSettings.tapToClose]):
  /// a one-time frame goes, a watched one hides its translation until the
  /// text changes.
  void _onPlate(int id, WidgetEvent e) {
    // "Anywhere on the screen": a press on a translation is one anywhere (the
    // translations take the press themselves, so Android draws them as
    // opaque as set: a window that lets touches through is drawn at most 80 %).
    if (host.settings.wholeScreenTouch && host.settings.display == ScreenDisplay.over) return _onCatcher(e);
    final at = Offset(e.x.toDouble(), e.y.toDouble());
    final scale = _area(id)?.scale ?? 1;
    final swipe = host.settings.swipeToClose;
    switch (e.event) {
      case 'down':
        _plateDown = id;
        _plateAt = at;
        _platePeekTimer?.cancel();
        if (swipe) {
          // A press held: the translation hides while held (the original).
          _platePeekTimer = Timer(platePeekAfter, () {
            if (_plateDown != id || _platePeeking != null) return;
            _platePeeking = id;
            unawaited(_session?.peek(id, true));
          });
        }
      case 'move':
        final from = _plateAt;
        if (from != null && _plateDown == id && (at - from).distance > 8 * scale) _platePeekTimer?.cancel();
      case 'up':
        _platePeekTimer?.cancel();
        final from = _plateAt;
        final was = _plateDown == id;
        _plateDown = null;
        if (_platePeeking == id) {
          _platePeeking = null;
          unawaited(_session?.peek(id, false));
          return;
        }
        if (!was || from == null) return;
        final area = _area(id);
        if (area == null) return;
        final moved = at - from;
        final gone = swipe
            // Up by a finger's width, more up than sideways.
            ? moved.dy < -plateSwipeLength * scale && moved.dy.abs() > moved.dx.abs()
            : moved.distance <= 8 * scale;
        if (!gone) return;
        if (area.watch) {
          unawaited(_toggleHidden(id));
        } else {
          unawaited(_session?.remove(id));
        }
    }
  }

  // ------------------------------------------------- the whole screen's touches

  /// The catcher over the whole screen while a translation is shown and
  /// [ScreenToolSettings.wholeScreenTouch] is on; gone otherwise (the app
  /// gets its touches again).
  Future<void> _syncCatcher(ScreenSessionState s) async {
    final m = _screen;
    // A translation seen: shown, not hidden by its eye or a swipe, not under
    // "Original", over its text (in a window of its own there is no such way).
    // A press going on keeps the catcher until it ends.
    final seen =
        !s.originalShown && s.areas.any((a) => a.status == AreaStatus.shown && !_hiddenAreas.containsKey(a.id));
    final want =
        host.settings.wholeScreenTouch &&
        host.settings.display == ScreenDisplay.over &&
        m != null &&
        (seen || _catcherAt != null || _catcherPeeking);
    final rect = want ? m.bounds : null;
    if (rect == _catcher) return;
    if (_catcher != null) {
      _catcher = null;
      await native.removeOverlay(catcherOverlayId);
    }
    if (rect == null || rect.isEmpty || _disposed) return;
    // Alpha 1 of 255: not seen, still a window that takes every press.
    final faint = Uint8List(rect.w * rect.h * 4);
    for (var i = 3; i < faint.length; i += 4) {
      faint[i] = 1;
    }
    _catcher = rect;
    await native.showOverlay(catcherOverlayId, rect, faint, interactive: true);
    _session?.log?.info('screen_catcher', {'shown': true, 'rect': rect.toMap()});
  }

  /// Every frame with a translation shown.
  List<ScreenArea> get _shownAreas => [
    for (final a in _state.areas)
      if (a.status == AreaStatus.shown && !_hiddenAreas.containsKey(a.id)) a,
  ];

  /// What the presses want of all the translations (hidden: the original),
  /// the frames hidden for it so far, and the one pass that brings them
  /// there. One frame at a time, the latest wish read before each: an older
  /// press let go never undoes a newer one (Codex, 2026-12-04: a late native
  /// answer showed a frame during the next hold).
  var _peekWant = false;
  final _peeked = <int>{};
  Future<void>? _peekPass;

  /// All the translations hidden ([on]) or shown again, as the latest press
  /// wants; completes once they are so.
  Future<void> _peekAll(bool on) {
    _peekWant = on;
    return _peekPass ??= _peekRun().whenComplete(() => _peekPass = null);
  }

  Future<void> _peekRun() async {
    while (!_disposed) {
      if (_peekWant) {
        final next = _shownAreas.where((a) => !_peeked.contains(a.id)).firstOrNull;
        if (next == null) return;
        _peeked.add(next.id);
        await _session?.peek(next.id, true);
      } else {
        if (_peeked.isEmpty) return;
        final id = _peeked.first;
        _peeked.remove(id);
        await _session?.peek(id, false);
      }
    }
  }

  /// A press anywhere ([ScreenToolSettings.wholeScreenTouch]): held, every
  /// translation hides while held (the original); a swipe up takes them all
  /// away (a watched frame's hides until its text changes).
  void _onCatcher(WidgetEvent e) {
    final at = Offset(e.x.toDouble(), e.y.toDouble());
    final scale = _screen?.scale ?? 1;
    switch (e.event) {
      case 'down':
        _catcherAt = at;
        _catcherTimer?.cancel();
        _catcherTimer = Timer(platePeekAfter, () {
          if (_catcherAt == null || _catcherPeeking) return;
          _catcherPeeking = true;
          unawaited(_peekAll(true));
        });
      case 'move':
        final from = _catcherAt;
        if (from != null && (at - from).distance > 8 * scale) _catcherTimer?.cancel();
      case 'up':
        _catcherTimer?.cancel();
        final from = _catcherAt;
        _catcherAt = null;
        if (_catcherPeeking) {
          _catcherPeeking = false;
          unawaited(_peekAll(false).then((_) => _sync()));
          return;
        }
        // The press over: the catcher goes when nothing is seen any more.
        unawaited(_sync());
        if (from == null) return;
        final moved = at - from;
        // Up by a finger's width, more up than sideways.
        if (moved.dy < -plateSwipeLength * scale && moved.dy.abs() > moved.dx.abs()) {
          _session?.log?.info('screen_catcher_swipe', {'frames': _shownAreas.length});
          for (final a in _shownAreas) {
            if (a.watch) {
              unawaited(_toggleHidden(a.id));
            } else {
              unawaited(_session?.remove(a.id));
            }
          }
        }
    }
  }

  // ------------------------------------- outlines, notices, windows and Esc

  /// The frames being read outlined ([ScreenToolSettings.highlight]), so it
  /// is clear what goes to reading (and to the translator).
  Future<void> _syncReading(ScreenSessionState s) async {
    final m = _screen;
    if (m == null) return;
    final want = <int, ScreenRect>{
      if (host.settings.highlight)
        for (final a in s.areas)
          if (a.status == AreaStatus.reading) a.id: a.rect,
    };
    // Waiting for the worker: the outline says so, then "Reading".
    final label = s.wait == null ? _l.screenReading : _waitText(s.wait!);
    if (label != _readingLabel) {
      _readingLabel = label;
      for (final id in [..._readingShown.keys]) {
        _readingShown.remove(id);
        await native.removeOverlay(readingOverlayBase + id);
      }
    }
    for (final id in [..._readingShown.keys]) {
      if (want[id] == _readingShown[id]) continue;
      _readingShown.remove(id);
      await native.removeOverlay(readingOverlayBase + id);
    }
    for (final MapEntry(key: id, value: rect) in want.entries) {
      if (_readingShown[id] == rect || _disposed) continue;
      final area = _area(id);
      final scale = area?.scale ?? m.scale;
      final screen = await native.monitor(x: rect.x + rect.w ~/ 2, y: rect.y + rect.h ~/ 2);
      final border = math.max(2, (3 * scale).round());
      final (x, y, w, h, _) = readingOutlineRect(
        rect.x,
        rect.y,
        rect.w,
        rect.h,
        screenX: screen.bounds.x,
        screenY: screen.bounds.y,
        screenW: screen.bounds.w,
        screenH: screen.bounds.h,
        border: border,
      );
      if (w <= 2 * border || h <= 2 * border) continue;
      final rgba = await paintReadingOutline(w, h, label, border: border);
      // Read already, or gone.
      if (_disposed || _area(id)?.status != AreaStatus.reading) continue;
      _readingShown[id] = rect;
      _session?.noteExcluded(await native.showOverlay(readingOverlayBase + id, ScreenRect(x, y, w, h), rgba));
    }
  }

  /// Why nothing is shown over a frame, told over it for a while (once for
  /// each new reason of a watched frame).
  Future<void> _syncNotices(ScreenSessionState s) async {
    final told = <int, (String, bool)>{
      for (final a in s.areas)
        if (a.status == AreaStatus.empty && a.reason != null)
          a.id: (emptyReasonText(_l, a.reason!), false)
        else if (a.status == AreaStatus.failed)
          a.id: (_l.screenFailed(a.error ?? ''), true),
    };
    for (final id in [..._notices.keys]) {
      final now = told[id];
      if (now != null && _notices[id] == now.$1) continue;
      // A new reading came (or the frame went): the old notice goes at once.
      if (now == null) _notices.remove(id);
      _noticeTimers.remove(id)?.cancel();
      await native.removeOverlay(noticeOverlayBase + id);
    }
    for (final MapEntry(key: id, value: (text, error)) in told.entries) {
      if (_notices[id] == text || _disposed) continue;
      final area = _area(id);
      if (area == null) continue;
      _notices[id] = text;
      final scale = area.scale;
      final (rgba, w, h) = await paintNotice(
        text,
        scale,
        error: error,
        maxWidth: math.max(area.rect.w, (220 * scale).round()),
      );
      if (_disposed || _notices[id] != text) continue;
      final m = await native.monitor(x: area.rect.x, y: area.rect.y);
      final x = area.rect.x.clamp(m.bounds.x, math.max<int>(m.bounds.x, m.bounds.right - w));
      // Inside the frame at its top (never in its picture: our windows stay
      // out of it), above it when the frame is too small.
      final y = (area.rect.h >= h + 8 ? area.rect.y + 4 : area.rect.bottom + 4).clamp(
        m.bounds.y,
        math.max<int>(m.bounds.y, m.bounds.bottom - h),
      );
      _session?.noteExcluded(await native.showOverlay(noticeOverlayBase + id, ScreenRect(x, y, w, h), rgba));
      _noticeTimers[id]?.cancel();
      _noticeTimers[id] = Timer(noticeTime, () {
        _noticeTimers.remove(id);
        unawaited(native.removeOverlay(noticeOverlayBase + id));
      });
    }
  }

  /// The windows of translations ([ScreenDisplay.window]) and the outlines
  /// of the frames they belong to; none over the text.
  Future<void> _syncWindows(ScreenSessionState s) async {
    final tool = host.settings;
    final inWindows = tool.display == ScreenDisplay.window;
    final shown = <int>{
      if (inWindows)
        for (final a in s.areas)
          if (_windows.containsKey(a.id) || a.status == AreaStatus.shown) a.id,
    };
    for (final id in [..._windows.keys]) {
      if (shown.contains(id)) continue;
      _windows.remove(id);
      _windowKeys.remove(id);
      _windowHover.remove(id);
      await native.removeOverlay(windowOverlayBase + id);
    }
    // The frames' outlines: where the text is read from.
    final sources = <int, ScreenRect>{
      if (inWindows && tool.highlight)
        for (final a in s.areas) a.id: a.rect,
    };
    for (final id in [..._sourceShown.keys]) {
      if (sources[id] == _sourceShown[id]) continue;
      _sourceShown.remove(id);
      await native.removeOverlay(sourceOverlayBase + id);
    }
    for (final MapEntry(key: id, value: rect) in sources.entries) {
      if (_sourceShown[id] == rect || _disposed) continue;
      final area = _area(id);
      if (area == null) continue;
      final m = await native.monitor(x: rect.x, y: rect.y);
      final border = math.max(1, (2 * area.scale).round());
      final (x, y, w, h, _) = readingOutlineRect(
        rect.x,
        rect.y,
        rect.w,
        rect.h,
        screenX: m.bounds.x,
        screenY: m.bounds.y,
        screenW: m.bounds.w,
        screenH: m.bounds.h,
        border: border,
      );
      if (w <= 2 * border || h <= 2 * border) continue;
      final rgba = await paintOutline(w, h, '${_state.areas.indexOf(area) + 1}', watch: area.watch, fill: false);
      if (_disposed) return;
      _sourceShown[id] = rect;
      _session?.noteExcluded(await native.showOverlay(sourceOverlayBase + id, ScreenRect(x, y, w, h), rgba));
    }
    var index = 0;
    for (final a in s.areas) {
      if (!shown.contains(a.id) || _disposed) continue;
      final blocks = _session?.blocksOf(a.id) ?? const <TextBlock>[];
      if (blocks.isEmpty) continue;
      final rect = _windows[a.id] ?? await _placeWindow(a, index);
      index++;
      await _paintWindow(a.id, rect);
    }
  }

  Future<ScreenRect> _placeWindow(ScreenArea area, int index) async {
    final m = await native.monitor(x: area.rect.x + area.rect.w ~/ 2, y: area.rect.y + area.rect.h ~/ 2);
    final w = m.work;
    final place = windowPlace(
      ScreenFrame(area.rect.x, area.rect.y, area.rect.w, area.rect.h),
      ScreenFrame(w.x, w.y, w.w, w.h),
      area.scale,
      last: host.settings.windowRect,
      index: index,
    );
    return ScreenRect(place.x, place.y, place.w, place.h);
  }

  /// Draws the window of frame [id] at [rect] (when something changed).
  Future<void> _paintWindow(int id, ScreenRect rect) async {
    final area = _area(id);
    if (area == null) return;
    final tool = host.settings;
    final (translation, original) = windowTexts(_session?.blocksOf(id) ?? const [], tool.textCase);
    final hovered = _windowHover[id];
    final key = '$rect|$translation|$original|${tool.lookKey}|$hovered';
    _windows[id] = rect;
    if (_windowKeys[id] == key) return;
    _windowKeys[id] = key;
    final rgba = await paintTranslationWindow(
      rect.w,
      rect.h,
      area.scale,
      translation: translation,
      original: tool.windowOriginal ? original : '',
      style: PlateStyle.of(tool, scale: area.scale),
      hovered: hovered,
    );
    if (_disposed || _windowKeys[id] != key) return;
    _session?.noteExcluded(await native.showOverlay(windowOverlayBase + id, rect, rgba, interactive: true));
    if (_hiddenAreas.containsKey(id)) await native.setOverlayShown(windowOverlayBase + id, false);
  }

  void _onWindow(int id, WidgetEvent e) {
    final rect = _windows[id];
    final area = _area(id);
    if (rect == null || area == null) return;
    final scale = area.scale;
    final part = windowPartAt(e.x.toDouble(), e.y.toDouble(), rect.w, rect.h, scale);
    switch (e.event) {
      case 'hover':
        if (_windowHover[id] != part) {
          _windowHover[id] = part;
          unawaited(_paintWindow(id, rect));
        }
      case 'leave':
        if (_windowHover[id] != null) {
          _windowHover[id] = null;
          unawaited(_paintWindow(id, rect));
        }
      case 'down':
        switch (part) {
          case WindowPart.bar || WindowPart.body:
            unawaited(_dragWindow(id));
          case WindowPart.grip:
            _resizing = id;
            _resizeFrom = Offset(e.x.toDouble(), e.y.toDouble());
            _resizeStart = rect;
          case WindowPart.copy || WindowPart.close:
            break;
        }
      case 'move':
        if (_resizing != id || _resizeFrom == null || _resizeStart == null) return;
        final start = _resizeStart!;
        final minW = (TranslationWindowSizes.minWidth * scale).round();
        final minH = (TranslationWindowSizes.minHeight * scale).round();
        final w = math.max(minW, start.w + (e.x - _resizeFrom!.dx).round());
        final h = math.max(minH, start.h + (e.y - _resizeFrom!.dy).round());
        _resizeTo = ScreenRect(start.x, start.y, w, h);
        unawaited(_paintResize(id));
      case 'up':
        if (_resizing == id) {
          _resizing = null;
          final to = _resizeTo ?? rect;
          _resizeTo = null;
          unawaited(_paintWindow(id, to).then((_) => _rememberWindow(to)));
          return;
        }
        switch (part) {
          case WindowPart.copy:
            final (translation, original) = windowTexts(_session?.blocksOf(id) ?? const [], host.settings.textCase);
            host.copyText(
              host.settings.windowOriginal && original.isNotEmpty ? '$original\n$translation' : translation,
            );
          case WindowPart.close:
            unawaited(_session?.remove(id));
          case WindowPart.bar || WindowPart.body || WindowPart.grip:
            break;
        }
      case 'wheel':
        // The wheel over a window: the text larger or smaller.
        unawaited(_menuAction(e.delta > 0 ? 'size:+' : 'size:-'));
    }
  }

  /// Draws the window being stretched at its newest size (one drawing at a
  /// time, the last size wins).
  Future<void> _paintResize(int id) async {
    if (_resizePainting) return;
    _resizePainting = true;
    try {
      ScreenRect? done;
      while (_resizeTo != null && _resizeTo != done && !_disposed) {
        done = _resizeTo;
        await _paintWindow(id, done!);
      }
    } finally {
      _resizePainting = false;
    }
  }

  Future<void> _dragWindow(int id) async {
    final to = await native.dragOverlay(windowOverlayBase + id).then<ScreenRect?>((r) => r, onError: (_) => null);
    if (to == null || _disposed) return;
    _windows[id] = to;
    _windowKeys.remove(id);
    await _paintWindow(id, to);
    await _rememberWindow(to);
  }

  /// The next windows open where this one was put.
  Future<void> _rememberWindow(ScreenRect r) =>
      host.change((s) => s.copyWith(windowRect: ScreenFrame(r.x, r.y, r.w, r.h)));

  /// Esc is taken while the menu is open, or while one-time translations
  /// are on the screen and Esc takes them away; else games keep it.
  Future<void> _syncEscape() async {
    final want =
        _menuOpen ||
        (host.settings.escToClose &&
            _state.areas.any((a) => !a.watch && (a.status == AreaStatus.shown || a.status == AreaStatus.empty)));
    if (want == _escape || _disposed) return;
    _escape = want;
    await native.setEscape(want);
  }

  // ---------------------------------------------------------- the frame sets

  /// [frames] kept as a new set ("Set 3").
  Future<void> _remember(List<ScreenFrame> frames) async {
    if (frames.isEmpty) return;
    final l = _l;
    await host.change((s) {
      var n = s.sets.length + 1;
      while (s.sets.any((x) => x.name == l.screenSetName(n))) {
        n++;
      }
      return s.copyWith(sets: [...s.sets, ScreenFrameSet(l.screenSetName(n), frames)]);
    });
  }

  Future<void> _translateSet(int i) async {
    final sets = host.settings.sets;
    if (i >= sets.length) return;
    await _hideOutlines();
    await _session?.showFrames(sets[i].frames);
  }

  Future<void> _deleteSet(int i) async {
    if (_outlined == i) await _hideOutlines();
    await host.change((s) => s.copyWith(sets: [...s.sets]..removeAt(i)));
  }

  /// Shows the frames of set [i] as outlines (again: hides them).
  Future<void> _toggleOutlines(int i) async {
    final again = _outlined == i;
    await _hideOutlines();
    if (again) return;
    final set = host.settings.sets.elementAtOrNull(i);
    if (set == null) return;
    for (final (k, f) in set.frames.indexed) {
      final rgba = await paintOutline(f.w, f.h, '${set.name} · ${k + 1}', watch: f.watch);
      await native.showOverlay(outlineOverlayBase + k, ScreenRect(f.x, f.y, f.w, f.h), rgba);
    }
    _outlined = i;
    _outlineCount = set.frames.length;
  }

  Future<void> _hideOutlines() async {
    for (var k = 0; k < _outlineCount; k++) {
      await native.removeOverlay(outlineOverlayBase + k);
    }
    _outlineCount = 0;
    _outlined = null;
  }

  /// The whole monitor under the ball, once.
  Future<void> translateWholeScreen() async {
    final ball = _ballRect();
    final m = await native.monitor(x: ball.x, y: ball.y);
    _monitor = m;
    final area = wholeScreenArea(m, host.settings, touch: touchScreen);
    _session?.log?.info('screen_whole', {
      'own': host.settings.wholeAreaFor(m.bounds.w, m.bounds.h) != null,
      'no_bars': host.settings.wholeNoBars,
      'w': area.w,
      'h': area.h,
    });
    await _session?.addArea(area, watch: false, whole: host.settings.whole);
  }

  /// Area [r] drawn on monitor [m] kept as what "the whole screen" stands
  /// for there (upright or on its side).
  Future<void> _keepWholeArea(MonitorInfo m, ScreenRect r) async {
    final b = m.bounds;
    final x = ((r.x - b.x) / b.w).clamp(0.0, 1.0);
    final y = ((r.y - b.y) / b.h).clamp(0.0, 1.0);
    final share = ScreenShare(x, y, (r.w / b.w).clamp(0.0, 1.0 - x), (r.h / b.h).clamp(0.0, 1.0 - y));
    await host.change((t) => t.withWholeArea(b.w, b.h, share));
    await _paintBall();
  }
}

/// What "Translate the whole screen" takes on monitor [m]: the user's area
/// for a screen of its shape (upright or on its side) when one is kept and
/// still fits, else the screen without the system bars when [t] says so on
/// a phone ([touch]), else the whole screen.
ScreenRect wholeScreenArea(MonitorInfo m, ScreenToolSettings t, {required bool touch}) {
  final b = m.bounds;
  final share = t.wholeAreaFor(b.w, b.h);
  if (share != null) {
    final x = b.x + (share.x * b.w).round();
    final y = b.y + (share.y * b.h).round();
    final w = math.min((share.w * b.w).round(), b.x + b.w - x);
    final h = math.min((share.h * b.h).round(), b.y + b.h - y);
    if (w >= 12 && h >= 8) return ScreenRect(x, y, w, h);
  }
  if (touch && t.wholeNoBars && !m.work.isEmpty) return m.work;
  return b;
}

/// Why nothing is shown over a frame, in words (over the frame).
String emptyReasonText(AppLocalizations l, EmptyReason reason) => switch (reason) {
  EmptyReason.blank => l.screenEmptyBlank,
  EmptyReason.noText => l.screenEmptyNoText,
  EmptyReason.unreadable => l.screenEmptyUnreadable,
  EmptyReason.modelNoText => l.screenEmptyModelNoText,
  EmptyReason.modelNoTranslation => l.screenEmptyModelNoTranslation,
  EmptyReason.untranslated => l.screenEmptyUntranslated,
  EmptyReason.sameText => l.screenEmptySameText,
};

/// The same, short (the menu's line; "Details" tells the rest).
String emptyReasonShort(AppLocalizations l, EmptyReason reason) => switch (reason) {
  EmptyReason.blank => l.screenEmptyShortBlank,
  EmptyReason.noText => l.screenEmptyShortNoText,
  EmptyReason.unreadable => l.screenEmptyShortUnreadable,
  EmptyReason.modelNoText => l.screenEmptyShortModelNoText,
  EmptyReason.modelNoTranslation => l.screenEmptyShortModelNoTranslation,
  EmptyReason.untranslated => l.screenEmptyShortUntranslated,
  EmptyReason.sameText => l.screenEmptyShortSameText,
};

/// The first sentence of [error] without the names of exceptions
/// (`TranslationException: …`), at most about two lines.
String shortError(String error) {
  var e = error.trim().replaceFirst(RegExp(r'^[A-Za-z]+(Exception|Error)(\([^)]*\))?:\s*'), '');
  final nl = e.indexOf('\n');
  if (nl > 0) e = e.substring(0, nl);
  return e.length > 120 ? '${e.substring(0, 119)}…' : e;
}

/// The Screen Translator's brain: the ball, its menu, the buttons over the
/// frames, the area chooser, the frame sets, the windows of translations,
/// the notices and outlines, all in one place and without widgets. Its
/// windows are pictures shown by [ScreenNative]; the program window is never
/// changed (only shown or minimized), so nothing on the screen ever flashes
/// as an empty window.
library;

import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show Color, Offset;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart' show Icons;

import '../l10n/app_localizations.dart';
import 'ocr_label.dart';
import 'overlay_painter.dart';
import 'screen_host_api.dart';
import 'screen_keys.dart';
import 'screen_layout.dart';
import 'screen_native.dart';
import 'screen_reasons.dart';
import 'screen_session.dart';
import 'surface_ui.dart';
import 'translation_window.dart';

export 'ocr_label.dart';
export 'screen_host_api.dart';
export 'screen_layout.dart';
export 'screen_reasons.dart';

part 'controller/ball.dart';
part 'controller/menu.dart';
part 'controller/menu_actions.dart';
part 'controller/menu_layout.dart';
part 'controller/chooser.dart';
part 'controller/frame_buttons.dart';
part 'controller/whole_screen_touch.dart';
part 'controller/overlays.dart';
part 'controller/frame_sets.dart';
part 'controller/whole_screen.dart';

/// The ball's menu keeps its rows (dim when they cannot be used) so its
/// height does not change: on a phone the menu stands at the bottom of the
/// screen, and the rows that came with the first translation pushed every
/// button up (the owner's finding of 2026-12-06). A computer's menu stays
/// short (a screen at 150 % has little height).
bool steadyScreenMenu = Platform.isAndroid;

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

  /// "Key details" on the menu: the answer shown in its row, and whether it
  /// is being asked.
  ({String text, bool error})? _keyLine;
  var _keyChecking = false;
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

  /// What the menu tells changed (the spend of the session).
  void menuChanged() => _repaintMenu();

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

  /// What the presses want of all the translations (hidden: the original),
  /// the frames hidden for it so far, and the one pass that brings them
  /// there. One frame at a time, the latest wish read before each: an older
  /// press let go never undoes a newer one (Codex, 2026-12-04: a late native
  /// answer showed a frame during the next hold).
  var _peekWant = false;
  final _peeked = <int>{};
  Future<void>? _peekPass;

  /// How the screen is turned, as Android tells it (null elsewhere).
  static Object? _turnOf(MonitorInfo m) => m.debug['rotation'];

  bool _menuSending = false;

  /// The menu's whole picture is in its window, which scrolls it.
  bool _menuTall = false;

  bool _menuSendAgain = false;

  MonitorInfo? get _screen => _monitor;
}

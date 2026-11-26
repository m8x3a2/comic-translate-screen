/// The Screen Translator's brain: the ball, its menu, the buttons over the
/// frames, the area chooser and the frame sets, all in one place and without
/// widgets. Its windows are pictures shown by [ScreenNative]; the program
/// window is never changed (only shown or minimized), so nothing on the
/// screen ever flashes as an empty window.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Color, Offset;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart' show Icons;

import '../l10n/app_localizations.dart';
import 'overlay_painter.dart';
import 'screen_native.dart';
import 'screen_session.dart';
import 'surface_ui.dart';

/// Overlay ids of the menu and of the bar of several frames.
const menuOverlayId = ballOverlayId + 1;
const barOverlayId = ballOverlayId + 2;

/// Sizes, logical pixels.
const ballSize = 56.0;
const menuWidth = 300.0;
const barWidth = 560.0;
const chipWidth = 52.0;
const chipHeight = 24.0;

/// Clicks on the ball closer than this are a double click.
const doubleClickTime = Duration(milliseconds: 250);

/// What the controller needs from the program.
abstract interface class ScreenHost {
  AppLocalizations get l;
  ScreenToolSettings get settings;
  Future<void> change(ScreenToolSettings Function(ScreenToolSettings s) change);

  /// The name of translator [id] as the user knows it.
  String translatorName(String id);

  /// The translator of the program (for "as in the program").
  String get programTranslator;

  /// Whether the screen's translator may send text now (allowed "always").
  Future<bool> translatorApproved();

  /// The screen's reading and translating start again (another translator).
  void resetPipeline();

  ScreenSession newSession(void Function(ScreenSessionState state) onChange);

  /// The program window in front ([settings]: at the Screen Translator's
  /// settings).
  void openProgram({required bool settings});

  /// The user turned the Screen Translator off.
  void turnOff();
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

  // The chooser.
  var _choosing = false;
  var _chooseWatch = false;
  var _multi = false;
  var _drawn = <ScreenRect>[];
  var _barAtBottom = false;
  MonitorInfo? _chooserMonitor;
  PanelLayout? _bar;
  String? _barHovered;
  String? _barPressed;

  bool get choosing => _choosing;

  /// The bar's buttons now (tests).
  PanelLayout? get barLayout => _bar;

  // The buttons of the frames.
  final _chips = <int, bool>{};
  final _hiddenAreas = <int>{};
  int? _chipDown;
  Offset? _chipAt;
  Timer? _chipTimer;
  var _chipPeek = false;
  var _chipSwiped = false;

  // The outlines of a frame set.
  int? _outlined;
  var _outlineCount = 0;

  // The translator was changed from the menu (not to be asked about again).
  var _settingTranslator = false;

  AppLocalizations get _l => host.l;

  Future<void> start({bool showInShots = false}) async {
    try {
      final settings = host.settings;
      _monitor = await native.monitor();
      _session = host.newSession(_onSession);
      if (showInShots) await native.setExcludeFromCapture(false);
      await native.setActive(true);
      await native.setHotKeys(settings.hotKeys);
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

  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _ticker?.cancel();
    _peekTimer?.cancel();
    _clickTimer?.cancel();
    _chipTimer?.cancel();
    for (final s in _subs) {
      await s.cancel();
    }
    await _session?.dispose();
    await native.setHotKeys(false);
    await native.closeChooser();
    await native.watchOutside(null);
    await native.setEscape(false);
    await native.removeAllOverlays();
    await native.setActive(false);
  }

  void _onSession(ScreenSessionState s) {
    if (_disposed) return;
    _state = s;
    unawaited(_syncChips(s));
    unawaited(_paintBall());
    _repaintMenu();
    if (s.busy) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _repaintMenu());
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  /// Settings changed in the program window. Returns whether the program
  /// should ask about the new translator (it sends text off the device and
  /// was changed there, not from the menu).
  Future<bool> settingsChanged(ScreenToolSettings before, ScreenToolSettings now) async {
    _session?.settings = now;
    if (before.hotKeys != now.hotKeys) await native.setHotKeys(now.hotKeys);
    if (before.ballRight != now.ballRight || before.ballY != now.ballY) {
      _ballKey = null;
      await _paintBall();
    }
    _repaintMenu();
    if (before.translator == now.translator) return false;
    host.resetPipeline();
    if (_settingTranslator) return false;
    if (await host.translatorApproved()) {
      _error = null;
      await _paintBall();
      return false;
    }
    return true;
  }

  void onHotKey(int id) {
    switch (id) {
      case 1:
        unawaited(choose(watch: false));
      case 2:
        unawaited(choose(watch: true));
      case 3:
        unawaited(_session?.again());
      case 4:
        unawaited(_session?.clear());
      case 5:
        unawaited(choose(watch: false, multi: true));
      // Esc while the menu is open (frames being chosen: the chooser's own).
      case 10 when _menuOpen:
        unawaited(closeMenu());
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
    } else if (e.id >= chipOverlayBase && e.id < ballOverlayId) {
      _onChip(e.id - chipOverlayBase, e);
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
      math.max(m.work.y, m.work.bottom - size),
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
    final m = _monitor;
    if (m == null) return;
    await closeMenu();
    final at = await native.dragOverlay(ballOverlayId);
    _ballDown = null;
    final right = at.x + at.w / 2 > m.work.x + m.work.w / 2;
    final span = math.max(1, m.work.h - at.h);
    final y = ((at.y - m.work.y) / span).clamp(0.0, 1.0);
    await host.change((s) => s.copyWith(ballRight: right, ballY: y));
    _ballKey = null;
    await _paintBall();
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
    await native.setEscape(true);
  }

  Future<void> closeMenu() async {
    if (!_menuOpen) return;
    _menuOpen = false;
    _hovered = _pressed = null;
    await native.setOverlayShown(menuOverlayId, false);
    await native.watchOutside(null);
    await native.setEscape(false);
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
        final (w, h) = panelPixels(layout, m.scale);
        final ball = _ballRect();
        final gap = (6 * m.scale).round();
        final x = host.settings.ballRight ? ball.x - w - gap : ball.right + gap;
        final y = (ball.y + ball.h ~/ 2 - h ~/ 3).clamp(m.work.y, math.max(m.work.y, m.work.bottom - h));
        _menuRect = ScreenRect(x.clamp(m.work.x, math.max(m.work.x, m.work.right - w)), y.toInt(), w, h);
        final rgba = await paintPanel(
          layout,
          m.scale,
          hovered: _hovered,
          pressed: _pressed,
          idleHelp: _l.screenBallTips,
        );
        if (!_menuOpen || _disposed) return;
        await native.showOverlay(menuOverlayId, _menuRect!, rgba, interactive: true);
      } while (_menuDirty);
    } finally {
      _menuPainting = false;
    }
  }

  PanelLayout _buildMenu() {
    final l = _l;
    final s = _state;
    final tool = host.settings;
    final b = PanelBuilder(menuWidth)..title(l.screenTool, buttons: [('close', Icons.remove, l.screenCollapse)]);
    final status = _status();
    if (status != null) b.text(status.$1, error: status.$2, lines: 3);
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
    b.chips([
      PanelSpec(
        'look',
        tool.look == ScreenLook.plate ? l.screenLookPlate : l.screenLookInPlace,
        colour: tool.look == ScreenLook.plate ? const Color(0xFF202020) : const Color(0xFFF2E8D5),
        help: '${l.screenLookHelp} ${l.screenLookSwitch}',
      ),
      PanelSpec(
        'wholeFrame',
        l.screenWholeFrame,
        icon: Icons.crop_square,
        help: l.screenWholeFrameHelp,
        selected: tool.whole,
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
      PanelSpec(
        'translator',
        l.screenTranslator(_translatorLabel(tool.translator)),
        icon: Icons.translate,
        help: l.screenTranslatorSwitch,
      ),
    ]);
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

  /// The line under the menu's title: an error, what is being read, or how
  /// many frames there are.
  (String, bool)? _status() {
    final l = _l;
    if (_error != null) return (l.screenFailed(_error!), true);
    final s = _state;
    final reading = s.areas.where((a) => a.status == AreaStatus.reading).toList();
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
    if (failed != null) return (l.screenFailed(failed.error ?? ''), true);
    if (s.areas.isEmpty) return null;
    final frames = l.screenFramesCount(s.areas.length);
    return (s.watching ? '$frames · ${l.screenWatching}' : frames, false);
  }

  String _translatorLabel(String id) => id == ScreenToolSettings.sameTranslator
      ? l10nSame()
      : id == 'opus_mt'
      ? _l.screenOffline
      : host.translatorName(id);

  String l10nSame() => _l.screenTranslatorSame(host.translatorName(host.programTranslator));

  void _onMenu(WidgetEvent e) {
    final m = _monitor;
    final layout = _menu;
    if (m == null) return;
    final at = Offset(e.x / m.scale, e.y / m.scale);
    final item = layout?.hit(at);
    switch (e.event) {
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

  /// What a button of the menu does; those that start something close it.
  Future<void> _menuAction(String id) async {
    final session = _session;
    switch (id) {
      case 'close':
        await closeMenu();
      case 'whole':
        await closeMenu();
        await translateWholeScreen();
      case 'once':
        await choose(watch: false);
      case 'multi':
        await choose(watch: false, multi: true);
      case 'watch':
        await choose(watch: true);
      case 'again':
        await closeMenu();
        await session?.again();
      case 'clear':
        await session?.clear();
      case 'look':
        final look = host.settings.look == ScreenLook.plate ? ScreenLook.inPlace : ScreenLook.plate;
        await host.change((s) => s.copyWith(look: look));
        _session?.settings = host.settings;
      case 'wholeFrame':
        await host.change((s) => s.copyWith(whole: !s.whole));
      case 'original':
        await session?.showOriginal(!_state.originalShown);
      case 'pause':
        session?.setPaused(!_state.paused);
      case 'translator':
        await _nextTranslator();
      case 'remember':
        await _remember(session?.frames ?? const []);
      case 'program':
        await closeMenu();
        host.openProgram(settings: false);
      case 'settings':
        await closeMenu();
        host.openProgram(settings: true);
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
  Future<void> choose({required bool watch, bool multi = false}) async {
    if (_choosing || _session == null || _disposed) return;
    await closeMenu();
    await _hideOutlines();
    _choosing = true;
    _chooseWatch = watch;
    _multi = multi;
    _drawn = [];
    try {
      final hint = multi ? '' : '${watch ? _l.screenWatch : _l.screenOnce}: ${_l.screenChooseHint}';
      final bounds = await native.openChooser(multi: multi, hint: hint, bar: multi ? barOverlayId : null);
      _chooserMonitor = await native.monitor(x: bounds.x + bounds.w ~/ 2, y: bounds.y + bounds.h ~/ 2);
      if (multi) await _paintBar();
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
        _drawn = e.rects;
        unawaited(_paintBar());
      case 'done':
        unawaited(_finish(e.rects));
      case 'cancel':
        unawaited(_finish(const []));
    }
  }

  /// The frames drawn become frames of the screen and are read; [remember]:
  /// kept as a set too.
  Future<void> _finish(List<ScreenRect> rects, {bool remember = false}) async {
    if (!_choosing) return;
    _choosing = false;
    _bar = null;
    await native.removeOverlay(barOverlayId);
    final whole = host.settings.whole;
    final frames = [
      for (final r in rects)
        if (r.w >= 12 && r.h >= 8) ScreenFrame(r.x, r.y, r.w, r.h, watch: _chooseWatch, whole: whole),
    ];
    _drawn = [];
    if (frames.isEmpty) return;
    if (remember) await _remember(frames);
    await _addFrames(frames);
  }

  Future<void> _addFrames(List<ScreenFrame> frames) async {
    final session = _session;
    if (session == null) return;
    await Future.wait([
      for (final f in frames) session.addArea(ScreenRect(f.x, f.y, f.w, f.h), watch: f.watch, whole: f.whole),
    ]);
  }

  /// The bar over the chooser while several frames are drawn.
  Future<void> _paintBar() async {
    final m = _chooserMonitor;
    if (m == null || !_choosing || !_multi) return;
    final l = _l;
    final b = PanelBuilder(barWidth)
      ..text('${l.screenMultiHint}  ${l.screenFramesCount(_drawn.length)}', lines: 2)
      ..chips([
        PanelSpec('bar:once', l.screenOnce, selected: !_chooseWatch, help: l.screenOnceHelp),
        PanelSpec('bar:watch', l.screenWatch, selected: _chooseWatch, help: l.screenWatchHelp),
        PanelSpec(
          'bar:whole',
          l.screenWholeFrame,
          icon: Icons.crop_square,
          selected: host.settings.whole,
          help: l.screenWholeFrameHelp,
        ),
        PanelSpec('bar:go', l.screenTranslateNow, icon: Icons.check, enabled: _drawn.isNotEmpty),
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
    final layout = _bar = b.build();
    final (w, h) = panelPixels(layout, m.scale);
    final margin = (12 * m.scale).round();
    final x = m.bounds.x + (m.bounds.w - w) ~/ 2;
    final y = _barAtBottom ? m.bounds.bottom - h - margin * 4 : m.bounds.y + margin;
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
    }
    await _paintBar();
  }

  // ------------------------------------------------- the buttons of the frames

  /// The buttons over each frame: the eye hides or shows its translation, a
  /// press held shows the original while held, × or a swipe up removes it.
  Future<void> _syncChips(ScreenSessionState s) async {
    final m = _monitor;
    if (m == null) return;
    final ids = {for (final a in s.areas) a.id};
    for (final id in [..._chips.keys]) {
      if (ids.contains(id)) continue;
      _chips.remove(id);
      _hiddenAreas.remove(id);
      await native.removeOverlay(chipOverlayBase + id);
    }
    for (final a in s.areas) {
      final hidden = _hiddenAreas.contains(a.id);
      if (_chips[a.id] == hidden) continue;
      _chips[a.id] = hidden;
      final w = (chipWidth * m.scale).round(), h = (chipHeight * m.scale).round();
      final x = (a.rect.right - w).clamp(m.bounds.x, m.bounds.right - w);
      var y = a.rect.y - h - (2 * m.scale).round();
      if (y < m.bounds.y) y = a.rect.y + (2 * m.scale).round();
      final rgba = await paintChip(w, h, hidden: hidden);
      await native.showOverlay(chipOverlayBase + a.id, ScreenRect(x, y, w, h), rgba, interactive: true);
    }
  }

  void _onChip(int id, WidgetEvent e) {
    final scale = _monitor?.scale ?? 1;
    final at = Offset(e.x.toDouble(), e.y.toDouble());
    switch (e.event) {
      case 'down':
        _chipDown = id;
        _chipAt = at;
        _chipSwiped = false;
        _chipPeek = false;
        _chipTimer?.cancel();
        _chipTimer = Timer(const Duration(milliseconds: 350), () {
          if (_chipDown != id || _chipSwiped) return;
          _chipPeek = true;
          unawaited(native.setOverlayShown(id, false));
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
          unawaited(native.setOverlayShown(id, !_hiddenAreas.contains(id)));
          return;
        }
        if (at.dx < chipWidth * scale / 2) {
          final hide = !_hiddenAreas.contains(id);
          hide ? _hiddenAreas.add(id) : _hiddenAreas.remove(id);
          unawaited(native.setOverlayShown(id, !hide));
          unawaited(_syncChips(_state));
        } else {
          unawaited(_session?.remove(id));
        }
    }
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
    await _session?.addArea(m.bounds, watch: false);
  }
}

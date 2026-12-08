/// The areas of the screen being translated and what happens to them: read
/// once, or watched (read again when the picture changes and settles, or
/// only when asked), the translations shown over them (or in windows of
/// their own), the original shown on request, all cleared. When nothing can
/// be shown, the area tells why ([EmptyReason]). Native calls, reading and
/// painting come in, so tests run it with fakes.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:ct_core/ct_core.dart';

import 'frame_diff.dart';
import 'screen_native.dart';
import 'text_similarity.dart';

/// The ball's overlay id (`ballOverlayId` of overlay_painter.dart, which this
/// file does not import): its hiding and return are told in the log.
const screenBallId = 3000000;

/// What reading a picture of an area gave: the blocks with text read (in
/// the picture's coordinates), each with its translation (empty: none), and
/// how many blocks of text were found before reading.
class ScreenReading {
  const ScreenReading(
    this.blocks, {
    int? found,
    this.unchanged = 0,
    this.byFrame = false,
    this.onlyTranslation = false,
    this.error,
  }) : found = found ?? blocks.length;

  /// This frame of several read together failed alone (its picture could
  /// not be read): the others are shown, this one tells why.
  final Object? error;

  static const nothing = ScreenReading([], found: 0);

  final List<TextBlock> blocks;
  final int found;

  /// Blocks whose translation came back as their text (not shown).
  final int unchanged;

  /// The frame went whole to a model that sees pictures (nothing looked for
  /// text first): its one block does not tell that there is text.
  final bool byFrame;

  /// The model was asked for the translation alone: the text it read was
  /// not asked for.
  final bool onlyTranslation;

  /// Why nothing can be shown, if nothing can.
  EmptyReason get emptyReason {
    if (found == 0) return EmptyReason.noText;
    if (blocks.isEmpty) {
      if (!byFrame) return EmptyReason.unreadable;
      return onlyTranslation ? EmptyReason.modelNoTranslation : EmptyReason.modelNoText;
    }
    if (unchanged > 0) return EmptyReason.sameText;
    return onlyTranslation ? EmptyReason.modelNoTranslation : EmptyReason.untranslated;
  }
}

/// A request for several frames together ("Merge frames") failed as a
/// whole: each of them tells it, and can be read apart.
class ScreenPackFailed implements Exception {
  ScreenPackFailed(this.frames, this.cause);

  final int frames;
  final Object cause;

  @override
  String toString() => '$cause';
}

/// Reads and translates a picture of an area. [whole]: everything in the
/// picture is one text.
typedef ScreenReader = Future<ScreenReading> Function(RgbImage image, CancelToken cancel, bool whole);

/// Several pictures read and translated in one request (each with its
/// "whole"); the readings in the same order.
/// [cancel] stops the whole request (every frame of it closed); [each]
/// tells for each picture whether its frame was closed meanwhile: its picture
/// is then left out of what is read or translated, the others go on.
typedef ScreenPackReader = Future<List<ScreenReading>> Function(
  List<(RgbImage, bool)> pictures,
  CancelToken cancel, {
  List<CancelToken>? each,
});

/// Why readings wait before they begin.
enum ScreenWait {
  /// The background worker is taken by other work.
  worker,

  /// It is taken by the editor ("Translate all", a step).
  editor,
}

/// The overlay picture (premultiplied RGBA, [width] × [height]) of the
/// translated [blocks] as [settings] say; [area] is the screen under it,
/// [scale] the monitor's (physical pixels per logical one).
typedef OverlayPainter = Future<Uint8List> Function(
  List<TextBlock> blocks,
  int width,
  int height,
  ScreenToolSettings settings,
  RgbImage area,
  double scale,
);

enum AreaStatus { reading, shown, empty, failed }

/// Why nothing is shown over a frame (told over it and in the menu).
enum EmptyReason {
  /// The picture is of one colour: nothing there, or the program keeps its
  /// picture from being taken (protected video, a game in exclusive full
  /// screen).
  blank,

  /// The detector found no text in it.
  noText,

  /// Text was found but nothing could be read.
  unreadable,

  /// The frame went whole to the model, and it found no text in it (its
  /// answer was empty).
  modelNoText,

  /// "Translation only": the model gave no translation (the text it read was
  /// not asked for, so nothing tells whether it saw any).
  modelNoTranslation,

  /// Read, but the translator gave nothing back.
  untranslated,

  /// Read, but the translation is the text itself (a name, a number, or text
  /// already in the language translated to).
  sameText,
}

class ScreenArea {
  const ScreenArea({
    required this.id,
    required this.rect,
    required this.watch,
    this.whole = false,
    this.status = AreaStatus.reading,
    this.text = '',
    this.translation = '',
    this.error,
    this.reason,
    this.since,
    this.scale = 1,
    this.missing = 0,
    this.apart = false,
  });

  final int id;
  final ScreenRect rect;

  /// Read again whenever the picture changes (else once).
  final bool watch;

  /// One text for the whole frame.
  final bool whole;
  final AreaStatus status;

  /// What was read and its translation (for the panel's list).
  final String text;
  final String translation;
  final String? error;

  /// Why nothing is shown ([AreaStatus.empty]).
  final EmptyReason? reason;

  /// When the reading now going on began (the panel counts the seconds: a
  /// slow server must not look like a hang).
  final DateTime? since;

  /// Physical pixels per logical one on the monitor of the frame.
  final double scale;

  /// Blocks read but left without a translation while others got one (an
  /// answer of the model or translator that is not whole).
  final int missing;

  /// It failed in a request of several frames together: it may be read
  /// apart.
  final bool apart;

  ScreenArea copyWith({
    ScreenRect? rect,
    AreaStatus? status,
    String? text,
    String? translation,
    String? error,
    bool clearError = false,
    EmptyReason? reason,
    bool clearReason = false,
    DateTime? since,
    double? scale,
    int? missing,
    bool? apart,
  }) => ScreenArea(
    id: id,
    rect: rect ?? this.rect,
    watch: watch,
    whole: whole,
    status: status ?? this.status,
    text: text ?? this.text,
    translation: translation ?? this.translation,
    error: clearError ? null : error ?? this.error,
    reason: clearReason ? null : reason ?? this.reason,
    since: (status ?? this.status) == AreaStatus.reading ? since ?? this.since : null,
    scale: scale ?? this.scale,
    missing: missing ?? this.missing,
    apart: (status ?? this.status) == AreaStatus.failed && (apart ?? this.apart),
  );
}

class ScreenSessionState {
  const ScreenSessionState({this.areas = const [], this.originalShown = false, this.paused = false, this.wait});

  /// Readings wait for the background worker (and why); null: they do not.
  final ScreenWait? wait;

  final List<ScreenArea> areas;

  /// The translations are hidden ("Original").
  final bool originalShown;

  /// Watching is paused.
  final bool paused;

  bool get busy => areas.any((a) => a.status == AreaStatus.reading);
  bool get watching => areas.any((a) => a.watch);
}

/// Whether [shot] is of one colour (every channel within [tolerance]):
/// nothing to read there, or a picture the program does not give away.
bool isBlankShot(ScreenShot shot, {int tolerance = 6}) {
  final p = shot.bgra;
  final n = shot.width * shot.height;
  if (n == 0) return true;
  var bMin = p[0], bMax = p[0], gMin = p[1], gMax = p[1], rMin = p[2], rMax = p[2];
  for (var i = 0, o = 0; i < n; i++, o += 4) {
    final b = p[o], g = p[o + 1], r = p[o + 2];
    if (b < bMin) bMin = b;
    if (b > bMax) bMax = b;
    if (g < gMin) gMin = g;
    if (g > gMax) gMax = g;
    if (r < rMin) rMin = r;
    if (r > rMax) rMax = r;
    if (bMax - bMin > tolerance || gMax - gMin > tolerance || rMax - rMin > tolerance) return false;
  }
  return true;
}

class ScreenSession {
  ScreenSession({
    required this.native,
    required this.reader,
    required this.painter,
    required this._settings,
    required this.onChange,
    this.packReader,
    this.log,
    this.onTranslated,
    this.onError,
    this.onEmpty,
    this.describeError,
  });

  final ScreenNative native;
  final ScreenReader reader;

  /// Several frames in one request (null: each by itself).
  final ScreenPackReader? packReader;
  final OverlayPainter painter;
  final void Function(ScreenSessionState state) onChange;
  final EventLog? log;

  /// A new translation is shown over a frame (the history).
  final void Function(String text, String translation)? onTranslated;

  /// A reading failed with an unexpected error (the bug report).
  final void Function(Object error, StackTrace stack)? onError;

  /// Nothing could be shown over a frame: its picture and why (to look at it
  /// later).
  final void Function(ScreenShot shot, EmptyReason reason)? onEmpty;

  /// An error as the frame and the menu tell it (the program's language;
  /// else as it is).
  final String Function(Object error)? describeError;

  String _describe(Object e) => describeError?.call(e) ?? '$e';

  ScreenToolSettings _settings;
  ScreenToolSettings get settings => _settings;

  /// New settings: watched frames follow the new pace, the translations on
  /// the screen are drawn again when their look changed.
  set settings(ScreenToolSettings s) {
    final before = _settings;
    _settings = s;
    if (before.watchMs != s.watchMs || before.watchMode != s.watchMode) _restartTimers();
    if (before.lookKey != s.lookKey) unawaited(repaint());
  }

  var _state = const ScreenSessionState();
  ScreenSessionState get state => _state;

  var _nextId = 1;
  final _watch = <int, WatchState>{};
  final _timers = <int, Timer>{};

  /// Readings going on for each frame (a forced one may start while another
  /// goes on: "Again" after the settings changed).
  final _busy = <int, int>{};
  final _cancel = CancelToken();

  /// The number of the newest reading begun for each frame: only its answer
  /// is shown (an answer to an older request never replaces a newer one).
  final _started = <int, int>{};

  /// The settings of reading (engine, model, connection, language, way of
  /// translating) changed this many times; the translation over a frame was
  /// read with [_shownEpoch]. A reading after a change shows its result
  /// even when the text is the same.
  var _epoch = 0;
  final _shownEpoch = <int, int>{};

  bool _isBusy(int id) => (_busy[id] ?? 0) > 0;
  void _enter(int id) => _busy[id] = (_busy[id] ?? 0) + 1;
  void _leave(int id) {
    final n = (_busy[id] ?? 1) - 1;
    if (n > 0) {
      _busy[id] = n;
    } else {
      _busy.remove(id);
    }
  }

  int _begin(int id) => _started[id] = (_started[id] ?? 0) + 1;
  bool _latest(int id, int seq) => _started[id] == seq;

  /// The settings of reading changed: what is on the screen stays (no
  /// request is made by itself); the next reading ("Again", ⟳, a watched
  /// frame whose text changes) uses the new ones and shows its result.
  void readingChanged() {
    _epoch++;
    onChange(_state);
  }

  /// Translations on the screen were read with other settings than now.
  bool get outdated => _state.areas.any((a) => a.status == AreaStatus.shown && (_shownEpoch[a.id] ?? 0) != _epoch);

  /// The translated blocks shown over each frame and the picture they were
  /// read from: drawn again when the look changes.
  final _readings = <int, (List<TextBlock>, RgbImage)>{};

  /// Whether the overlay of each frame takes clicks.
  final _interactive = <int, bool>{};

  /// Whether every overlay stays out of screen pictures; if one does not
  /// (shown in screen pictures by the settings, or Windows could not keep
  /// it out), overlays are hidden while the screen is pictured.
  var _overlaysExcluded = true;

  /// Pictures being taken while the overlays are hidden: taken at once, they
  /// share one hiding, and the last to end shows the overlays again (one
  /// ending first showed them while another was being taken: our own
  /// translation in its picture, 2026-11-28).
  var _hiding = 0;
  Future<void>? _hidden;

  /// The part pictured while only our windows over it are hidden.
  ScreenRect? _hiddenFor;

  /// One of our windows (a translation, a window of translations, a notice)
  /// is in screen pictures: from now on they are hidden while one is taken.
  void noteExcluded(bool excluded) {
    if (!excluded) _overlaysExcluded = false;
  }

  /// Our windows are kept out of screen pictures again ("seen in screen
  /// pictures" turned off): nothing is hidden while one is taken, until a
  /// window tells it is not kept out ([noteExcluded]).
  void overlaysKeptOut() => _overlaysExcluded = true;

  /// The last one-time areas ("Again").
  var _lastOnce = <ScreenFrame>[];
  var _disposed = false;

  ScreenSessionState _with({List<ScreenArea>? areas, bool? originalShown, bool? paused}) => ScreenSessionState(
    areas: areas ?? _state.areas,
    originalShown: originalShown ?? _state.originalShown,
    paused: paused ?? _state.paused,
    wait: _state.wait,
  );

  /// Readings wait for the background worker ([wait]), or no longer (null):
  /// the frames being read tell it ("Waiting for the worker", "Waiting for
  /// the translation in the editor"), then read as usual.
  void waiting(ScreenWait? wait) {
    if (_disposed || _state.wait == wait) return;
    _set(
      ScreenSessionState(areas: _state.areas, originalShown: _state.originalShown, paused: _state.paused, wait: wait),
    );
  }

  /// A stop for each frame's readings: closing a frame stops its reading
  /// (waiting for the worker or under way), and its picture goes nowhere;
  /// the other frames of a request go on.
  final _frameCancel = <int, CancelToken>{};

  CancelToken _cancelOf(int id) {
    final token = _frameCancel[id];
    if (token != null && !token.isCancelled) return token;
    return _frameCancel[id] = CancelToken();
  }

  void _stop(int id) => _frameCancel.remove(id)?.cancel();

  /// One stop for frames read together: stopped when every one of them is.
  CancelToken _cancelOfAll(List<CancelToken> each) {
    final all = CancelToken();
    void check() {
      if (each.every((t) => t.isCancelled)) all.cancel();
    }

    for (final t in each) {
      t.onCancel(check);
    }
    return all;
  }

  void _set(ScreenSessionState s) {
    _state = s;
    if (!_disposed) onChange(s);
  }

  void _update(int id, ScreenArea Function(ScreenArea a) change) {
    _set(_with(areas: [for (final a in _state.areas) a.id == id ? change(a) : a]));
  }

  /// The translated blocks shown for frame [id] (its window shows them).
  List<TextBlock> blocksOf(int id) => _readings[id]?.$1 ?? const [];

  /// Adds an area at [rect]: read now, and when [watch], again whenever its
  /// picture changes.
  Future<void> addArea(ScreenRect rect, {required bool watch, bool whole = false}) =>
      addFrames([ScreenFrame(rect.x, rect.y, rect.w, rect.h, watch: watch, whole: whole)]);

  /// Adds [frames] and reads them; [together]: in one request.
  Future<void> addFrames(List<ScreenFrame> frames, {bool together = false}) async {
    final scaled = <(ScreenFrame, double)>[];
    for (final f in frames) {
      final rect = ScreenRect(f.x, f.y, f.w, f.h);
      if (!rect.isEmpty) scaled.add((f, await _scaleAt(rect)));
    }
    if (scaled.isEmpty) return;
    // The frames on the screen as they are now (other readings went on
    // while the monitors were asked).
    final ids = <int>[];
    final areas = [..._state.areas];
    for (final (f, scale) in scaled) {
      final area = ScreenArea(
        id: _nextId++,
        rect: ScreenRect(f.x, f.y, f.w, f.h),
        watch: f.watch,
        whole: f.whole,
        since: DateTime.now(),
        scale: scale,
      );
      if (!f.watch) _rememberOnce(null, f);
      areas.add(area);
      ids.add(area.id);
    }
    final wasOriginal = _state.originalShown;
    _set(_with(areas: areas, originalShown: false));
    // While a picture is taken they stay hidden: the last one shows them.
    if (wasOriginal && _hiding == 0) await native.setTranslationsVisible(true);
    for (final id in ids) {
      if (_area(id)?.watch ?? false) {
        _watch[id] = WatchState();
        _startTimer(id);
      }
    }
    await _readAll(ids, together: together);
  }

  Future<double> _scaleAt(ScreenRect rect) async {
    try {
      return (await native.monitor(x: rect.x + rect.w ~/ 2, y: rect.y + rect.h ~/ 2)).scale;
    } catch (_) {
      return 1;
    }
  }

  /// Keeps [frame] among the last one-time frames ("Again"), in place of
  /// [old] when given.
  void _rememberOnce(ScreenRect? old, ScreenFrame frame) {
    bool same(ScreenFrame f, int x, int y, int w, int h) => f.x == x && f.y == y && f.w == w && f.h == h;
    _lastOnce = [
      for (final f in _lastOnce)
        if (!same(f, frame.x, frame.y, frame.w, frame.h) && (old == null || !same(f, old.x, old.y, old.w, old.h))) f,
      frame,
    ];
  }

  /// Every frame read again now: the ones on the screen where they are
  /// (watched ones whatever their picture), and the last one-time frames
  /// that were taken away.
  Future<void> again() async {
    final present = [for (final a in _state.areas) a.id];
    bool shown(ScreenFrame f) => _state.areas.any((a) => !a.watch && a.rect == ScreenRect(f.x, f.y, f.w, f.h));
    final back = [
      for (final f in _lastOnce)
        if (!shown(f)) f,
    ];
    await Future.wait([
      if (present.isNotEmpty) _readAll(present, together: settings.oneRequest, force: true),
      if (back.isNotEmpty) addFrames(back, together: settings.oneRequest),
    ]);
  }

  /// Frame [id] read again now.
  Future<void> readNow(int id) => _readAll([id], together: false, force: true);

  /// The frames whose request of several together failed, read one by one.
  Future<void> readApart() => _readAll(
    [
      for (final a in _state.areas)
        if (a.status == AreaStatus.failed && a.apart) a.id,
    ],
    together: false,
    force: true,
  );

  /// The frames on the screen now (to remember them as a set).
  List<ScreenFrame> get frames => [
    for (final a in _state.areas) ScreenFrame(a.rect.x, a.rect.y, a.rect.w, a.rect.h, watch: a.watch, whole: a.whole),
  ];

  /// Frames of a set: the ones on the screen go, these are read now (in one
  /// request when the settings say so; else the worker takes them in turn).
  Future<void> showFrames(List<ScreenFrame> frames) async {
    await clear();
    await addFrames(frames, together: settings.oneRequest);
  }

  /// Whether "Again" has something to read.
  bool get canRepeat => _lastOnce.isNotEmpty || _state.areas.isNotEmpty;

  /// Frame [id] moved to [rect]: read there.
  Future<void> moveArea(int id, ScreenRect rect) async {
    final area = _area(id);
    if (area == null || rect.isEmpty || rect == area.rect) return;
    // An answer still coming for the old place is not shown there, and its
    // reading stops if it can.
    _begin(id);
    _stop(id);
    _readings.remove(id);
    _interactive.remove(id);
    await native.removeOverlay(id);
    final scale = await _scaleAt(rect);
    if (!area.watch) _rememberOnce(area.rect, ScreenFrame(rect.x, rect.y, rect.w, rect.h, whole: area.whole));
    _watch[id]?.done = null;
    _update(id, (a) => a.copyWith(rect: rect, scale: scale, text: '', translation: ''));
    await _readAll([id], together: false, force: true);
  }

  Future<void> remove(int id) async {
    _stop(id);
    _timers.remove(id)?.cancel();
    _watch.remove(id);
    _readings.remove(id);
    _shownEpoch.remove(id);
    _started.remove(id);
    _interactive.remove(id);
    await native.removeOverlay(id);
    _set(
      _with(
        areas: [
          for (final a in _state.areas)
            if (a.id != id) a,
        ],
      ),
    );
  }

  /// The one-time frames away (Esc), watched ones stay.
  Future<void> clearOnce() async {
    for (final a in [..._state.areas.where((a) => !a.watch)]) {
      await remove(a.id);
    }
  }

  /// Every area and translation away.
  Future<void> clear() async {
    for (final id in [..._frameCancel.keys]) {
      _stop(id);
    }
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    _watch.clear();
    _readings.clear();
    _started.clear();
    _shownEpoch.clear();
    _interactive.clear();
    // Only the frames' translations: the ball and other windows stay.
    for (final a in _state.areas) {
      await native.removeOverlay(a.id);
    }
    _set(_with(areas: const []));
  }

  /// Shows the original (hides the translations) or the translations again.
  Future<void> showOriginal(bool on) async {
    // While a picture is taken they stay hidden: the last one shows them.
    if (on || _hiding == 0) await native.setTranslationsVisible(!on);
    _set(_with(originalShown: on));
  }

  void setPaused(bool paused) => _set(_with(paused: paused));

  void _startTimer(int id) {
    if (settings.watchMode != ScreenWatchMode.auto || _disposed) return;
    _timers[id] = Timer.periodic(Duration(milliseconds: settings.watchMs), (_) => unawaited(_tick(id)));
  }

  void _restartTimers() {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    for (final a in _state.areas) {
      if (a.watch) _startTimer(a.id);
    }
  }

  /// [_picture] hid only the windows over its part ([ScreenNative.hideOverlaysIn]).
  bool _hidInArea = false;

  /// [_picture] hid all our windows ([ScreenNative.setOverlaysVisible] false).
  bool _hidAll = false;

  /// The ball was among them (told in the log, hidden and shown).
  bool _ballHidden = false;

  Future<ScreenShot> _picture(ScreenRect rect) async {
    if (_overlaysExcluded) return native.capture(rect);
    // Notices and windows are ours too, with no translation shown yet.
    _hiding++;
    try {
      // With the original shown too: the ball and the menu stay then (only
      // the translations are hidden), so they are hidden over the part.
      if (_hiding == 1) {
        // Only those over the part pictured (the ball elsewhere stays: no
        // blink), where the system can; else all of them.
        _hiddenFor = rect;
        _hidden = () async {
          final ids = await native.hideOverlaysIn(rect);
          if (ids != null) {
            _hidInArea = true;
            if (ids.contains(screenBallId)) {
              _ballHidden = true;
              log?.info('screen_ball_hidden', {'reason': 'picture', 'rect': rect.toMap()});
            }
            return;
          }
          _hiddenFor = null;
          _hidAll = true;
          await native.setOverlaysVisible(false);
        }();
      } else if (_hiddenFor != rect) {
        // Another part pictured meanwhile: all of them (unless they are
        // all hidden already).
        final before = _hidden;
        _hidden = () async {
          await before;
          if (_hiddenFor == null) return;
          _hiddenFor = null;
          _hidAll = true;
          await native.setOverlaysVisible(false);
        }();
      }
      await _hidden;
      return await native.capture(rect);
    } finally {
      _hiding--;
      if (_hiding == 0) {
        _hidden = null;
        _hiddenFor = null;
        final inArea = _hidInArea;
        final all = _hidAll;
        _hidInArea = false;
        _hidAll = false;
        if (!_disposed) {
          if (!_state.originalShown) {
            await native.setOverlaysVisible(true);
            // "Original" turned off while the part was pictured.
            await native.setTranslationsVisible(true);
          } else if (all) {
            // All were hidden: all back, then the translations hidden again
            // (on Android they never come: the hiding of translations is
            // kept apart).
            await native.setOverlaysVisible(true);
            await native.setTranslationsVisible(false);
          } else if (inArea) {
            // "Original" turned on while the part was pictured: the ball and
            // the menu come back, the translations stay hidden (they never
            // came back before: the ball was lost, 2026-12-04).
            await native.endHideOverlaysIn();
          }
          if (_ballHidden) {
            _ballHidden = false;
            log?.info('screen_ball_shown', {'reason': 'picture taken', 'original': _state.originalShown});
          }
        }
      }
    }
  }

  Future<void> _tick(int id) async {
    if (_disposed || _state.paused || _isBusy(id)) return;
    final area = _area(id);
    final watch = _watch[id];
    if (area == null || watch == null) return;
    var seq = _started[id] ?? 0;
    _enter(id);
    try {
      final shot = await _picture(area.rect);
      if (_area(id) == null || (_started[id] ?? 0) != seq) return;
      final thumb = thumbOf(shot.bgra, shot.width, shot.height);
      if (watch.next(thumb) == WatchStep.read) {
        seq = _begin(id);
        await _readShot(id, shot, thumb, seq: seq);
      }
    } catch (e, st) {
      if (_area(id) == null || (_started[id] ?? 0) != seq) return;
      log?.warn('screen_watch_failed', {'error': '$e'});
      _update(id, (a) => a.copyWith(status: AreaStatus.failed, error: _describe(e)));
      _failed(e, st);
    } finally {
      _leave(id);
    }
  }

  ScreenArea? _area(int id) {
    for (final a in _state.areas) {
      if (a.id == id) return a;
    }
    return null;
  }

  /// Frames [ids] read now; [together]: in one request; [force]: also those
  /// being read (their older answers are then left unshown), and the result
  /// is shown even when the text is the same as before.
  Future<void> _readAll(List<int> ids, {required bool together, bool force = false}) async {
    final todo = [
      for (final id in ids)
        if (_area(id) != null && (force || !_isBusy(id))) id,
    ];
    if (todo.isEmpty) return;
    final pack = packReader;
    if (!together || todo.length < 2 || pack == null) {
      await Future.wait([for (final id in todo) _read(id, force: force)]);
      return;
    }
    todo.forEach(_enter);
    final seqs = {for (final id in todo) id: _begin(id)};
    final sw = Stopwatch()..start();
    try {
      final before = {for (final id in todo) id: _area(id)!};
      final shots = <int, ScreenShot>{};
      for (final id in todo) {
        final area = _area(id);
        if (area == null || !_latest(id, seqs[id]!)) continue;
        _reading(id);
        try {
          shots[id] = await _picture(area.rect);
        } catch (e, st) {
          if (!_latest(id, seqs[id]!)) continue;
          _update(id, (a) => a.copyWith(status: AreaStatus.failed, error: _describe(e)));
          log?.warn('screen_capture_failed', {'frame': id, 'error': '$e'});
          _failed(e, st);
        }
      }
      final send = <int>[];
      for (final MapEntry(key: id, value: shot) in shots.entries) {
        if (!_latest(id, seqs[id]!)) continue;
        if (!isBlankShot(shot)) {
          send.add(id);
          continue;
        }
        _watch[id]?.read(thumbOf(shot.bgra, shot.width, shot.height));
        await _empty(id, EmptyReason.blank, '', shot, seqs[id]!);
      }
      send.removeWhere((id) => !_latest(id, seqs[id]!));
      if (send.isEmpty) return;
      final images = {for (final id in send) id: shots[id]!.toRgb()};
      final epoch = _epoch;
      final List<ScreenReading> readings;
      try {
        final each = [for (final id in send) _cancelOf(id)];
        readings = await pack(
          [for (final id in send) (images[id]!, before[id]!.whole)],
          _cancelOfAll(each),
          each: each,
        );
      } catch (e, st) {
        final latest = [
          for (final id in send)
            if (_latest(id, seqs[id]!)) id,
        ];
        // Each frame tells it, and "read apart" can try them one by one.
        final failed = e is CancelledException ? e : ScreenPackFailed(send.length, e);
        for (final id in latest) {
          _update(id, (a) => a.copyWith(status: AreaStatus.failed, error: _describe(failed), apart: true));
        }
        log?.warn('screen_read_failed', {
          'error': '$e',
          'frames': send.length,
          'superseded': send.length - latest.length,
        });
        if (latest.isNotEmpty) _failed(e, st);
        return;
      }
      for (final (i, id) in send.indexed) {
        if (!_latest(id, seqs[id]!)) continue;
        final shot = shots[id]!;
        _watch[id]?.read(thumbOf(shot.bgra, shot.width, shot.height));
        await _apply(
          id,
          shot,
          images[id]!,
          readings.elementAtOrNull(i) ?? ScreenReading.nothing,
          before: before[id]!,
          sw: sw,
          seq: seqs[id]!,
          epoch: epoch,
          force: force,
        );
      }
    } finally {
      todo.forEach(_leave);
    }
  }

  /// Frame [id] is being read from now.
  void _reading(int id) => _update(
    id,
    (a) => a.copyWith(status: AreaStatus.reading, clearError: true, clearReason: true, since: DateTime.now()),
  );

  Future<void> _read(int id, {bool force = false}) async {
    final area = _area(id);
    if (area == null || (!force && _isBusy(id))) return;
    final seq = _begin(id);
    _enter(id);
    try {
      _reading(id);
      final shot = await _picture(area.rect);
      await _readShot(id, shot, thumbOf(shot.bgra, shot.width, shot.height), before: area, seq: seq, force: force);
    } catch (e, st) {
      if (!_latest(id, seq)) return;
      _update(id, (a) => a.copyWith(status: AreaStatus.failed, error: _describe(e)));
      log?.warn('screen_read_failed', {'error': '$e'});
      _failed(e, st);
    } finally {
      _leave(id);
    }
  }

  /// [shot] of frame [id] read; [before]: the frame as it was before the
  /// reading began (else as it is now); [force]: see [_readAll].
  Future<void> _readShot(
    int id,
    ScreenShot shot,
    Thumb thumb, {
    required int seq,
    ScreenArea? before,
    bool force = false,
  }) async {
    final area = before ?? _area(id);
    if (area == null || _area(id) == null || !_latest(id, seq)) return;
    if (_area(id)!.status != AreaStatus.reading) _reading(id);
    final epoch = _epoch;
    final sw = Stopwatch()..start();
    if (isBlankShot(shot)) {
      _watch[id]?.read(thumb);
      await _empty(id, EmptyReason.blank, '', shot, seq);
      return;
    }
    final image = shot.toRgb();
    final ScreenReading reading;
    try {
      reading = await reader(image, _cancelOf(id), area.whole);
    } catch (e, st) {
      if (!_latest(id, seq)) {
        // A newer reading of the frame goes on: its answer counts.
        log?.info('screen_reading_superseded', {'frame': id, 'error': '$e'});
        return;
      }
      _update(id, (a) => a.copyWith(status: AreaStatus.failed, error: _describe(e)));
      log?.warn('screen_read_failed', {'error': '$e'});
      _failed(e, st);
      return;
    }
    if (_latest(id, seq)) _watch[id]?.read(thumb);
    await _apply(id, shot, image, reading, before: area, sw: sw, seq: seq, epoch: epoch, force: force);
  }

  /// What [reading] of frame [id] gave goes over it (or why nothing does);
  /// [seq]: which reading it was (an older one than the newest begun is
  /// left unshown).
  Future<void> _apply(
    int id,
    ScreenShot shot,
    RgbImage image,
    ScreenReading reading, {
    required ScreenArea before,
    required int seq,
    required int epoch,
    Stopwatch? sw,
    bool force = false,
  }) async {
    if (_disposed || _area(id) == null) return; // removed meanwhile
    if (!_latest(id, seq)) {
      log?.info('screen_reading_superseded', {'frame': id, 'seq': seq, 'newest': _started[id]});
      return;
    }
    // This frame alone failed in a request of several: it tells why, the
    // others are shown.
    if (reading.error case final error?) {
      _update(id, (a) => a.copyWith(status: AreaStatus.failed, error: _describe(error), apart: true));
      log?.warn('screen_read_failed', {'frame': id, 'error': '$error'});
      return;
    }
    final blocks = reading.blocks;
    final text = blocks.map((b) => b.text).join('\n');
    final translated = [
      for (final b in blocks)
        if (b.translation.trim().isNotEmpty) b,
    ];
    final translation = translated.map((b) => b.translation).join('\n');
    // Asked again, or read with other settings: the new result is shown.
    final fresh = force || (_shownEpoch[id] ?? 0) != epoch;
    if (!fresh && before.status == AreaStatus.shown && _readings.containsKey(id)) {
      // The same text read a little differently: the translation stays. Read
      // with "translation only" (no text, only "⋯"): the translations tell.
      final same = comparable(text).isEmpty
          ? translated.isNotEmpty && sameText(translation, before.translation)
          : sameText(text, before.text);
      if (same) {
        _update(id, (a) => a.copyWith(status: AreaStatus.shown));
        return;
      }
    }
    if (translated.isEmpty) {
      _shownEpoch[id] = epoch;
      await _empty(id, reading.emptyReason, text, shot, seq);
      return;
    }
    _readings[id] = (translated, image);
    _shownEpoch[id] = epoch;
    final missing = blocks.length - translated.length - reading.unchanged;
    _update(
      id,
      (a) => a.copyWith(
        status: AreaStatus.shown,
        text: text,
        translation: translation,
        clearReason: true,
        missing: missing > 0 ? missing : 0,
      ),
    );
    await _show(id);
    log?.info('screen_area_read', {'blocks': blocks.length, 'ms': sw?.elapsedMilliseconds ?? 0, 'watch': before.watch});
    onTranslated?.call(text, translation);
  }

  /// Nothing over frame [id], and why.
  Future<void> _empty(int id, EmptyReason reason, String text, ScreenShot shot, int seq) async {
    if (_disposed || !_latest(id, seq)) return;
    _readings.remove(id);
    _interactive.remove(id);
    await native.removeOverlay(id);
    if (_area(id) == null || !_latest(id, seq)) return;
    _update(id, (a) => a.copyWith(status: AreaStatus.empty, text: text, translation: '', reason: reason, missing: 0));
    log?.info('screen_area_empty', {'reason': reason.name, 'chars': text.length, 'w': shot.width, 'h': shot.height});
    onEmpty?.call(shot, reason);
  }

  /// The translation of frame [id] over it as the settings say (in a window
  /// instead: the controller shows that one).
  Future<void> _show(int id) async {
    final area = _area(id);
    final reading = _readings[id];
    if (area == null || reading == null) return;
    final appearance = settings;
    if (appearance.display == ScreenDisplay.window) {
      _interactive.remove(id);
      await native.removeOverlay(id);
      return;
    }
    // Held hidden by a press: the new reading waits (kept in [_readings])
    // until let go.
    if (_held.contains(id)) return _showFaint(id, area);
    final (blocks, image) = reading;
    // Held since (a press while it was being drawn): the faint picture stays,
    // and the letting go draws it anew.
    bool current() =>
        !_disposed &&
        identical(_readings[id], reading) &&
        settings.lookKey == appearance.lookKey &&
        !_held.contains(id);
    final rgba = await painter(blocks, image.width, image.height, appearance, image, area.scale);
    if (!current()) return;
    // "Anywhere on the screen" too: the translations take the press (the
    // controller makes it one anywhere), so they are drawn as opaque as set.
    final clickable = appearance.tapToClose;
    // A window takes clicks or lets them through from its start.
    if (_interactive.containsKey(id) && _interactive[id] != clickable) {
      await native.removeOverlay(id);
      if (!current()) return;
    }
    _interactive[id] = clickable;
    noteExcluded(await native.showOverlay(id, area.rect, rgba, interactive: clickable));
  }

  /// The translation of frame [id] hidden while a press is held on it
  /// ([on]), the original under it showing; back when let go. The window
  /// stays (nearly see-through), so the press goes on to its end.
  Future<void> peek(int id, bool on) async {
    if (!on) {
      _held.remove(id);
    } else {
      _held.add(id);
    }
    final area = _area(id);
    if (area == null || !_readings.containsKey(id) || area.rect.isEmpty) return;
    if (!on) return _show(id);
    await _showFaint(id, area);
  }

  /// The frames whose translation a press holds hidden ([peek]): a new
  /// reading meanwhile (a watched frame) is kept and shown once let go.
  final _held = <int>{};

  Future<void> _showFaint(int id, ScreenArea area) async {
    final faint = Uint8List(area.rect.w * area.rect.h * 4);
    // Alpha 1 of 255: not seen, but still a window that takes the press
    // (where nothing is drawn, a see-through window lets it through).
    for (var i = 3; i < faint.length; i += 4) {
      faint[i] = 1;
    }
    await native.showOverlay(id, area.rect, faint, interactive: _interactive[id] ?? true);
  }

  /// The translations on the screen drawn again (another look).
  Future<void> repaint() async {
    for (final a in [..._state.areas]) {
      if (_readings.containsKey(a.id)) await _show(a.id);
    }
  }

  void _failed(Object e, StackTrace st) {
    if (e is CancelledException || _disposed) return;
    onError?.call(e, st);
  }

  Future<void> dispose() async {
    _disposed = true;
    _cancel.cancel();
    for (final t in _frameCancel.values) {
      t.cancel();
    }
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    await native.removeAllOverlays();
    // Hidden ("Original", a picture being taken) when it ended: the next
    // session's translations must not start hidden.
    if (_state.originalShown || _hiding > 0) await native.setOverlaysVisible(true);
    if (_state.originalShown) await native.setTranslationsVisible(true);
  }
}

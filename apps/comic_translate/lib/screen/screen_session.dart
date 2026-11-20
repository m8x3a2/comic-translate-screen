/// The areas of the screen being translated and what happens to them: read
/// once, or watched (read again when the picture changes and settles), the
/// translations shown over them, the original shown on request, all cleared.
/// Native calls, reading and painting come in, so tests run it with fakes.
library;

import 'dart:async';
import 'dart:typed_data';

import 'package:ct_core/ct_core.dart';

import 'frame_diff.dart';
import 'screen_native.dart';
import 'text_similarity.dart';

/// Reads and translates a picture of an area: blocks with text and
/// translation, in the picture's coordinates.
/// [whole]: everything in the picture is one text.
typedef ScreenReader = Future<List<TextBlock>> Function(RgbImage image, CancelToken cancel, bool whole);

/// The overlay picture (premultiplied RGBA, [width] × [height]) of the
/// translated [blocks]; [area] is the screen under it.
typedef OverlayPainter = Future<Uint8List> Function(
  List<TextBlock> blocks,
  int width,
  int height,
  ScreenLook look,
  RgbImage area,
);

enum AreaStatus { reading, shown, empty, failed }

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
    this.since,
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

  /// When the reading now going on began (the panel counts the seconds: a
  /// slow server must not look like a hang).
  final DateTime? since;

  ScreenArea copyWith({
    AreaStatus? status,
    String? text,
    String? translation,
    String? error,
    bool clearError = false,
    DateTime? since,
  }) => ScreenArea(
    id: id,
    rect: rect,
    watch: watch,
    whole: whole,
    status: status ?? this.status,
    text: text ?? this.text,
    translation: translation ?? this.translation,
    error: clearError ? null : error ?? this.error,
    since: (status ?? this.status) == AreaStatus.reading ? since ?? this.since : null,
  );
}

class ScreenSessionState {
  const ScreenSessionState({this.areas = const [], this.originalShown = false, this.paused = false});

  final List<ScreenArea> areas;

  /// The translations are hidden ("Original").
  final bool originalShown;

  /// Watching is paused.
  final bool paused;

  bool get busy => areas.any((a) => a.status == AreaStatus.reading);
  bool get watching => areas.any((a) => a.watch);
}

class ScreenSession {
  ScreenSession({
    required this.native,
    required this.reader,
    required this.painter,
    required this.settings,
    required this.onChange,
    this.log,
    this.onTranslated,
  });

  final ScreenNative native;
  final ScreenReader reader;
  final OverlayPainter painter;
  ScreenToolSettings settings;
  final void Function(ScreenSessionState state) onChange;
  final EventLog? log;

  /// A new translation is shown over a frame (the history).
  final void Function(String text, String translation)? onTranslated;

  var _state = const ScreenSessionState();
  ScreenSessionState get state => _state;

  var _nextId = 1;
  final _watch = <int, WatchState>{};
  final _timers = <int, Timer>{};
  final _busy = <int>{};
  final _cancel = CancelToken();

  /// Whether every overlay stays out of screen pictures; if one does not,
  /// overlays are hidden while the screen is pictured.
  var _overlaysExcluded = true;

  /// The last one-time areas ("Again").
  var _lastOnce = <ScreenFrame>[];
  var _disposed = false;

  void _set(ScreenSessionState s) {
    _state = s;
    if (!_disposed) onChange(s);
  }

  void _update(int id, ScreenArea Function(ScreenArea a) change) {
    _set(
      ScreenSessionState(
        areas: [for (final a in _state.areas) a.id == id ? change(a) : a],
        originalShown: _state.originalShown,
        paused: _state.paused,
      ),
    );
  }

  /// Adds an area at [rect]: read now, and when [watch], again whenever its
  /// picture changes.
  Future<void> addArea(ScreenRect rect, {required bool watch, bool whole = false}) async {
    if (rect.isEmpty) return;
    final area = ScreenArea(id: _nextId++, rect: rect, watch: watch, whole: whole, since: DateTime.now());
    if (!watch) {
      final frame = ScreenFrame(rect.x, rect.y, rect.w, rect.h, whole: whole);
      _lastOnce = [..._lastOnce.where((f) => f.x != rect.x || f.y != rect.y || f.w != rect.w || f.h != rect.h), frame];
    }
    final wasOriginal = _state.originalShown;
    _set(ScreenSessionState(areas: [..._state.areas, area], originalShown: false, paused: _state.paused));
    if (wasOriginal) await native.setOverlaysVisible(true);
    if (watch) {
      _watch[area.id] = WatchState();
      _timers[area.id] = Timer.periodic(Duration(milliseconds: settings.watchMs), (_) => unawaited(_tick(area.id)));
    }
    await _read(area.id);
  }

  /// The one-time areas again, where they were.
  Future<void> again() async {
    final frames = _lastOnce;
    for (final a in [..._state.areas.where((a) => !a.watch)]) {
      await remove(a.id);
    }
    _lastOnce = [];
    await Future.wait([for (final f in frames) addArea(ScreenRect(f.x, f.y, f.w, f.h), watch: false, whole: f.whole)]);
  }

  /// The frames on the screen now (to remember them as a set).
  List<ScreenFrame> get frames => [
    for (final a in _state.areas) ScreenFrame(a.rect.x, a.rect.y, a.rect.w, a.rect.h, watch: a.watch, whole: a.whole),
  ];

  /// Frames of a set: the ones on the screen go, these are read now (all
  /// at once; the worker takes them in turn).
  Future<void> showFrames(List<ScreenFrame> frames) async {
    await clear();
    await Future.wait([
      for (final f in frames) addArea(ScreenRect(f.x, f.y, f.w, f.h), watch: f.watch, whole: f.whole),
    ]);
  }

  bool get canRepeat => _lastOnce.isNotEmpty;

  Future<void> remove(int id) async {
    _timers.remove(id)?.cancel();
    _watch.remove(id);
    await native.removeOverlay(id);
    _set(
      ScreenSessionState(
        areas: [
          for (final a in _state.areas)
            if (a.id != id) a,
        ],
        originalShown: _state.originalShown,
        paused: _state.paused,
      ),
    );
  }

  /// Every area and translation away.
  Future<void> clear() async {
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    _watch.clear();
    // Only the frames' translations: the ball and other windows stay.
    for (final a in _state.areas) {
      await native.removeOverlay(a.id);
    }
    _set(ScreenSessionState(paused: _state.paused));
  }

  /// Shows the original (hides the translations) or the translations again.
  Future<void> showOriginal(bool on) async {
    await native.setOverlaysVisible(!on);
    _set(ScreenSessionState(areas: _state.areas, originalShown: on, paused: _state.paused));
  }

  void setPaused(bool paused) =>
      _set(ScreenSessionState(areas: _state.areas, originalShown: _state.originalShown, paused: paused));

  Future<ScreenShot> _picture(ScreenRect rect) async {
    if (_overlaysExcluded || _state.originalShown || !_state.areas.any((a) => a.status == AreaStatus.shown)) {
      return native.capture(rect);
    }
    await native.setOverlaysVisible(false);
    try {
      return await native.capture(rect);
    } finally {
      await native.setOverlaysVisible(true);
    }
  }

  Future<void> _tick(int id) async {
    if (_disposed || _state.paused || _busy.contains(id)) return;
    final area = _area(id);
    final watch = _watch[id];
    if (area == null || watch == null) return;
    _busy.add(id);
    try {
      final shot = await _picture(area.rect);
      final thumb = thumbOf(shot.bgra, shot.width, shot.height);
      if (watch.next(thumb) == WatchStep.read) await _readShot(id, shot, thumb);
    } catch (e) {
      log?.warn('screen_watch_failed', {'error': '$e'});
    } finally {
      _busy.remove(id);
    }
  }

  ScreenArea? _area(int id) {
    for (final a in _state.areas) {
      if (a.id == id) return a;
    }
    return null;
  }

  Future<void> _read(int id) async {
    final area = _area(id);
    if (area == null || _busy.contains(id)) return;
    _busy.add(id);
    try {
      final shot = await _picture(area.rect);
      await _readShot(id, shot, thumbOf(shot.bgra, shot.width, shot.height));
    } catch (e) {
      _update(id, (a) => a.copyWith(status: AreaStatus.failed, error: '$e'));
      log?.warn('screen_read_failed', {'error': '$e'});
    } finally {
      _busy.remove(id);
    }
  }

  Future<void> _readShot(int id, ScreenShot shot, Thumb thumb) async {
    final area = _area(id);
    if (area == null) return;
    final shown = area.status == AreaStatus.shown;
    _update(id, (a) => a.copyWith(status: AreaStatus.reading, clearError: true, since: DateTime.now()));
    final sw = Stopwatch()..start();
    final image = shot.toRgb();
    late final List<TextBlock> blocks;
    try {
      blocks = await reader(image, _cancel, area.whole);
    } catch (e) {
      _update(id, (a) => a.copyWith(status: AreaStatus.failed, error: '$e'));
      rethrow;
    }
    _watch[id]?.read(thumb);
    if (_area(id) == null) return; // removed meanwhile
    final text = blocks.map((b) => b.text).join('\n');
    if (shown && sameText(text, area.text)) {
      // The same text read a little differently: the translation stays.
      _update(id, (a) => a.copyWith(status: AreaStatus.shown));
      return;
    }
    final translated = [
      for (final b in blocks)
        if (b.translation.trim().isNotEmpty) b,
    ];
    if (translated.isEmpty) {
      await native.removeOverlay(id);
      _update(id, (a) => a.copyWith(status: AreaStatus.empty, text: text, translation: ''));
      return;
    }
    final rgba = await painter(translated, shot.width, shot.height, settings.look, image);
    if (_area(id) == null) return;
    final excluded = await native.showOverlay(id, area.rect, rgba);
    if (!excluded) _overlaysExcluded = false;
    _update(
      id,
      (a) => a.copyWith(
        status: AreaStatus.shown,
        text: text,
        translation: translated.map((b) => b.translation).join('\n'),
      ),
    );
    log?.info('screen_area_read', {'blocks': blocks.length, 'ms': sw.elapsedMilliseconds, 'watch': area.watch});
    onTranslated?.call(text, translated.map((b) => b.translation).join('\n'));
  }

  Future<void> dispose() async {
    _disposed = true;
    _cancel.cancel();
    for (final t in _timers.values) {
      t.cancel();
    }
    _timers.clear();
    await native.removeAllOverlays();
  }
}

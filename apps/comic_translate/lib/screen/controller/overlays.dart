part of '../screen_controller.dart';

/// The outlines of frames being read, the notices over them, the windows of translations and Esc.
extension ScreenOverlays on ScreenController {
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
}

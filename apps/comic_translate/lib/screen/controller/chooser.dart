part of '../screen_controller.dart';

/// The area chooser: frames drawn (changed in "Advanced"), its bar, a frame changed or the area of "the whole screen" kept.
extension ScreenChooser on ScreenController {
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
}

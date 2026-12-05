part of '../screen_controller.dart';

/// The frame sets: remembered, shown as outlines, read again.
extension ScreenFrameSets on ScreenController {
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
}

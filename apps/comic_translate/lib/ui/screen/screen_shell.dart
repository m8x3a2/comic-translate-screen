/// The Screen Translator's face: the ball at the screen's edge, its panel of
/// buttons and the area chooser (the screen frozen, a frame drawn with the
/// mouse). The program window itself takes these shapes
/// ([ScreenNative.setShape]); the translations are other windows.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/gestures.dart' show kSecondaryMouseButton;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../screen/overlay_painter.dart';
import '../../screen/screen_mode.dart';
import '../../screen/screen_native.dart';
import '../../screen/screen_session.dart';
import '../../state/app_state.dart';
import '../common/plugin_strings.dart';

/// Ball and panel sizes, logical pixels.
const ballSize = 56.0;
const panelWidth = 270.0;
const panelHeight = 660.0;

enum _Face { ball, panel, choosing }

class ScreenShell extends ConsumerStatefulWidget {
  const ScreenShell({super.key});

  @override
  ConsumerState<ScreenShell> createState() => _ScreenShellState();
}

class _ScreenShellState extends ConsumerState<ScreenShell> {
  late final ScreenNative _native = ref.read(screenNativeProvider);
  ScreenSession? _session;
  StreamSubscription<int>? _keys;
  var _face = _Face.ball;
  MonitorInfo? _monitor;
  String? _error;
  var _sessionState = const ScreenSessionState();

  // The area chooser.
  ui.Image? _frozen;
  var _chooseWatch = false;
  Offset? _from;
  Offset? _to;
  Offset? _pointer;
  final _chooserFocus = FocusNode();

  /// Several frames are drawn before they are translated.
  var _multi = false;
  final _drawn = <Rect>[];

  /// The set whose frames are shown as outlines.
  int? _outlined;
  var _outlineCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_start()));
  }

  Future<void> _start() async {
    try {
      final settings = ref.read(settingsProvider).screenTool;
      _monitor = await _native.monitor();
      final pipeline = ref.read(screenPipelineProvider);
      _session = ScreenSession(
        native: _native,
        reader: pipeline.read,
        painter: (blocks, w, h, look, area) =>
            paintPlates(layoutPlates(blocks, w, h, measureWithSystemFont), w, h, look, area: area),
        settings: settings,
        onChange: (s) {
          if (mounted) setState(() => _sessionState = s);
        },
        log: ref.read(servicesProvider).appLog.child(stage: 'screen'),
      );
      // Checks and screen recordings: our windows in screen pictures too.
      if (settings.showInShots || Platform.environment['CTS_SCREEN_SHOW_IN_SHOTS'] == '1') {
        await _native.setExcludeFromCapture(false);
      }
      await _native.setHotKeys(settings.hotKeys);
      _keys = _native.hotKeys.listen(_hotKey);
      await _show(_Face.ball);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _hotKey(int id) {
    switch (id) {
      case 1:
        unawaited(_choose(watch: false));
      case 2:
        unawaited(_choose(watch: true));
      case 3:
        unawaited(_session?.again());
      case 4:
        unawaited(_session?.clear());
      case 5:
        unawaited(_choose(watch: false, multi: true));
      // Esc and Enter while choosing (the chooser may not have the keyboard).
      case 10 when _face == _Face.choosing:
        unawaited(_finish(const []));
      case 11 when _face == _Face.choosing && _multi:
        unawaited(_finish([..._drawn]));
    }
  }

  @override
  void dispose() {
    unawaited(_keys?.cancel());
    _chooserFocus.dispose();
    _frozen?.dispose();
    super.dispose();
  }

  /// The window's rectangle for the ball or the panel at the chosen edge.
  ScreenRect _rectFor(_Face face) {
    final m = _monitor!;
    final s = ref.read(settingsProvider).screenTool;
    final w = ((face == _Face.ball ? ballSize : panelWidth) * m.scale).round();
    final h = math.min(((face == _Face.ball ? ballSize : panelHeight) * m.scale).round(), m.work.h);
    final margin = (4 * m.scale).round();
    final x = s.ballRight ? m.work.right - w - margin : m.work.x + margin;
    final ballTop = m.work.y + (s.ballY * (m.work.h - ballSize * m.scale)).round();
    final y = ballTop.clamp(m.work.y, m.work.bottom - h);
    return ScreenRect(x, y, w, h);
  }

  Future<void> _show(_Face face) async {
    final m = _monitor;
    if (m == null) return;
    final radius = ((face == _Face.ball ? ballSize / 2 : 12) * m.scale).round();
    await _native.setShape(WindowShape.small, _rectFor(face), radius: radius);
    if (mounted) setState(() => _face = face);
  }

  /// The ball was dragged: stick to the nearest side, remember the height.
  Future<void> _drag() async {
    final m = _monitor;
    if (m == null) return;
    final at = await _native.drag();
    final right = at.x + at.w / 2 > m.work.x + m.work.w / 2;
    final span = math.max(1, m.work.h - at.h);
    final y = ((at.y - m.work.y) / span).clamp(0.0, 1.0);
    await ref
        .read(settingsProvider.notifier)
        .change((s) => s.screenTool = s.screenTool.copyWith(ballRight: right, ballY: y));
    await _show(_face == _Face.choosing ? _Face.ball : _face);
  }

  /// Freezes the monitor and lets the user draw a frame on it ([multi]:
  /// several, translated together).
  Future<void> _choose({required bool watch, bool multi = false}) async {
    if (_face == _Face.choosing || _session == null) return;
    try {
      _monitor = await _native.monitor();
      final m = _monitor!;
      await _hideOutlines();
      final shot = await _native.capture(m.bounds);
      final image = await _decode(shot);
      _frozen?.dispose();
      _frozen = image;
      _chooseWatch = watch;
      _multi = multi;
      _drawn.clear();
      _from = _to = null;
      await _native.setShape(WindowShape.cover, m.bounds);
      if (!mounted) return;
      setState(() => _face = _Face.choosing);
      _chooserFocus.requestFocus();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  Future<ui.Image> _decode(ScreenShot shot) {
    final done = Completer<ui.Image>();
    ui.decodeImageFromPixels(shot.bgra, shot.width, shot.height, ui.PixelFormat.bgra8888, done.complete);
    return done.future;
  }

  /// The mouse was released: one frame ends the choosing; with several, the
  /// frame is kept and more may follow.
  void _released() {
    final from = _from, to = _to;
    _from = _to = null;
    final r = from == null || to == null ? null : Rect.fromPoints(from, to);
    if (!_multi) {
      unawaited(_finish([?r]));
      return;
    }
    setState(() {
      if (r != null && r.width >= 8 && r.height >= 6) _drawn.add(r);
    });
  }

  /// The frames drawn (logical pixels of the monitor) become frames of the
  /// screen and are read; [remember]: kept as a set too.
  Future<void> _finish(List<Rect> drawn, {bool remember = false}) async {
    final m = _monitor;
    final scale = MediaQuery.devicePixelRatioOf(context);
    final whole = ref.read(settingsProvider).screenTool.whole;
    final frames = [
      if (m != null)
        for (final r in drawn)
          if (r.width * scale >= 12 && r.height * scale >= 8)
            ScreenFrame(
              m.bounds.x + (r.left * scale).round(),
              m.bounds.y + (r.top * scale).round(),
              (r.width * scale).round(),
              (r.height * scale).round(),
              watch: _chooseWatch,
              whole: whole,
            ),
    ];
    _drawn.clear();
    await _show(_Face.ball);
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

  /// [frames] kept as a new set ("Set 3").
  Future<void> _remember(List<ScreenFrame> frames) async {
    if (frames.isEmpty) return;
    final l = AppLocalizations.of(context);
    await ref.read(settingsProvider.notifier).change((s) {
      final sets = s.screenTool.sets;
      var n = sets.length + 1;
      while (sets.any((x) => x.name == l.screenSetName(n))) {
        n++;
      }
      s.screenTool = s.screenTool.copyWith(sets: [...sets, ScreenFrameSet(l.screenSetName(n), frames)]);
    });
  }

  /// The frames of set [i] read now (those on the screen go).
  Future<void> _translateSet(int i) async {
    final sets = ref.read(settingsProvider).screenTool.sets;
    if (i >= sets.length) return;
    await _hideOutlines();
    await _session?.showFrames(sets[i].frames);
  }

  Future<void> _deleteSet(int i) async {
    if (_outlined == i) await _hideOutlines();
    await ref.read(settingsProvider.notifier).change((s) {
      final sets = [...s.screenTool.sets]..removeAt(i);
      s.screenTool = s.screenTool.copyWith(sets: sets);
    });
  }

  /// Shows the frames of set [i] as outlines (again: hides them).
  Future<void> _toggleOutlines(int i) async {
    final again = _outlined == i;
    await _hideOutlines();
    if (again) return;
    final set = ref.read(settingsProvider).screenTool.sets.elementAtOrNull(i);
    if (set == null) return;
    for (final (k, f) in set.frames.indexed) {
      final rgba = await paintOutline(f.w, f.h, '${set.name} · ${k + 1}', watch: f.watch);
      await _native.showOverlay(outlineOverlayBase + k, ScreenRect(f.x, f.y, f.w, f.h), rgba);
    }
    if (mounted) {
      setState(() {
        _outlined = i;
        _outlineCount = set.frames.length;
      });
    }
  }

  Future<void> _hideOutlines() async {
    for (var k = 0; k < _outlineCount; k++) {
      await _native.removeOverlay(outlineOverlayBase + k);
    }
    _outlineCount = 0;
    if (mounted && _outlined != null) setState(() => _outlined = null);
  }

  Future<void> _whole() async {
    final m = await _native.monitor();
    _monitor = m;
    await _session?.addArea(m.bounds, watch: false);
  }

  Future<void> _back() async {
    await _session?.dispose();
    ref.read(screenPipelineProvider).dispose();
    await _native.setHotKeys(false);
    await _native.setShape(WindowShape.normal, const ScreenRect(0, 0, 0, 0));
    ref.read(screenModeProvider.notifier).set(false);
  }

  /// Back to the program, its settings open at the Screen Translator.
  Future<void> _openSettings() async {
    final requests = ref.read(screenRequestProvider.notifier);
    await _back();
    requests.ask(ScreenRequest.settings);
  }

  /// Another translator for the screen; one that sends text off the device
  /// must have been allowed "always" (the program asks when it starts).
  Future<void> _setTranslator(String id) async {
    final notifier = ref.read(settingsProvider.notifier);
    final before = ref.read(settingsProvider).screenTool.translator;
    await notifier.change((s) => s.screenTool = s.screenTool.copyWith(translator: id));
    if (!await ref.read(screenApprovedProvider)()) {
      await notifier.change((s) => s.screenTool = s.screenTool.copyWith(translator: before));
      if (mounted) setState(() => _error = AppLocalizations.of(context).screenNeedsApproval);
      return;
    }
    ref.read(screenPipelineProvider).reset();
    if (mounted) setState(() => _error = null);
  }

  Future<void> _setLook(ScreenLook look) async {
    await ref.read(settingsProvider.notifier).change((s) => s.screenTool = s.screenTool.copyWith(look: look));
    _session?.settings = ref.read(settingsProvider).screenTool;
  }

  @override
  Widget build(BuildContext context) => switch (_face) {
    _Face.ball => _ball(context),
    _Face.panel => _panel(context),
    _Face.choosing => _chooser(context),
  };

  Widget _ball(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = _sessionState;
    final ring = _error != null || s.areas.any((a) => a.status == AreaStatus.failed)
        ? scheme.error
        : s.busy
        ? Colors.lightBlueAccent
        : s.watching && !s.paused
        ? Colors.greenAccent
        : scheme.outline;
    return Material(
      color: Colors.transparent,
      child: Tooltip(
        message: AppLocalizations.of(context).screenTool,
        child: GestureDetector(
          onTap: () => unawaited(_show(_Face.panel)),
          onPanStart: (_) => unawaited(_drag()),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: scheme.primary,
              border: Border.all(color: ring, width: 4),
            ),
            alignment: Alignment.center,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(Icons.translate, color: scheme.onPrimary, size: 26),
                if (s.areas.isNotEmpty)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: Text(
                      '${s.areas.length}',
                      style: TextStyle(color: scheme.onPrimary, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final s = _sessionState;
    final settings = ref.watch(settingsProvider);
    final tool = settings.screenTool;
    Widget button(IconData icon, String label, String help, VoidCallback? onPressed, {bool selected = false}) =>
        Tooltip(
          message: help,
          child: selected
              ? FilledButton.icon(onPressed: onPressed, icon: Icon(icon, size: 18), label: Text(label))
              : FilledButton.tonalIcon(onPressed: onPressed, icon: Icon(icon, size: 18), label: Text(label)),
        );
    final small = theme.textTheme.bodySmall;
    return Material(
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 6, 6, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                GestureDetector(
                  onPanStart: (_) => unawaited(_drag()),
                  child: const Icon(Icons.drag_indicator, size: 18),
                ),
                const SizedBox(width: 4),
                Expanded(child: Text(l.screenTool, style: theme.textTheme.titleSmall)),
                IconButton(
                  tooltip: l.screenCollapse,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => unawaited(_show(_Face.ball)),
                  icon: const Icon(Icons.remove),
                ),
              ],
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(right: 4),
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      button(Icons.crop_free, l.screenOnce, l.screenOnceHelp, () => unawaited(_choose(watch: false))),
                      button(
                        Icons.visibility_outlined,
                        l.screenWatch,
                        l.screenWatchHelp,
                        () => unawaited(_choose(watch: true)),
                      ),
                      button(
                        Icons.dashboard_customize_outlined,
                        l.screenMulti,
                        l.screenMultiHelp,
                        () => unawaited(_choose(watch: false, multi: true)),
                      ),
                      button(Icons.fullscreen, l.screenWhole, l.screenWholeHelp, () => unawaited(_whole())),
                      button(
                        Icons.replay,
                        l.screenAgain,
                        l.screenAgainHelp,
                        _session?.canRepeat ?? false ? () => unawaited(_session!.again()) : null,
                      ),
                      button(
                        Icons.image_outlined,
                        l.screenOriginal,
                        l.screenOriginalHelp,
                        s.areas.isEmpty ? null : () => unawaited(_session!.showOriginal(!s.originalShown)),
                        selected: s.originalShown,
                      ),
                      if (s.watching)
                        button(
                          s.paused ? Icons.play_arrow : Icons.pause,
                          s.paused ? l.screenResume : l.screenPause,
                          s.paused ? l.screenResume : l.screenPause,
                          () => _session!.setPaused(!s.paused),
                          selected: s.paused,
                        ),
                      button(
                        Icons.clear_all,
                        l.screenClear,
                        l.screenClearHelp,
                        s.areas.isEmpty ? null : () => unawaited(_session!.clear()),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Tooltip(
                    message: l.screenWholeFrameHelp,
                    child: FilterChip(
                      label: Text(l.screenWholeFrame),
                      selected: tool.whole,
                      onSelected: (v) => unawaited(
                        ref
                            .read(settingsProvider.notifier)
                            .change((s) => s.screenTool = s.screenTool.copyWith(whole: v)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Tooltip(
                    message: l.screenLookHelp,
                    child: SegmentedButton<ScreenLook>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(value: ScreenLook.plate, label: Text(l.screenLookPlate)),
                        ButtonSegment(value: ScreenLook.inPlace, label: Text(l.screenLookInPlace)),
                      ],
                      selected: {tool.look},
                      onSelectionChanged: (v) => unawaited(_setLook(v.first)),
                    ),
                  ),
                  const SizedBox(height: 6),
                  DropdownButton<String>(
                    isExpanded: true,
                    isDense: true,
                    value: tool.translator,
                    style: small,
                    items: [
                      for (final (id, label) in [
                        (
                          ScreenToolSettings.sameTranslator,
                          l.screenTranslatorSame(_translatorName(context, settings.translator)),
                        ),
                        ('opus_mt', l.screenOffline),
                        if (!const {ScreenToolSettings.sameTranslator, 'opus_mt'}.contains(tool.translator))
                          (tool.translator, _translatorName(context, tool.translator)),
                      ])
                        DropdownMenuItem(
                          value: id,
                          child: Text(l.screenTranslator(label), maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) => v == null ? null : unawaited(_setTranslator(v)),
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(l.screenFailed(_error!), style: small?.copyWith(color: theme.colorScheme.error)),
                    ),
                  const Divider(),
                  if (s.areas.isEmpty)
                    Text(l.screenNoAreas, style: small)
                  else ...[
                    for (final (i, a) in s.areas.indexed)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          radius: 12,
                          child: a.status == AreaStatus.reading
                              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                              : Text('${i + 1}', style: const TextStyle(fontSize: 11)),
                        ),
                        title: Text(
                          switch (a.status) {
                            AreaStatus.reading => l.screenReading,
                            AreaStatus.empty => l.screenNothing,
                            AreaStatus.failed => l.screenFailed(a.error ?? ''),
                            AreaStatus.shown => a.translation,
                          },
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(a.watch ? l.screenWatching : l.screenOnce),
                        trailing: IconButton(
                          tooltip: l.screenRemoveArea,
                          visualDensity: VisualDensity.compact,
                          onPressed: () => unawaited(_session!.remove(a.id)),
                          icon: const Icon(Icons.close, size: 16),
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Tooltip(
                        message: l.screenRememberFramesHelp,
                        child: TextButton.icon(
                          onPressed: () => unawaited(_remember(_session?.frames ?? const [])),
                          icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                          label: Text(l.screenRememberFrames),
                        ),
                      ),
                    ),
                  ],
                  if (tool.sets.isNotEmpty) ...[
                    const Divider(),
                    Text(l.screenSets, style: theme.textTheme.labelLarge),
                    for (final (i, set) in tool.sets.indexed)
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${set.name} (${set.frames.length})',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          IconButton(
                            tooltip: l.screenSetTranslate,
                            visualDensity: VisualDensity.compact,
                            onPressed: () => unawaited(_translateSet(i)),
                            icon: const Icon(Icons.play_arrow, size: 18),
                          ),
                          IconButton(
                            tooltip: l.screenSetShow,
                            visualDensity: VisualDensity.compact,
                            isSelected: _outlined == i,
                            onPressed: () => unawaited(_toggleOutlines(i)),
                            icon: const Icon(Icons.highlight_alt, size: 18),
                          ),
                          IconButton(
                            tooltip: l.screenSetDelete,
                            visualDensity: VisualDensity.compact,
                            onPressed: () => unawaited(_deleteSet(i)),
                            icon: const Icon(Icons.delete_outline, size: 18),
                          ),
                        ],
                      ),
                  ],
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => unawaited(_openSettings()),
              icon: const Icon(Icons.settings_outlined, size: 18),
              label: Text(l.screenSettings),
            ),
            OutlinedButton.icon(
              onPressed: () => unawaited(_back()),
              icon: const Icon(Icons.open_in_new),
              label: Text(l.screenBack),
            ),
          ],
        ),
      ),
    );
  }

  String _translatorName(BuildContext context, String id) {
    final registry = ref.read(servicesProvider).registry;
    return registry.contains(id) ? pluginName(context, registry.info(id)) : id;
  }

  Widget _chooser(BuildContext context) {
    final l = AppLocalizations.of(context);
    final frozen = _frozen;
    final atBottom = (_pointer?.dy ?? double.infinity) < 110;
    final whole = ref.watch(settingsProvider.select((s) => s.screenTool.whole));
    return Material(
      type: MaterialType.transparency,
      child: KeyboardListener(
        focusNode: _chooserFocus,
        autofocus: true,
        onKeyEvent: (e) {
          if (e is! KeyDownEvent) return;
          if (e.logicalKey == LogicalKeyboardKey.escape) {
            unawaited(_finish(const []));
          } else if (_multi &&
              (e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter)) {
            unawaited(_finish([..._drawn]));
          }
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            Listener(
              onPointerDown: (e) {
                if (e.buttons == kSecondaryMouseButton) {
                  unawaited(_finish(const []));
                  return;
                }
                setState(() => _from = _to = e.localPosition);
              },
              onPointerMove: (e) => setState(() => _to = e.localPosition),
              onPointerHover: (e) => setState(() => _pointer = e.localPosition),
              onPointerUp: (_) => _released(),
              child: MouseRegion(
                cursor: SystemMouseCursors.precise,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (frozen != null) RawImage(image: frozen, fit: BoxFit.fill),
                    CustomPaint(painter: _ChooserPainter(_drawn, _from, _to)),
                  ],
                ),
              ),
            ),
            // A small hint or bar, out of the way: gone while a frame is
            // drawn, at the bottom when the mouse is near the top (the owner:
            // "the hint must not cover the text").
            if (_from == null)
              Align(
                alignment: atBottom ? Alignment.bottomCenter : Alignment.topCenter,
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: const Color(0xCC000000), borderRadius: BorderRadius.circular(6)),
                  child: !_multi
                      ? Text(
                          '${_chooseWatch ? l.screenWatch : l.screenOnce}: ${l.screenChooseHint}',
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        )
                      : Theme(
                          data: ThemeData.dark(useMaterial3: true),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${l.screenMultiHint}  ${l.screenFramesCount(_drawn.length)}',
                                style: const TextStyle(color: Colors.white, fontSize: 11),
                              ),
                              const SizedBox(width: 8),
                              SegmentedButton<bool>(
                                showSelectedIcon: false,
                                style: const ButtonStyle(visualDensity: VisualDensity.compact),
                                segments: [
                                  ButtonSegment(value: false, label: Text(l.screenOnce)),
                                  ButtonSegment(value: true, label: Text(l.screenWatch)),
                                ],
                                selected: {_chooseWatch},
                                onSelectionChanged: (v) => setState(() => _chooseWatch = v.first),
                              ),
                              const SizedBox(width: 6),
                              FilterChip(
                                visualDensity: VisualDensity.compact,
                                label: Text(l.screenWholeFrame),
                                selected: whole,
                                onSelected: (v) => unawaited(
                                  ref
                                      .read(settingsProvider.notifier)
                                      .change((s) => s.screenTool = s.screenTool.copyWith(whole: v)),
                                ),
                              ),
                              const SizedBox(width: 6),
                              FilledButton(
                                onPressed: _drawn.isEmpty ? null : () => unawaited(_finish([..._drawn])),
                                child: Text(l.screenTranslateNow),
                              ),
                              TextButton(
                                onPressed: _drawn.isEmpty
                                    ? null
                                    : () => unawaited(_finish([..._drawn], remember: true)),
                                child: Text(l.screenRemember),
                              ),
                              TextButton(
                                onPressed: () => unawaited(_finish(const [])),
                                child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The frozen screen dimmed; the frames drawn (numbered) and the one being
/// drawn clear, with a border.
class _ChooserPainter extends CustomPainter {
  _ChooserPainter(this.drawn, this.from, this.to);

  final List<Rect> drawn;
  final Offset? from;
  final Offset? to;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = const Color(0x66000000);
    final rects = [...drawn, if (from != null && to != null) Rect.fromPoints(from!, to!)];
    var holes = Path()..addRect(Offset.zero & size);
    for (final r in rects) {
      holes = Path.combine(PathOperation.difference, holes, Path()..addRect(r));
    }
    canvas.drawPath(holes, dim);
    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFF4FC3F7);
    for (final (i, r) in rects.indexed) {
      canvas.drawRect(r, border);
      if (i < drawn.length) {
        final tp = TextPainter(
          text: TextSpan(
            text: '${i + 1}',
            style: const TextStyle(color: Colors.white, fontSize: 12, backgroundColor: Color(0xFF0288D1)),
          ),
          textDirection: ui.TextDirection.ltr,
        )..layout();
        tp.paint(canvas, r.topLeft + const Offset(2, 2));
      }
    }
  }

  @override
  bool shouldRepaint(_ChooserPainter old) => true;
}

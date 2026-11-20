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
const panelHeight = 560.0;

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

  /// Freezes the monitor and lets the user draw a frame on it.
  Future<void> _choose({required bool watch}) async {
    if (_face == _Face.choosing || _session == null) return;
    try {
      _monitor = await _native.monitor();
      final m = _monitor!;
      final shot = await _native.capture(m.bounds);
      final image = await _decode(shot);
      _frozen?.dispose();
      _frozen = image;
      _chooseWatch = watch;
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

  Future<void> _chosen() async {
    final from = _from, to = _to, m = _monitor;
    await _show(_Face.ball);
    if (from == null || to == null || m == null || !mounted) return;
    final scale = MediaQuery.devicePixelRatioOf(context);
    final r = Rect.fromPoints(from, to);
    final rect = ScreenRect(
      m.bounds.x + (r.left * scale).round(),
      m.bounds.y + (r.top * scale).round(),
      (r.width * scale).round(),
      (r.height * scale).round(),
    );
    if (rect.w < 12 || rect.h < 8) return;
    await _session?.addArea(rect, watch: _chooseWatch);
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
    Widget button(IconData icon, String label, String help, VoidCallback? onPressed, {bool selected = false}) =>
        Tooltip(
          message: help,
          child: selected
              ? FilledButton.icon(onPressed: onPressed, icon: Icon(icon, size: 18), label: Text(label))
              : FilledButton.tonalIcon(onPressed: onPressed, icon: Icon(icon, size: 18), label: Text(label)),
        );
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
            const SizedBox(height: 4),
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
              message: l.screenLookHelp,
              child: SegmentedButton<ScreenLook>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: ScreenLook.plate, label: Text(l.screenLookPlate)),
                  ButtonSegment(value: ScreenLook.inPlace, label: Text(l.screenLookInPlace)),
                ],
                selected: {settings.screenTool.look},
                onSelectionChanged: (v) => unawaited(_setLook(v.first)),
              ),
            ),
            const SizedBox(height: 6),
            DropdownButton<String>(
              isExpanded: true,
              isDense: true,
              value: settings.screenTool.translator,
              style: theme.textTheme.bodySmall,
              items: [
                for (final (id, label) in [
                  (
                    ScreenToolSettings.sameTranslator,
                    l.screenTranslatorSame(_translatorName(context, settings.translator)),
                  ),
                  ('opus_mt', l.screenOffline),
                  if (!const {ScreenToolSettings.sameTranslator, 'opus_mt'}.contains(settings.screenTool.translator))
                    (settings.screenTool.translator, _translatorName(context, settings.screenTool.translator)),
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
                child: Text(
                  l.screenFailed(_error!),
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
                ),
              ),
            const Divider(),
            Expanded(
              child: s.areas.isEmpty
                  ? Text(l.screenNoAreas, style: theme.textTheme.bodySmall)
                  : ListView(
                      children: [
                        for (final (i, a) in s.areas.indexed)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              radius: 12,
                              child: a.status == AreaStatus.reading
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(strokeWidth: 2),
                                    )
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
    return Material(
      type: MaterialType.transparency,
      child: KeyboardListener(
        focusNode: _chooserFocus,
        autofocus: true,
        onKeyEvent: (e) {
          if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) {
            _from = _to = null;
            unawaited(_chosen());
          }
        },
        child: Listener(
          onPointerDown: (e) {
            if (e.buttons == kSecondaryMouseButton) {
              _from = _to = null;
              unawaited(_chosen());
              return;
            }
            setState(() => _from = _to = e.localPosition);
          },
          onPointerMove: (e) => setState(() => _to = e.localPosition),
          onPointerHover: (e) => setState(() => _pointer = e.localPosition),
          onPointerUp: (_) => unawaited(_chosen()),
          child: MouseRegion(
            cursor: SystemMouseCursors.precise,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (frozen != null) RawImage(image: frozen, fit: BoxFit.fill),
                CustomPaint(painter: _ChooserPainter(_from, _to)),
                // A small hint, out of the way: gone while a frame is drawn,
                // at the bottom when the mouse is near the top (the owner:
                // "the hint must not cover the text").
                if (_from == null)
                  Align(
                    alignment: (_pointer?.dy ?? double.infinity) < 90 ? Alignment.bottomCenter : Alignment.topCenter,
                    child: IgnorePointer(
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xAA000000),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '${_chooseWatch ? l.screenWatch : l.screenOnce}: ${l.screenChooseHint}',
                          style: const TextStyle(color: Colors.white, fontSize: 11),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The frozen screen dimmed, the chosen frame clear with a border.
class _ChooserPainter extends CustomPainter {
  _ChooserPainter(this.from, this.to);

  final Offset? from;
  final Offset? to;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Paint()..color = const Color(0x66000000);
    final all = Offset.zero & size;
    if (from == null || to == null) {
      canvas.drawRect(all, dim);
      return;
    }
    final r = Rect.fromPoints(from!, to!);
    canvas.drawPath(Path.combine(PathOperation.difference, Path()..addRect(all), Path()..addRect(r)), dim);
    canvas.drawRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xFF4FC3F7),
    );
  }

  @override
  bool shouldRepaint(_ChooserPainter old) => old.from != from || old.to != to;
}

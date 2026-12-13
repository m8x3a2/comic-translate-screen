/// The page viewer: tools, the single steps, zoom and pan around the page
/// canvas (original `image_viewer.py` and the manual-mode buttons of
/// `main_window/builders/workspace.py`).
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:ct_core/ct_core.dart' show PaintKind, PaintOp, maxPipetteTolerance, minPipetteTolerance;
import 'package:ct_providers/ct_providers.dart' show readsThroughChat, translatesThroughChat;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../state/batch.dart';
import '../../state/editor.dart';
import '../../state/steps.dart';
import '../../state/page_layout.dart';
import '../../state/pipette.dart';
import '../../state/shelf.dart';
import '../../state/worker_pool.dart';
import '../../state/workspace.dart';
import '../common/phone_layout.dart';
import '../common/content_kind_switch.dart';
import '../common/key_bindings.dart';
import '../common/labels.dart';
import '../common/panels.dart';
import '../common/plugin_strings.dart';
import '../common/translator_history_dialog.dart';
import '../settings/settings_place.dart';
import 'batch_dialogs.dart';
import 'desk_layer.dart';
import 'draw_options.dart';
import 'picture_options.dart';
import 'shelf_card.dart';
import 'fit_mask_action.dart';
import 'page_canvas.dart';
import 'reader_screen.dart';
import 'page_navigator.dart';
import 'shortcuts_dialog.dart';
import 'webtoon_strip.dart';

class PageViewer extends ConsumerStatefulWidget {
  const PageViewer({super.key});

  @override
  ConsumerState<PageViewer> createState() => _PageViewerState();
}

class _PageViewerState extends ConsumerState<PageViewer> {
  final _transform = TransformationController();
  final _strip = GlobalKey<WebtoonStripState>();
  Size? _imageSize;
  Size _viewport = Size.zero;

  /// The view is as the last fit made it (no zoom by the user since): when
  /// the room for the page changes (the keyboard came and went, a panel),
  /// the page is fitted again. 2026-12-07: the keyboard of a phone shrank the
  /// room to nothing for a moment, that counted as a first showing and the
  /// page was fitted into the tiny room left (4 %, the log's `fit_window`).
  bool _fitted = true;
  Timer? _refit;
  String? _shownPath;
  ImageStream? _stream;
  ImageStreamListener? _listener;

  /// The zoom when a gesture or a wheel turn began, and what began it: a
  /// change of the zoom is written to the log with its cause.
  double? _gestureZoom;
  String? _gestureKind;
  int _gesturePointers = 0;

  void _logZoom(String cause, double from, double to, [Map<String, Object?> more = const {}]) {
    if ((to - from).abs() < 1e-6) return;
    ref.read(servicesProvider).appLog.info('view_zoom', {
      'cause': cause,
      'from': double.parse(from.toStringAsFixed(4)),
      'to': double.parse(to.toStringAsFixed(4)),
      'tool': ref.read(editorProvider).tool.name,
      ...more,
    });
  }

  @override
  void dispose() {
    _refit?.cancel();
    _detach();
    _transform.dispose();
    super.dispose();
  }

  void _detach() {
    if (_listener != null) _stream?.removeListener(_listener!);
    _stream = null;
    _listener = null;
  }

  /// Reads the page size (to fit it into the window) when the page changes.
  void _watchImage(String path) {
    if (path == _shownPath) return;
    _shownPath = path;
    _detach();
    final stream = FileImage(File(path)).resolve(ImageConfiguration.empty);
    _listener = ImageStreamListener((info, _) {
      if (!mounted) return;
      setState(() => _imageSize = Size(info.image.width.toDouble(), info.image.height.toDouble()));
      WidgetsBinding.instance.addPostFrameCallback((_) => _fit('page'));
    }, onError: (_, _) {});
    _stream = stream..addListener(_listener!);
  }

  void _fit([String cause = 'button']) {
    if (!mounted) return;
    final before = _transform.value.entry(0, 0);
    if (ref.read(workspaceProvider).webtoon) return _strip.currentState?.fit();
    final size = _imageSize;
    if (size == null || _viewport.isEmpty || !mounted) return;
    final s = math.min(_viewport.width / size.width, _viewport.height / size.height) * 0.98;
    final dx = (_viewport.width - size.width * s) / 2, dy = (_viewport.height - size.height * s) / 2;
    _transform.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(s, s, 1, 1);
    _logZoom('fit_$cause', before, s);
    _fitted = true;
    setState(() {});
  }

  void _zoom(double factor) {
    final before = _transform.value.entry(0, 0);
    _logZoom('button', before, before * factor);
    _fitted = false;
    final c = _viewport.center(Offset.zero);
    _transform.value = Matrix4.identity()
      ..translateByDouble(c.dx, c.dy, 0, 1)
      ..scaleByDouble(factor, factor, 1, 1)
      ..translateByDouble(-c.dx, -c.dy, 0, 1)
      ..multiply(_transform.value);
    setState(() {});
  }

  /// Screen pixels per page pixel, in percent.
  double _percent(double dpr) => _transform.value.entry(0, 0) * dpr * 100;

  /// The view centred on page point [point], the zoom kept.
  void _centerOn(Offset point) {
    // A place chosen: kept when the room changes.
    _fitted = false;
    final s = _transform.value.entry(0, 0);
    _transform.value = Matrix4.identity()
      ..translateByDouble(_viewport.width / 2 - point.dx * s, _viewport.height / 2 - point.dy * s, 0, 1)
      ..scaleByDouble(s, s, 1, 1);
    setState(() {});
  }

  /// The mini view of the page, or of the webtoon strip (null until the
  /// page or the strip is measured).
  Widget? _navigator(WorkspaceState ws, Size viewport) {
    String picture(PageEntry p) => p.translatedPath ?? p.finalBasePath;
    if (ws.webtoon) {
      final strip = _strip.currentState, layout = strip?.layout;
      if (strip == null || layout == null || layout.rects.length != ws.pages.length) return null;
      return PageNavigator(
        pictures: [for (final (i, p) in ws.pages.indexed) (path: picture(p), rect: layout.rects[i])],
        scene: Size(layout.width, layout.height),
        transform: _transform,
        viewport: viewport,
        onJump: strip.centerOn,
        // The zoom buttons stay free below.
        maxHeight: math.max(120, viewport.height - 100),
      );
    }
    final size = _imageSize, page = ws.currentPage;
    if (size == null || page == null) return null;
    return PageNavigator(
      pictures: [(path: picture(page), rect: Offset.zero & size)],
      scene: size,
      transform: _transform,
      viewport: viewport,
      onJump: _centerOn,
      maxHeight: math.max(120, viewport.height * 0.6),
    );
  }

  /// One page pixel per screen pixel.
  void _actualSize() => _zoom(100 / _percent(MediaQuery.devicePixelRatioOf(context)));

  /// The view's buttons in the page's corner, as many as fit in [room]; the
  /// rest in a "more" menu. A phone held upright had the fold button pushed
  /// off the screen's left edge (the owner, 2026-12-09).
  Widget _viewBar(BuildContext context, WorkspaceState ws, bool showNavigator, double room) {
    final l = context.l10n;
    if (panelHidden(ref, Panels.zoom)) {
      // Folded: one button brings the bar back.
      return Card(
        child: IconButton(
          key: const ValueKey('zoom-bar-show'),
          tooltip: l.panelShow(l.panelZoom),
          onPressed: () => togglePanel(ref, Panels.zoom),
          icon: const Icon(Icons.zoom_in_map),
        ),
      );
    }
    final shelf = ref.watch(shelfProvider).length;
    final shelfOpen = ref.watch(shelfOpenProvider);
    final arrows = ws.pages.length > 1 && !panelHidden(ref, Panels.pageArrows);
    final settings = ref.read(settingsProvider.notifier);
    void navigator() => settings.change((s) => s.showNavigator = !s.showNavigator);
    void reader() => openReader(context, ref.read(workspaceProvider).current);
    void turn(int by) => ref.read(workspaceProvider.notifier).select(ws.current + by);
    final first = ws.current <= 0, last = ws.current >= ws.pages.length - 1;
    // Shown left to right; [keep] says which stay first when room is short.
    final items = <_BarItem>[
      _BarItem(
        keep: 0,
        button: IconButton(
          key: const ValueKey('zoom-bar-hide'),
          tooltip: l.panelHide(l.panelZoom),
          onPressed: () => togglePanel(ref, Panels.zoom),
          icon: const Icon(Icons.chevron_right),
        ),
      ),
      if (arrows) ...[
        _BarItem(
          keep: 3,
          button: IconButton(
            key: const ValueKey('page-back'),
            tooltip: l.keyPreviousPage,
            onPressed: first ? null : () => turn(-1),
            icon: const Icon(Icons.navigate_before),
          ),
          menu: (Icons.navigate_before, l.keyPreviousPage, null, first ? null : () => turn(-1)),
        ),
        _BarItem(
          keep: 3,
          button: IconButton(
            key: const ValueKey('page-next'),
            tooltip: l.keyNextPage,
            onPressed: last ? null : () => turn(1),
            icon: const Icon(Icons.navigate_next),
          ),
          menu: (Icons.navigate_next, l.keyNextPage, null, last ? null : () => turn(1)),
        ),
      ],
      _BarItem(
        keep: 9,
        button: IconButton(
          tooltip: l.shelfToggle('$shelf'),
          isSelected: shelfOpen,
          onPressed: () => ref.read(shelfOpenProvider.notifier).toggle(),
          icon: Badge(isLabelVisible: shelf > 0, label: Text('$shelf'), child: const Icon(Icons.inventory_2_outlined)),
        ),
        menu: (
          Icons.inventory_2_outlined,
          l.shelfShort('$shelf'),
          shelfOpen,
          () => ref.read(shelfOpenProvider.notifier).toggle(),
        ),
      ),
      _BarItem(
        keep: 8,
        button: IconButton(
          tooltip: l.navigatorToggle(KeyBindings.of(ref.read(settingsProvider)).labelOf(ShortcutAction.navigator)),
          isSelected: showNavigator,
          onPressed: navigator,
          icon: const Icon(Icons.picture_in_picture_outlined),
          selectedIcon: const Icon(Icons.picture_in_picture),
        ),
        menu: (Icons.picture_in_picture_outlined, l.navigatorShort, showNavigator, navigator),
      ),
      _BarItem(
        keep: 6,
        button: IconButton(
          key: const ValueKey('zoom-out'),
          tooltip: l.zoomOut,
          onPressed: () => _zoom(1 / 1.25),
          icon: const Icon(Icons.zoom_out),
        ),
        menu: (Icons.zoom_out, l.zoomOut, null, () => _zoom(1 / 1.25)),
      ),
      // The strip zooms and scrolls on its own: follow it.
      _BarItem(
        keep: 1,
        button: ListenableBuilder(
          listenable: _transform,
          builder: (context, _) => FittedBox(
            key: const ValueKey('zoom-level'),
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [Text('${_percent(MediaQuery.devicePixelRatioOf(context)).round()}%'), const _EnlargedBadge()],
            ),
          ),
        ),
      ),
      _BarItem(
        keep: 5,
        button: IconButton(
          key: const ValueKey('zoom-in'),
          tooltip: l.zoomIn,
          onPressed: () => _zoom(1.25),
          icon: const Icon(Icons.zoom_in),
        ),
        menu: (Icons.zoom_in, l.zoomIn, null, () => _zoom(1.25)),
      ),
      _BarItem(
        keep: 2,
        button: IconButton(
          key: const ValueKey('zoom-fit'),
          tooltip: l.zoomFit,
          onPressed: _fit,
          icon: const Icon(Icons.fit_screen_outlined),
        ),
        menu: (Icons.fit_screen_outlined, l.zoomFit, null, _fit),
      ),
      _BarItem(
        keep: 10,
        button: IconButton(tooltip: l.zoomActual, onPressed: _actualSize, icon: const Icon(Icons.crop_original)),
        menu: (Icons.crop_original, l.zoomActual, null, _actualSize),
      ),
      // The chapter on the whole screen, to read (the owner's wish,
      // 2026-12-07); here, by the view's own buttons, it fits a phone on
      // its side too.
      _BarItem(
        keep: 4,
        button: IconButton(
          key: const ValueKey('open-reader'),
          tooltip: l.readerOpen,
          onPressed: reader,
          icon: const Icon(Icons.chrome_reader_mode_outlined),
        ),
        menu: (Icons.chrome_reader_mode_outlined, l.readerShort, null, reader),
      ),
    ];
    final barWidth = room - 8;
    // Fit the six usual controls and the menu on narrow phones.
    final buttonWidth = (barWidth / 7).clamp(40.0, 48.0);
    final shown = fitBarItems(
      [for (final i in items) i.keep],
      barWidth,
      buttonWidth: buttonWidth,
      reserveMore: ws.pages.length > 1,
    );
    final more = [
      for (final (n, i) in items.indexed)
        if (!shown.contains(n) && i.menu != null) i.menu!,
    ];
    return Card(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (n, i) in items.indexed)
            if (shown.contains(n)) SizedBox(width: buttonWidth, height: 48, child: i.button),
          if (more.isNotEmpty || ws.pages.length > 1)
            MenuAnchor(
              menuChildren: [
                for (final (icon, label, on, action) in more)
                  MenuItemButton(
                    leadingIcon: Icon(icon),
                    trailingIcon: on == true ? const Icon(Icons.check) : null,
                    onPressed: action,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Text(label, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                if (ws.pages.length > 1)
                  MenuItemButton(
                    key: const ValueKey('page-arrows-toggle'),
                    leadingIcon: const Icon(Icons.swap_horiz),
                    trailingIcon: arrows ? const Icon(Icons.check) : null,
                    onPressed: () => togglePanel(ref, Panels.pageArrows),
                    child: Text(l.pageArrows),
                  ),
              ],
              builder: (context, menu, _) => SizedBox(
                width: buttonWidth,
                child: IconButton(
                  key: const ValueKey('zoom-bar-more'),
                  tooltip: l.phoneMore,
                  onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                  icon: const Icon(Icons.more_vert),
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ws = ref.watch(workspaceProvider);
    final page = ws.currentPage;
    if (page == null) return const SizedBox.shrink();
    ref.listen(workspaceProvider.select((s) => s.currentPage?.id), (_, _) {
      if (ref.read(workspaceProvider).webtoon) return;
      _shownPath = null;
      _imageSize = null;
    });
    // Back from the strip: the page fitted into the window again.
    ref.listen(workspaceProvider.select((s) => s.webtoon), (_, on) {
      if (on) return;
      _shownPath = null;
      _imageSize = null;
    });
    // A panel folded or opened, the settings panel among them: the page
    // fitted into the new room (after the next layout, which measures it).
    // A zoom of the user's own stays (the owner, 2026-12-09: the view buttons
    // folded brought the page back to its fitted size).
    void refit(Object? _, Object? _) {
      if (ref.read(workspaceProvider).webtoon || !_fitted) return;
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => WidgetsBinding.instance.addPostFrameCallback((_) => _fit('panels')),
      );
    }

    // The view buttons lie over the page: folding them changes no room.
    ref.listen(
      settingsProvider.select(
        (s) => (s.hiddenPanels.where((p) => p != Panels.zoom && p != Panels.pageArrows).toList()..sort()).join(','),
      ),
      refit,
    );
    ref.listen(settingsPanelProvider.select((s) => s != null), refit);
    if (!ws.webtoon) _watchImage(page.path);
    final editor = ref.watch(editorProvider);
    final steps = ref.watch(stepsProvider);
    final batchRunning = ref.watch(batchProvider) is BatchRunning;
    final stepHere = steps.running && steps.pageId == page.id;
    final readOnly = batchRunning || stepHere || page.status == PageStatus.running;
    bool readOnlyPage(PageEntry p) =>
        batchRunning || (steps.running && steps.pageId == p.id) || p.status == PageStatus.running;
    final theme = Theme.of(context);
    final showNavigator = ref.watch(settingsProvider.select((s) => s.showNavigator));
    return Column(
      children: [
        if (panelHidden(ref, Panels.tools, context))
          // A phone held upright folds the tools to give the page the room;
          // the view and undo stay at hand.
          isPhoneLayout(context) ? const _PhoneFoldedBar() : FoldedToolBar(label: l.panelTools)
        else ...[
          const _ToolBar(),
          _StepStrip(page: page),
        ],
        const Divider(height: 1),
        Expanded(
          child: ClipRect(
            child: ColoredBox(
              color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final viewport = constraints.biggest;
                  // No room (the keyboard, for a moment): nothing to fit into.
                  if (viewport != _viewport && !viewport.isEmpty) {
                    final first = _viewport.isEmpty;
                    _viewport = viewport;
                    if (first || _fitted) {
                      // Once the room stops changing (the keyboard slides).
                      _refit?.cancel();
                      _refit = Timer(first ? Duration.zero : const Duration(milliseconds: 200), () => _fit('window'));
                    }
                  }
                  final size = _imageSize;
                  return Stack(
                    children: [
                      if (ws.webtoon)
                        WebtoonStrip(key: _strip, transform: _transform, readOnly: readOnlyPage, pan: batchRunning)
                      else
                        InteractiveViewer(
                          transformationController: _transform,
                          constrained: false,
                          minScale: 0.02,
                          maxScale: 32,
                          panEnabled: editor.tool == EditorTool.pan || editor.preview || readOnly,
                          // No zoom in the middle of a stroke.
                          scaleEnabled: !ref.watch(strokeActiveProvider),
                          onInteractionStart: (d) {
                            _gestureZoom = _transform.value.entry(0, 0);
                            _gestureKind = d.kind?.name ?? 'wheel';
                            _gesturePointers = d.pointerCount;
                          },
                          onInteractionEnd: (_) {
                            final from = _gestureZoom;
                            _gestureZoom = null;
                            if (from != null && from != _transform.value.entry(0, 0)) _fitted = false;
                            if (from != null) {
                              _logZoom('gesture', from, _transform.value.entry(0, 0), {
                                'device': _gestureKind,
                                'pointers': _gesturePointers,
                              });
                            }
                          },
                          boundaryMargin: const EdgeInsets.all(double.infinity),
                          onInteractionUpdate: (_) => setState(() {}),
                          child: size == null
                              ? const SizedBox(width: 1, height: 1)
                              // The canvas sizes itself (no box around it: that would stop
                              // the presses past the page's edges).
                              : PageCanvas(
                                  key: ValueKey(page.id),
                                  page: page,
                                  size: size,
                                  transform: _transform,
                                  readOnly: readOnly,
                                ),
                        ),
                      // The desk beside the page: what was dragged past its edges.
                      if (!ws.webtoon && size != null)
                        Positioned.fill(
                          child: DeskLayer(transform: _transform, pageSize: size, readOnly: readOnly),
                        ),
                      if (showNavigator)
                        Positioned(
                          right: 12,
                          top: 12,
                          child: ListenableBuilder(
                            listenable: _transform,
                            builder: (context, _) => _navigator(ws, viewport) ?? const SizedBox.shrink(),
                          ),
                        ),
                      Positioned(
                        right: 12,
                        bottom: 12,
                        child: _viewBar(context, ws, showNavigator, viewport.width - 24),
                      ),
                      if (ref.watch(shelfOpenProvider))
                        Positioned(right: 12, bottom: 76, child: ShelfCard(readOnly: readOnly)),
                      if (page.status == PageStatus.running || stepHere)
                        Positioned(
                          left: 12,
                          top: 12,
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(strokeWidth: 2),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    stepHere && steps.stage == 'download'
                                        ? l.stageDownloading('${((steps.download ?? 0) * 100).round()}')
                                        : stageLabel(l, stepHere ? steps.stage : page.stage),
                                  ),
                                  const SizedBox(width: 4),
                                  if (stepHere)
                                    TextButton(
                                      onPressed: () => ref.read(stepsProvider.notifier).cancel(),
                                      child: Text(l.cancel),
                                    )
                                  else
                                    const SizedBox(width: 8, height: 40),
                                ],
                              ),
                            ),
                          ),
                        ),
                      // The selection of the drawing tool: what to do inside it.
                      if (ref.watch(selectionProvider)?.pageId == page.id && !editor.preview && !readOnly)
                        Positioned(
                          top: 12,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              child: _SelectionBar(pageId: page.id),
                            ),
                          ),
                        ),
                      if (editor.preview)
                        Positioned(
                          top: 12,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: ActionChip(
                              avatar: const Icon(Icons.visibility, size: 18),
                              label: Text(
                                l.previewOn(KeyBindings.of(ref.read(settingsProvider)).labelOf(ShortcutAction.preview)),
                              ),
                              onPressed: () => ref.read(editorProvider.notifier).togglePreview(),
                            ),
                          ),
                        ),
                      if (page.status == PageStatus.skipped && !stepHere)
                        Positioned(
                          left: 12,
                          right: 12,
                          top: 12,
                          child: Card(
                            color: theme.colorScheme.errorContainer,
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Text(
                                l.statusSkipped(reasonLabel(l, page.reason)),
                                style: TextStyle(color: theme.colorScheme.onErrorContainer),
                              ),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A button of the view's bar: [keep] orders which stay when the room is
/// short (0 first); [menu] is its line in the "more" menu (icon, label, on
/// for a switch, what it does), none for what has no place there.
class _BarItem {
  const _BarItem({required this.keep, required this.button, this.menu});

  final int keep;
  final Widget button;
  final (IconData, String, bool?, VoidCallback?)? menu;
}

/// Which buttons fit into [room] by priority, leaving a place for the menu.
@visibleForTesting
Set<int> fitBarItems(List<int> keep, double room, {double buttonWidth = 48, bool reserveMore = false}) {
  final capacity = ((room + 0.01) / buttonWidth).floor();
  final slots = capacity - (reserveMore || capacity < keep.length ? 1 : 0);
  final order = [for (var i = 0; i < keep.length; i++) i]..sort((a, b) => keep[a].compareTo(keep[b]));
  return order.take(math.max(1, slots)).toSet();
}

/// View, tools, brush size, undo and redo.
/// Pixels the "all boxes" menu adds or takes on each side (the original's
/// default).
const allBoxesStep = 3;

/// How much the current page is enlarged before its translation is drawn
/// (setting "Enlarge pages"), as export will do it; nothing at ×1.
class _EnlargedBadge extends ConsumerWidget {
  const _EnlargedBadge();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scale = ref.watch(pageLayoutProvider.select((layout) => layout?.scale ?? 1.0));
    if (scale <= 1.0) return const SizedBox.shrink();
    final factor = formatFactor(context, scale);
    return Tooltip(
      message: context.l10n.pageEnlarged(factor),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.zoom_out_map, size: 12),
          const SizedBox(width: 2),
          Text('×$factor', style: Theme.of(context).textTheme.labelSmall),
        ],
      ),
    );
  }
}

class _ToolBar extends ConsumerWidget {
  const _ToolBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final editor = ref.watch(editorProvider);
    final ws = ref.watch(workspaceProvider);
    final page = ws.currentPage;
    final notifier = ref.read(editorProvider.notifier);
    Widget tool(EditorTool t, IconData icon, String tip) => IconButton(
      tooltip: tip,
      isSelected: editor.tool == t,
      onPressed: () => notifier.setTool(t),
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: editor.tool == t ? Theme.of(context).colorScheme.secondaryContainer : null,
      ),
    );
    // Two rows: the views and the tools across the whole width; under them what
    // the current tool offers, then the page and history buttons. The options
    // of a tool never push a tool onto another row.
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SegmentedButton<ViewMode>(
                segments: [
                  ButtonSegment(value: ViewMode.original, label: Text(l.viewOriginal)),
                  ButtonSegment(value: ViewMode.result, label: Text(l.viewTranslated)),
                  ButtonSegment(value: ViewMode.mask, label: Text(l.viewMask), tooltip: l.viewMaskHelp),
                ],
                selected: {editor.view},
                onSelectionChanged: (s) => notifier.setView(s.first),
                showSelectedIcon: false,
              ),
              if (editor.view == ViewMode.mask)
                IconButton(
                  tooltip: l.maskOnly,
                  isSelected: editor.maskOnly,
                  onPressed: notifier.toggleMaskOnly,
                  icon: const Icon(Icons.contrast),
                  style: IconButton.styleFrom(
                    backgroundColor: editor.maskOnly ? Theme.of(context).colorScheme.secondaryContainer : null,
                  ),
                ),
              IconButton(
                tooltip: l.previewToggle(KeyBindings.of(ref.read(settingsProvider)).labelOf(ShortcutAction.preview)),
                isSelected: editor.preview,
                onPressed: page == null ? null : notifier.togglePreview,
                icon: const Icon(Icons.visibility_outlined),
                selectedIcon: const Icon(Icons.visibility),
                style: IconButton.styleFrom(
                  backgroundColor: editor.preview ? Theme.of(context).colorScheme.secondaryContainer : null,
                ),
              ),
              const SizedBox(width: 8),
              tool(EditorTool.pan, Icons.pan_tool_outlined, l.toolPan),
              tool(EditorTool.boxes, Icons.crop_free, l.toolBoxes),
              tool(EditorTool.text, Icons.text_fields_outlined, l.toolText),
              tool(EditorTool.brush, Icons.brush_outlined, l.toolBrush),
              tool(EditorTool.eraser, Icons.auto_fix_off_outlined, l.toolEraser),
              tool(EditorTool.fit, Icons.compress, l.toolFitMask),
              tool(EditorTool.pick, Icons.colorize_outlined, l.toolPipette),
              tool(EditorTool.draw, Icons.palette_outlined, l.toolDraw),
              tool(EditorTool.pictures, Icons.image_outlined, l.toolPictures),
            ],
          ),
          const SizedBox(height: 4),
          _wrapOnPhone(
            context,
            children: [
              _expandedOffPhone(
                context,
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (editor.tool == EditorTool.fit) ...[
                      Tooltip(
                        message: l.fitMargin,
                        child: SizedBox(
                          width: 120,
                          child: Slider(
                            value: editor.fitMargin.toDouble(),
                            max: maxFitMargin.toDouble(),
                            divisions: maxFitMargin,
                            onChanged: (v) => notifier.setFitMargin(v.round()),
                          ),
                        ),
                      ),
                      SizedBox(width: 44, child: Text('${editor.fitMargin} px')),
                      // One width for "all" and "picked": the tool bar must not wrap
                      // anew (the page would move under the mouse) while picking.
                      Tooltip(
                        message: l.fitButtonHelp,
                        child: SizedBox(
                          width: 190,
                          child: FilledButton.tonalIcon(
                            onPressed: page != null && page.hasMask && !ref.watch(stepsProvider).running
                                ? () => runFitMask(context, ref, editor.picksOf(page.id))
                                : null,
                            icon: const Icon(Icons.compress, size: 18),
                            label: Text(
                              editor.picksOf(page?.id).isEmpty
                                  ? l.fitAll
                                  : l.fitPicked(editor.picksOf(page?.id).length),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                    ],
                    if (editor.paints) ...[
                      Tooltip(
                        message: l.brushSize,
                        child: SizedBox(
                          width: 150,
                          child: Slider(
                            value: editor.brushSize,
                            min: minBrushSize,
                            max: maxBrushSize,
                            onChanged: notifier.setBrushSize,
                          ),
                        ),
                      ),
                      SizedBox(width: 44, child: Text('${editor.brushSize.round()} px')),
                      IconButton(
                        tooltip: l.clearMask,
                        onPressed: page != null && page.hasMask
                            ? () => ref.read(workspaceProvider.notifier).clearMask()
                            : null,
                        icon: const Icon(Icons.layers_clear_outlined),
                      ),
                    ],
                    if (editor.tool == EditorTool.pick) const _ColourMaskOptions(),
                    if (editor.tool == EditorTool.draw) const DrawOptions(),
                    if (editor.tool == EditorTool.pictures) const PictureOptions(),
                    if (editor.tool == EditorTool.boxes)
                      MenuAnchor(
                        menuChildren: [
                          MenuItemButton(
                            leadingIcon: const Icon(Icons.zoom_out_map),
                            onPressed: () => ref.read(workspaceProvider.notifier).growAllBlocks(allBoxesStep),
                            child: Text(l.boxesGrow('$allBoxesStep')),
                          ),
                          MenuItemButton(
                            leadingIcon: const Icon(Icons.zoom_in_map),
                            onPressed: () => ref.read(workspaceProvider.notifier).growAllBlocks(-allBoxesStep),
                            child: Text(l.boxesShrink('$allBoxesStep')),
                          ),
                          MenuItemButton(
                            leadingIcon: const Icon(Icons.delete_sweep_outlined),
                            onPressed: () => ref.read(workspaceProvider.notifier).deleteAllBlocks(),
                            child: Text(l.boxesDeleteAll),
                          ),
                        ],
                        builder: (context, controller, _) => TextButton.icon(
                          onPressed: page == null || page.blocks.isEmpty
                              ? null
                              : () => controller.isOpen ? controller.close() : controller.open(),
                          icon: const Icon(Icons.select_all),
                          label: Text(l.boxesAll),
                        ),
                      ),
                    if (editor.tool == EditorTool.pan)
                      FilterChip(
                        label: Text(l.showBoxes),
                        selected: editor.showBoxes,
                        onSelected: (_) => notifier.toggleBoxes(),
                      ),
                  ],
                ),
              ),
              ContentKindSwitch(compact: true, onSwitched: (_) => _offerFindAgain(context, ref)),
              const SizedBox(width: 4),

              // A phone: the strip as an icon, no keyboard shortcuts.
              if (isPhoneLayout(context))
                IconButton(
                  tooltip: '${l.webtoonMode}\n${l.webtoonModeHelp}',
                  isSelected: ws.webtoon,
                  onPressed: () => ref.read(workspaceProvider.notifier).setWebtoon(!ws.webtoon),
                  icon: const Icon(Icons.view_day_outlined),
                )
              else ...[
                Tooltip(
                  message: l.webtoonModeHelp,
                  child: FilterChip(
                    avatar: const Icon(Icons.view_day_outlined, size: 18),
                    label: Text(l.webtoonMode),
                    selected: ws.webtoon,
                    showCheckmark: false,
                    onSelected: (on) => ref.read(workspaceProvider.notifier).setWebtoon(on),
                  ),
                ),
                IconButton(
                  tooltip: l.shortcutsTooltip,
                  onPressed: () => showShortcuts(context),
                  icon: const Icon(Icons.keyboard_outlined),
                ),
              ],
              IconButton(
                tooltip: keyless(l.undo),
                onPressed: ws.canUndo ? () => ref.read(workspaceProvider.notifier).undo() : null,
                icon: const Icon(Icons.undo),
              ),
              IconButton(
                tooltip: keyless(l.redo),
                onPressed: ws.canRedo ? () => ref.read(workspaceProvider.notifier).redo() : null,
                icon: const Icon(Icons.redo),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A phone held upright: the tool bar's second row wraps (the options of a
/// tool, the content, the strip, undo and redo) instead of squeezing the
/// options; elsewhere one row with the options filling it.
Widget _wrapOnPhone(BuildContext context, {required List<Widget> children}) => isPhoneLayout(context)
    ? Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: children)
    : Row(children: children);

Widget _expandedOffPhone(BuildContext context, Widget child) => isPhoneLayout(context) ? child : Expanded(child: child);

/// The tools folded on a phone held upright: unfold them, the view
/// (original, translation, mask), the preview, undo and redo.
class _PhoneFoldedBar extends ConsumerWidget {
  const _PhoneFoldedBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final editor = ref.watch(editorProvider);
    final ws = ref.watch(workspaceProvider);
    final notifier = ref.read(editorProvider.notifier);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          PanelToggle(Panels.tools, label: l.panelTools),
          Expanded(
            // Made a little smaller when the phone is narrow, never cut.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: SegmentedButton<ViewMode>(
                segments: [
                  ButtonSegment(value: ViewMode.original, label: Text(l.viewOriginal)),
                  ButtonSegment(value: ViewMode.result, label: Text(l.viewTranslated)),
                  ButtonSegment(value: ViewMode.mask, label: Text(l.viewMask)),
                ],
                selected: {editor.view},
                onSelectionChanged: (s) => notifier.setView(s.first),
                showSelectedIcon: false,
                style: const ButtonStyle(visualDensity: VisualDensity.compact),
              ),
            ),
          ),
          IconButton(
            tooltip: keyless(l.undo),
            onPressed: ws.canUndo ? () => ref.read(workspaceProvider.notifier).undo() : null,
            icon: const Icon(Icons.undo),
          ),
          IconButton(
            tooltip: keyless(l.redo),
            onPressed: ws.canRedo ? () => ref.read(workspaceProvider.notifier).redo() : null,
            icon: const Icon(Icons.redo),
          ),
        ],
      ),
    );
  }
}

enum _ColourMode { auto, pick, off }

/// "By colour: Auto / Pipette / Off" for the mask tools; with the pipette,
/// the picked colours, the tolerance and where it looks.
class _ColourMaskOptions extends ConsumerWidget {
  const _ColourMaskOptions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final editor = ref.watch(editorProvider);
    final auto = ref.watch(settingsProvider.select((s) => s.colourLetters));
    final picking = editor.tool == EditorTool.pick;
    final mode = picking ? _ColourMode.pick : (auto ? _ColourMode.auto : _ColourMode.off);
    final children = <Widget>[
      SegmentedButton<_ColourMode>(
        style: const ButtonStyle(visualDensity: VisualDensity.compact),
        segments: [
          ButtonSegment(value: _ColourMode.auto, label: Text(l.colourAuto), tooltip: l.colourModeHelp),
          ButtonSegment(value: _ColourMode.pick, label: Text(l.colourPick), tooltip: l.colourModeHelp),
          ButtonSegment(value: _ColourMode.off, label: Text(l.colourOff), tooltip: l.colourModeHelp),
        ],
        selected: {mode},
        showSelectedIcon: false,
        onSelectionChanged: (s) {
          final chosen = s.first;
          if (chosen == _ColourMode.pick) {
            ref.read(editorProvider.notifier).setTool(EditorTool.pick);
            return;
          }
          ref.read(settingsProvider.notifier).change((s) => s.colourLetters = chosen == _ColourMode.auto);
          if (picking) ref.read(editorProvider.notifier).setTool(EditorTool.brush);
        },
      ),
    ];
    if (picking) {
      final pipette = ref.watch(pipetteProvider);
      final ws = ref.watch(workspaceProvider);
      final page = ws.currentPage;
      final colours = pipette.coloursOf(page);
      final selected = ws.blockSelection;
      final boxes = selected.isEmpty
          ? l.pipetteWhereAll
          : selected.length == 1
          ? l.pipetteWhereBlock(selected.single + 1)
          : l.pipetteWhereBlocks(selected.map((i) => i + 1).join(', '));
      final where = page == null || page.blocks.isEmpty || pipette.scope == PipetteScope.page
          ? l.pipetteWherePage
          : pipette.scope == PipetteScope.letters
          ? l.pipetteWhereLetters(boxes)
          : l.pipetteWhereEverything(boxes);
      String hex((int, int, int) c) => '#${[c.$1, c.$2, c.$3].map((v) => v.toRadixString(16).padLeft(2, '0')).join()}';
      final swatches = <Widget>[
        if (colours.isEmpty) Text(l.pipetteHint, style: Theme.of(context).textTheme.bodySmall),
        for (final c in colours)
          Tooltip(
            message: l.pipetteColour(hex(c)),
            child: InkResponse(
              onTap: () => ref.read(pipetteProvider.notifier).remove(c),
              radius: 16,
              child: Container(
                width: 24,
                height: 24,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                decoration: BoxDecoration(
                  color: Color.fromARGB(255, c.$1, c.$2, c.$3),
                  shape: BoxShape.circle,
                  border: Border.all(color: Theme.of(context).colorScheme.outline, width: 1.5),
                ),
                child: const Icon(Icons.close, size: 14, color: Colors.white, shadows: [Shadow(blurRadius: 2)]),
              ),
            ),
          ),
      ];
      // The picked colours have a row of their own, as high with none as with
      // some: picking must not move the page under the mouse.
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 4,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ...children,
              Tooltip(
                message: l.pipetteTolerance,
                child: SizedBox(
                  width: 120,
                  child: Slider(
                    value: pipette.tolerance,
                    min: minPipetteTolerance,
                    max: maxPipetteTolerance,
                    onChanged: ref.read(pipetteProvider.notifier).setTolerance,
                  ),
                ),
              ),
              SizedBox(
                width: 24,
                child: pipette.busy
                    ? const Padding(
                        padding: EdgeInsets.only(left: 6),
                        child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                      )
                    : null,
              ),
            ],
          ),
          SizedBox(
            height: 30,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  // The margin sits here, not on the line above: there it
                  // would wrap the tool bar onto one more line.
                  Tooltip(
                    message: l.fitMargin,
                    child: Row(
                      children: [
                        const Icon(Icons.open_in_full, size: 16),
                        SizedBox(
                          width: 100,
                          child: Slider(
                            value: pipette.margin.toDouble(),
                            max: maxPipetteMargin.toDouble(),
                            divisions: maxPipetteMargin,
                            onChanged: (v) => ref.read(pipetteProvider.notifier).setMargin(v.round()),
                          ),
                        ),
                        SizedBox(width: 44, child: Text('${pipette.margin} px')),
                      ],
                    ),
                  ),
                  PopupMenuButton<PipetteScope>(
                    tooltip: l.pipetteScopeHelp,
                    initialValue: pipette.scope,
                    onSelected: ref.read(pipetteProvider.notifier).setScope,
                    itemBuilder: (_) => [
                      for (final (scope, label) in [
                        (PipetteScope.letters, l.pipetteScopeLetters),
                        (PipetteScope.boxes, l.pipetteScopeBoxes),
                        (PipetteScope.page, l.pipetteScopePage),
                      ])
                        PopupMenuItem(value: scope, child: Text(label)),
                    ],
                    child: Padding(
                      padding: const EdgeInsets.only(left: 4, right: 6),
                      child: Row(
                        children: [
                          Text(where, style: Theme.of(context).textTheme.bodySmall),
                          const Icon(Icons.arrow_drop_down, size: 18),
                        ],
                      ),
                    ),
                  ),
                  ...swatches,
                ],
              ),
            ),
          ),
        ],
      );
    }
    return Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: children);
  }
}

String selectedEngineLabel(BuildContext context, WidgetRef ref, {required bool reader}) {
  final l = context.l10n;
  final settings = ref.watch(settingsProvider);
  if (reader ? readsThroughChat(settings) : translatesThroughChat(settings)) return l.modelViaChat;
  final registry = ref.watch(servicesProvider).registry;
  final id = reader ? settings.ocr : settings.translator;
  if (!registry.contains(id)) return id;
  final info = registry.info(id);
  final model = settings.pluginValues(id)['model'];
  final name = pluginName(context, info);
  if (model is String && model.trim().isNotEmpty) return '${model.trim()} · $name';
  return info.field('model') == null ? name : '$name · ${l.modelNotSelected}';
}

/// The steps of the manual mode, in order.
class _StepStrip extends ConsumerWidget {
  const _StepStrip({required this.page});

  final PageEntry page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final steps = ref.watch(stepsProvider);
    final busy = steps.running || ref.watch(batchProvider) is BatchRunning || page.status == PageStatus.running;
    final settings = ref.watch(settingsProvider);
    final together =
        !readsThroughChat(settings) && (readingPlan(ref.watch(servicesProvider).registry, settings)?.together ?? false);
    final ocrModel = selectedEngineLabel(context, ref, reader: true);
    final ocr = together ? l.modelForCombined(ocrModel) : l.modelForOcr(ocrModel);
    final translation = l.modelForTranslation(selectedEngineLabel(context, ref, reader: false));
    Widget modelLabel(String value) => Expanded(
      child: Tooltip(
        message: value,
        child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.labelSmall),
      ),
    );
    final items = [
      (ManualStep.detect, Icons.document_scanner_outlined, l.stepDetect, l.stepDetectHelp),
      (ManualStep.recognize, Icons.abc, l.stepRecognize, l.stepRecognizeHelp),
      (ManualStep.translate, Icons.translate, l.stepTranslate, l.stepTranslateHelp),
      (ManualStep.mask, Icons.layers_outlined, l.stepMask, l.stepMaskHelp),
      (ManualStep.clean, Icons.cleaning_services_outlined, l.stepClean, l.stepCleanHelp),
    ];
    final picked = ref.watch(workspaceProvider.select((s) => s.selectedPages.length));
    final note = steps.running && steps.pages > 1
        ? l.progressPage('${steps.page}', '${steps.pages}')
        : picked > 1
        ? l.stepsForPicked('$picked')
        : null;
    return LayoutBuilder(
      builder: (context, c) {
        // The note sits outside the scrolling row so it is never cut off; the buttons lose their labels
        // first to leave it room.
        final compact = c.maxWidth < (note == null ? 720 : 900);
        final children = <Widget>[];
        for (final (i, (step, icon, label, help)) in items.indexed) {
          if (i > 0) children.add(Icon(Icons.chevron_right, size: 18, color: Theme.of(context).disabledColor));
          final running = steps.step == step && steps.pageId == page.id;
          final onPressed = busy ? null : () => ref.read(stepsProvider.notifier).run(step, DialogBatchUi(context));
          final iconWidget = running
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(icon, size: 20);
          children.add(
            Tooltip(
              message: switch (step) {
                ManualStep.recognize => '$label — $help\n$ocr',
                ManualStep.translate => '$label — $help\n$translation',
                _ => '$label — $help',
              },
              child: compact
                  ? IconButton(onPressed: onPressed, icon: iconWidget)
                  : TextButton.icon(onPressed: onPressed, icon: iconWidget, label: Text(label)),
            ),
          );
          if (step == ManualStep.translate) children.add(_TranslateMenu(busy: busy));
        }
        // Hidden while anything runs; a new run of a step or of "Translate all" replaces it.
        final last = busy ? null : steps.last;
        final strip = Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
          child: Row(
            children: [
              PanelToggle(Panels.tools, label: l.panelTools),
              Flexible(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: children),
                ),
              ),
              if (note != null)
                // Laid out before the buttons: they scroll when there is no room for both.
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: c.maxWidth * 0.6),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 12),
                    child: Text(
                      note,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                ),
            ],
          ),
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            strip,
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
              child: Row(children: [modelLabel(ocr), const SizedBox(width: 12), modelLabel(translation)]),
            ),
            if (last != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                child: Row(
                  children: [
                    Icon(Icons.timer_outlined, size: 16, color: Theme.of(context).colorScheme.onSurfaceVariant),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        stepResultLine(context, last),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    // Translated or read over the network: what the model answered.
                    if ((last.ms.containsKey(ManualStep.translate) && _overNetwork(ref)) ||
                        (last.ms.containsKey(ManualStep.recognize) && _overNetwork(ref, reader: true)))
                      TextButton.icon(
                        onPressed: () => showTranslatorHistory(context, page: page.name),
                        icon: const Icon(Icons.history, size: 16),
                        label: Text(l.historyPage),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The arrow by "Translate": read, translate, or both (the owner's idea), in
/// one request when the model by key that reads translates too.
class _TranslateMenu extends ConsumerWidget {
  const _TranslateMenu({required this.busy});

  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final settings = ref.watch(settingsProvider);
    final together = readingPlan(ref.read(servicesProvider).registry, settings)?.together ?? false;
    void run(ManualStep step, {bool readFirst = false}) =>
        ref.read(stepsProvider.notifier).run(step, DialogBatchUi(context), readFirst: readFirst);
    return MenuAnchor(
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.abc),
          onPressed: () => run(ManualStep.recognize),
          child: Text(l.stepRecognize),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.translate),
          onPressed: () => run(ManualStep.translate),
          child: Text(l.stepTranslate),
        ),
        Tooltip(
          message: together ? l.stepReadAndTranslateTogetherHelp : l.stepReadAndTranslateHelp,
          child: MenuItemButton(
            leadingIcon: const Icon(Icons.auto_awesome_outlined),
            onPressed: () => run(ManualStep.translate, readFirst: true),
            child: Text(together ? l.stepReadAndTranslateTogether : l.stepReadAndTranslate),
          ),
        ),
      ],
      builder: (context, menu, _) => IconButton(
        tooltip: l.stepTranslateMore,
        visualDensity: VisualDensity.compact,
        onPressed: busy ? null : () => menu.isOpen ? menu.close() : menu.open(),
        icon: const Icon(Icons.arrow_drop_down),
      ),
    );
  }
}

/// The chosen translator (or OCR, [reader]) sends data over the network (its
/// requests go into the history).
bool _overNetwork(WidgetRef ref, {bool reader = false}) {
  final registry = ref.read(servicesProvider).registry;
  final id = ref.watch(settingsProvider.select((s) => reader ? s.ocr : s.translator));
  return registry.contains(id) && registry.info(id).privacy.sendsData;
}

/// After "Comics / Sites and games" is switched: the boxes on the page were
/// found the other way and stay until the text is found again, so that is
/// offered.
void _offerFindAgain(BuildContext context, WidgetRef ref) {
  final page = ref.read(workspaceProvider).currentPage;
  if (page == null || page.blocks.isEmpty) return;
  final l = context.l10n;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(l.contentSwitchedHint),
        duration: const Duration(seconds: 10),
        showCloseIcon: true,
        action: SnackBarAction(
          label: l.findTextAgain,
          onPressed: () {
            if (context.mounted) ref.read(stepsProvider.notifier).run(ManualStep.detect, DialogBatchUi(context));
          },
        ),
      ),
    );
}

/// The name of a step on its button.
String stepLabel(AppLocalizations l, ManualStep s) => switch (s) {
  ManualStep.detect => l.stepDetect,
  ManualStep.recognize => l.stepRecognize,
  ManualStep.translate => l.stepTranslate,
  ManualStep.mask => l.stepMask,
  ManualStep.clean => l.stepClean,
};

/// What a finished step did and how long it took: «Распознано пузырей: 12 —
/// за 3,2 с»; on several pages the average per page, and the steps it had
/// to do first each with its time.
String stepResultLine(BuildContext context, StepResult r) {
  final l = context.l10n;
  final what = switch (r.step) {
    ManualStep.detect => l.stepDoneDetect('${r.count}'),
    ManualStep.recognize => l.stepDoneRecognize('${r.count}'),
    ManualStep.translate => l.stepDoneTranslate('${r.count}'),
    ManualStep.mask => l.stepDoneMask,
    ManualStep.clean => l.stepDoneClean,
  };
  final parts = [
    l.stepDoneTime(what, formatStepTime(context, r.totalMs)),
    if (r.pages > 1) l.stepDonePages('${r.pages}', formatStepTime(context, r.totalMs ~/ r.pages)),
    if (r.empty > 0) l.stepDoneEmpty('${r.empty}'),
  ];
  var line = parts.join(', ');
  if (r.ms.length > 1) {
    final each = [
      for (final s in ManualStep.values)
        if (r.ms[s] case final ms?) keepTogether('${stepLabel(l, s)} ${formatStepTime(context, ms)}'),
    ];
    line = '$line (${each.join(' · ')})';
  }
  return line;
}

/// The selection of the drawing tool: fill it, bring the original back in
/// it, erase the touch-ups in it, or drop it (Esc).
class _SelectionBar extends ConsumerWidget {
  const _SelectionBar({required this.pageId});

  final String pageId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    void apply(PaintKind kind) {
      final sel = ref.read(selectionProvider.notifier).of(pageId);
      if (sel == null) return;
      ref
          .read(workspaceProvider.notifier)
          .addPaint(
            PaintOp(kind: kind, color: ref.read(editorProvider).paintColor, runs: sel.runs),
            pageId: pageId,
          );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        // Wraps in a narrow window instead of running out of room.
        child: Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Padding(padding: EdgeInsets.only(left: 6, right: 4), child: Icon(Icons.highlight_alt, size: 18)),
                Text(l.selection),
                const SizedBox(width: 8),
              ],
            ),
            TextButton.icon(
              onPressed: () => apply(PaintKind.fill),
              icon: Icon(Icons.format_color_fill, size: 18, color: Color(ref.watch(editorProvider).paintColor)),
              label: Text(l.selectionFill),
            ),
            TextButton.icon(
              onPressed: () => apply(PaintKind.original),
              icon: const Icon(Icons.restore, size: 18),
              label: Text(l.selectionOriginal),
            ),
            TextButton.icon(
              onPressed: () => apply(PaintKind.erase),
              icon: const Icon(Icons.auto_fix_normal, size: 18),
              label: Text(l.selectionErase),
            ),
            TextButton.icon(
              onPressed: () => ref.read(selectionProvider.notifier).clear(),
              icon: const Icon(Icons.close, size: 18),
              label: Text(l.selectionDrop),
            ),
          ],
        ),
      ),
    );
  }
}

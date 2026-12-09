/// "Read" (the owner's wish, 2026-12-07): the chapter on the whole screen,
/// without panels — the pages turned by a swipe, a tap at the screen's edge,
/// the arrow keys or the wheel; a tap in the middle shows the bars (page
/// number, original or translation, the pages as small pictures, a slider
/// over the chapter); Esc goes back to editing. A page with a translation is
/// drawn first (the same picture export makes), so what is read is what is
/// exported.
///
/// 2026-12-09, the owner: a double tap zooms in and back; a page zoomed in
/// is moved by a swipe instead of turning (it turned by accident); right to
/// left for manga and one long strip for manhwa, as Mihon has them. Where
/// reading stopped is kept: the editor opens that page when the reader
/// closes, and the project opens there next time.
library;

import 'dart:io';

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import '../../state/page_render.dart';
import '../../state/project.dart';
import '../../state/workspace.dart';
import '../common/labels.dart';

/// Opens the reader at page [start] (an index of the workspace's pages).
Future<void> openReader(BuildContext context, int start) => Navigator.of(context).push(
  PageRouteBuilder<void>(
    opaque: true,
    pageBuilder: (_, _, _) => ReaderScreen(start: start),
    transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
  ),
);

/// How the reader turns the pages.
enum ReaderMode {
  pages,

  /// Right to left, as manga.
  rtl,

  /// One long strip, as manhwa.
  strip;

  /// The mode kept in the settings; none kept: the strip for a webtoon
  /// project.
  static ReaderMode of(String kept, {required bool webtoon}) =>
      values.where((m) => m.name == kept).firstOrNull ?? (webtoon ? strip : pages);
}

/// How far a double tap zooms in.
const readerDoubleTapZoom = 2.5;

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.start});

  final int start;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> with SingleTickerProviderStateMixin {
  late final PageController _pages = PageController(initialPage: widget.start);
  final _strip = ScrollController();
  late int _index = widget.start;
  final _focus = FocusNode();

  /// The bars over the page (shown by a tap in the middle).
  var _bar = true;

  /// The original instead of the translation.
  var _original = false;

  /// Pages whose translation is being drawn.
  final _drawing = <String>{};

  /// The zoom of each page (the pages mode).
  final _zooms = <int, TransformationController>{};

  /// The page shown is zoomed in: a swipe moves it, not to the next page.
  var _zoomed = false;

  /// Where the double tap was.
  Offset _tapAt = Offset.zero;

  late final _zoomAnimation = AnimationController(vsync: this, duration: const Duration(milliseconds: 200));
  Animation<Matrix4>? _zoomTween;

  /// The strip: the pages built, to tell which one is in the middle.
  final _stripKeys = <int, GlobalKey>{};

  /// The strip: heights of the pages laid out (to guess where one not built
  /// yet lies).
  final _stripHeights = <int, double>{};

  late ReaderMode _mode = ReaderMode.of(
    ref.read(settingsProvider).readerMode,
    webtoon: ref.read(workspaceProvider).webtoon,
  );

  @override
  void initState() {
    super.initState();
    _zoomAnimation.addListener(() {
      final tween = _zoomTween;
      if (tween != null) _zoomOf(_index).value = tween.value;
    });
    _strip.addListener(_followStrip);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focus.requestFocus();
      _precache(_index);
      _draw(_index);
      if (_mode == ReaderMode.strip && widget.start > 0) _stripJump(widget.start);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    _strip.dispose();
    _focus.dispose();
    _zoomAnimation.dispose();
    for (final z in _zooms.values) {
      z.dispose();
    }
    super.dispose();
  }

  TransformationController _zoomOf(int i) => _zooms.putIfAbsent(i, () {
    final c = TransformationController();
    c.addListener(() {
      if (i != _index) return;
      final zoomed = c.value.getMaxScaleOnAxis() > 1.01;
      if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
    });
    return c;
  });

  /// Draws the translation of page [i] and of both its neighbours when they
  /// have none yet: turning back met an undrawn page, shown as the original
  /// and then swapped (the phone, 2026-12-08).
  Future<void> _draw(int i) async {
    final ws = ref.read(workspaceProvider);
    final ids = [
      for (final j in [i, i + 1, i - 1])
        if (j >= 0 && j < ws.pages.length && !_drawing.contains(ws.pages[j].id)) ws.pages[j].id,
    ];
    if (ids.isEmpty) return;
    setState(() => _drawing.addAll(ids));
    try {
      await drawMissingPages(ref.read, ids);
    } finally {
      if (mounted) {
        setState(() => _drawing.removeAll(ids));
        _precache(_index);
      }
    }
  }

  /// The picture of [path], decoded at most at twice the screen (a page is
  /// read whole; a 6000 px scan would not fit the image cache and be decoded
  /// on every turn). The strip: as wide as the screen.
  ImageProvider _picture(String path, {bool strip = false}) {
    final size = MediaQuery.sizeOf(context) * MediaQuery.devicePixelRatioOf(context) * 2;
    return ResizeImage(
      FileImage(File(path)),
      width: size.width.round(),
      height: strip ? null : size.height.round(),
      policy: ResizeImagePolicy.fit,
      allowUpscaling: false,
    );
  }

  String _pathOf(PageEntry page) => _original ? page.path : (page.translatedPath ?? page.path);

  /// Decodes the pages next to [i] ahead, so a turn shows them at once (the
  /// owner: the reader "flickered, as if loading", 2026-12-08 — the next
  /// page was decoded only when it came into view).
  void _precache(int i) {
    if (_mode == ReaderMode.strip) return;
    final pages = ref.read(workspaceProvider).pages;
    for (final j in [i - 1, i + 1, i]) {
      if (j >= 0 && j < pages.length) precacheImage(_picture(_pathOf(pages[j])), context);
    }
  }

  int get _count => ref.read(workspaceProvider).pages.length;

  /// A new page is the one shown.
  void _shown(int i) {
    if (i == _index) return;
    // The page left is fitted again for when it comes back.
    _zooms[_index]?.value = Matrix4.identity();
    setState(() {
      _index = i;
      _zoomed = false;
    });
    _precache(i);
    _draw(i);
  }

  /// One page on ([delta] 1) or back (-1), in reading order.
  void _go(int delta) {
    if (_mode == ReaderMode.strip) return _goTo(_index + delta);
    final next = (_index + delta).clamp(0, _count - 1);
    if (next != _index) _pages.animateToPage(next, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
  }

  /// Straight to page [i] (the slider, the small pictures).
  void _goTo(int i) {
    final to = i.clamp(0, _count - 1);
    if (_mode == ReaderMode.strip) {
      _stripJump(to);
    } else {
      _pages.jumpToPage(to);
    }
  }

  /// The strip at page [i]: the place guessed from the pages laid out, then
  /// corrected once it is built.
  void _stripJump(int i) {
    if (!_strip.hasClients) return;
    final known = _stripHeights.values;
    final guess = known.isEmpty ? MediaQuery.sizeOf(context).width * 1.4 : known.reduce((a, b) => a + b) / known.length;
    var top = 0.0;
    for (var j = 0; j < i; j++) {
      top += _stripHeights[j] ?? guess;
    }
    _strip.jumpTo(top.clamp(0, _strip.position.maxScrollExtent));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _stripKeys[i]?.currentContext;
      if (c != null && c.mounted) Scrollable.ensureVisible(c);
      _shown(i);
    });
  }

  /// The strip: the page in the middle of the screen is the one shown.
  void _followStrip() {
    final middle = MediaQuery.sizeOf(context).height / 2;
    for (final MapEntry(key: i, value: key) in _stripKeys.entries) {
      final box = key.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      _stripHeights[i] = box.size.height;
      final top = box.localToGlobal(Offset.zero).dy;
      if (top <= middle && top + box.size.height > middle) {
        _shown(i);
        return;
      }
    }
  }

  void _setMode(ReaderMode mode) {
    if (mode == _mode) return;
    final at = _index;
    ref.read(settingsProvider.notifier).change((s) => s.readerMode = mode.name);
    setState(() {
      _mode = mode;
      _zoomed = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mode == ReaderMode.strip) {
        _stripJump(at);
      } else if (_pages.hasClients) {
        _pages.jumpToPage(at);
      }
    });
  }

  /// A double tap: in where it was, or back to the whole page.
  void _toggleZoom() {
    final zoom = _zoomOf(_index);
    final Matrix4 end;
    if (zoom.value.getMaxScaleOnAxis() > 1.01) {
      end = Matrix4.identity();
    } else {
      final p = _tapAt;
      end = Matrix4.identity()
        ..translateByDouble(p.dx, p.dy, 0, 1)
        ..scaleByDouble(readerDoubleTapZoom, readerDoubleTapZoom, 1, 1)
        ..translateByDouble(-p.dx, -p.dy, 0, 1);
    }
    _zoomTween = Matrix4Tween(
      begin: zoom.value,
      end: end,
    ).animate(CurvedAnimation(parent: _zoomAnimation, curve: Curves.easeOut));
    _zoomAnimation.forward(from: 0);
  }

  /// A tap: the screen's edges turn the page (as the reading goes), the
  /// middle shows or hides the bars.
  void _tap(TapUpDetails d) {
    final w = MediaQuery.sizeOf(context).width;
    final x = d.globalPosition.dx / w;
    if (_mode == ReaderMode.strip || (x > 0.3 && x < 0.7)) {
      setState(() => _bar = !_bar);
      return;
    }
    final forward = x >= 0.7;
    _go((forward ? 1 : -1) * (_mode == ReaderMode.rtl ? -1 : 1));
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    final rtl = _mode == ReaderMode.rtl ? -1 : 1;
    if (k == LogicalKeyboardKey.escape) {
      Navigator.of(context).maybePop();
    } else if (_mode == ReaderMode.strip &&
        (k == LogicalKeyboardKey.arrowDown || k == LogicalKeyboardKey.pageDown || k == LogicalKeyboardKey.space)) {
      _scrollStrip(1);
    } else if (_mode == ReaderMode.strip && (k == LogicalKeyboardKey.arrowUp || k == LogicalKeyboardKey.pageUp)) {
      _scrollStrip(-1);
    } else if (k == LogicalKeyboardKey.arrowRight) {
      _go(rtl);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _go(-rtl);
    } else if (k == LogicalKeyboardKey.pageDown || k == LogicalKeyboardKey.space) {
      _go(1);
    } else if (k == LogicalKeyboardKey.pageUp) {
      _go(-1);
    } else if (k == LogicalKeyboardKey.keyO) {
      _toggleOriginal(!_original);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  /// The strip a screen on or back.
  void _scrollStrip(int by) {
    if (!_strip.hasClients) return;
    final to = (_strip.offset + by * MediaQuery.sizeOf(context).height * 0.85).clamp(
      0.0,
      _strip.position.maxScrollExtent,
    );
    _strip.animateTo(to, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
  }

  void _toggleOriginal(bool original) {
    setState(() => _original = original);
    _precache(_index);
  }

  /// The reader closes: the editor shows the page reading stopped at, and
  /// the project remembers it (without becoming unsaved).
  void _leave() {
    final ws = ref.read(workspaceProvider);
    if (_index < 0 || _index >= ws.pages.length) return;
    ref.read(workspaceProvider.notifier).focusPage(_index);
    final path = ref.read(projectProvider).path;
    final id = ws.pages[_index].id;
    final settings = ref.read(settingsProvider.notifier);
    if (path != null && ref.read(settingsProvider).readingPlaces[path] != id) {
      settings.change((s) => s.putReadingPlace(path, id));
    }
  }

  Future<void> _thumbnails() async {
    final pages = ref.read(workspaceProvider).pages;
    final picked = await showDialog<int>(
      context: context,
      builder: (context) => _Thumbnails(pages: pages, current: _index, pathOf: _pathOf),
    );
    if (picked != null && mounted) _goTo(picked);
  }

  @override
  Widget build(BuildContext context) {
    final ws = ref.watch(workspaceProvider);
    final pages = ws.pages;
    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) _leave();
      },
      child: Focus(
        focusNode: _focus,
        onKeyEvent: _key,
        child: Scaffold(
          backgroundColor: Colors.black,
          body: Stack(
            children: [
              if (_mode == ReaderMode.strip) _stripView(pages) else _pagesView(pages),
              if (_bar) Positioned(left: 0, right: 0, top: 0, child: _topBar(pages)),
              if (_bar && pages.length > 1) Positioned(left: 0, right: 0, bottom: 0, child: _bottomBar(pages)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _pagesView(List<PageEntry> pages) => Listener(
    // The wheel turns pages on a computer.
    onPointerSignal: (s) {
      if (s is PointerScrollEvent && !_zoomed) _go(s.scrollDelta.dy > 0 ? 1 : -1);
    },
    child: PageView.builder(
      controller: _pages,
      reverse: _mode == ReaderMode.rtl,
      // A zoomed page is moved by a swipe, not turned.
      physics: _zoomed ? const NeverScrollableScrollPhysics() : const PageScrollPhysics(),
      // The page beyond is built (and laid out) before it slides in.
      allowImplicitScrolling: true,
      itemCount: pages.length,
      onPageChanged: _shown,
      itemBuilder: (context, i) {
        final page = pages[i];
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: _tap,
          onDoubleTapDown: (d) => _tapAt = d.localPosition,
          onDoubleTap: _toggleZoom,
          child: InteractiveViewer(
            transformationController: _zoomOf(i),
            maxScale: 6,
            // Not zoomed: a swipe is the page view's, to turn.
            panEnabled: i == _index && _zoomed,
            child: Center(
              // Keyed by the page, not the file: when its translation is
              // drawn, the page keeps showing the old picture until the new
              // one is decoded (gaplessPlayback).
              child: Image(
                image: _picture(_pathOf(page)),
                key: ValueKey(page.id),
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                gaplessPlayback: true,
              ),
            ),
          ),
        );
      },
    ),
  );

  Widget _stripView(List<PageEntry> pages) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapUp: _tap,
    child: ListView.builder(
      key: const ValueKey('reader-strip'),
      controller: _strip,
      itemCount: pages.length,
      itemBuilder: (context, i) {
        final page = pages[i];
        return KeyedSubtree(
          key: _stripKeys.putIfAbsent(i, GlobalKey.new),
          child: Image(
            image: _picture(_pathOf(page), strip: true),
            key: ValueKey(page.id),
            width: double.infinity,
            fit: BoxFit.fitWidth,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            // Not decoded yet: as tall as a usual page, so the place of
            // the pages below is guessed well.
            frameBuilder: (context, child, frame, sync) => frame == null && !sync
                ? SizedBox(height: MediaQuery.sizeOf(context).width * 1.4, width: double.infinity)
                : child,
          ),
        );
      },
    ),
  );

  Widget _topBar(List<PageEntry> pages) {
    final l = context.l10n;
    final narrow = MediaQuery.sizeOf(context).width < 520;
    return SafeArea(
      bottom: false,
      child: Container(
        color: Colors.black54,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          children: [
            IconButton(
              key: const ValueKey('reader-close'),
              tooltip: l.close,
              color: Colors.white,
              onPressed: () => Navigator.of(context).maybePop(),
              icon: const Icon(Icons.close),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                l.readerPage(_index + 1, pages.length),
                style: const TextStyle(color: Colors.white),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_drawing.contains(pages.isEmpty ? '' : pages[_index].id))
              const Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                ),
              ),
            if (pages.length > 1)
              IconButton(
                key: const ValueKey('reader-thumbnails'),
                tooltip: l.readerThumbnails,
                color: Colors.white,
                onPressed: _thumbnails,
                icon: const Icon(Icons.grid_view),
              ),
            PopupMenuButton<ReaderMode>(
              key: const ValueKey('reader-mode'),
              tooltip: l.readerMode,
              iconColor: Colors.white,
              initialValue: _mode,
              onSelected: _setMode,
              icon: Icon(switch (_mode) {
                ReaderMode.pages => Icons.arrow_forward,
                ReaderMode.rtl => Icons.arrow_back,
                ReaderMode.strip => Icons.view_day_outlined,
              }),
              itemBuilder: (_) => [
                CheckedPopupMenuItem(
                  value: ReaderMode.pages,
                  checked: _mode == ReaderMode.pages,
                  child: Text(l.readerModePages),
                ),
                CheckedPopupMenuItem(
                  value: ReaderMode.rtl,
                  checked: _mode == ReaderMode.rtl,
                  child: Text(l.readerModeRtl),
                ),
                CheckedPopupMenuItem(
                  value: ReaderMode.strip,
                  checked: _mode == ReaderMode.strip,
                  child: Text(l.readerModeStrip),
                ),
              ],
            ),
            if (narrow)
              IconButton(
                tooltip: _original ? l.viewTranslated : l.viewOriginal,
                color: Colors.white,
                isSelected: _original,
                onPressed: () => _toggleOriginal(!_original),
                icon: const Icon(Icons.translate),
                selectedIcon: const Icon(Icons.image_outlined),
              )
            else
              SegmentedButton<bool>(
                showSelectedIcon: false,
                style: SegmentedButton.styleFrom(foregroundColor: Colors.white),
                segments: [
                  ButtonSegment(value: true, label: Text(l.viewOriginal)),
                  ButtonSegment(value: false, label: Text(l.viewTranslated)),
                ],
                selected: {_original},
                onSelectionChanged: (v) => _toggleOriginal(v.first),
              ),
          ],
        ),
      ),
    );
  }

  /// The slider over the chapter, with a page back and on (Mihon's).
  Widget _bottomBar(List<PageEntry> pages) {
    final l = context.l10n;
    final rtl = _mode == ReaderMode.rtl;
    return SafeArea(
      top: false,
      child: Container(
        color: Colors.black54,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Directionality(
          // Right to left: the slider and the arrows go the way of reading.
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          child: Row(
            children: [
              IconButton(
                key: const ValueKey('reader-back'),
                tooltip: l.keyPreviousPage,
                color: Colors.white,
                onPressed: _index == 0 ? null : () => _go(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              Text('${_index + 1}', style: const TextStyle(color: Colors.white)),
              Expanded(
                child: Slider(
                  key: const ValueKey('reader-slider'),
                  value: _index.toDouble(),
                  max: (pages.length - 1).toDouble(),
                  divisions: pages.length - 1,
                  label: '${_index + 1}',
                  onChanged: (v) => _goTo(v.round()),
                ),
              ),
              Text('${pages.length}', style: const TextStyle(color: Colors.white)),
              IconButton(
                key: const ValueKey('reader-next'),
                tooltip: l.keyNextPage,
                color: Colors.white,
                onPressed: _index >= pages.length - 1 ? null : () => _go(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The chapter's pages as small pictures: a tap goes to one.
class _Thumbnails extends StatelessWidget {
  const _Thumbnails({required this.pages, required this.current, required this.pathOf});

  final List<PageEntry> pages;
  final int current;
  final String Function(PageEntry page) pathOf;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final px = (160 * MediaQuery.devicePixelRatioOf(context)).round();
    return Dialog.fullscreen(
      child: Scaffold(
        appBar: AppBar(
          title: Text(l.readerThumbnails),
          leading: IconButton(tooltip: l.close, onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
        ),
        body: GridView.builder(
          padding: const EdgeInsets.all(8),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: 160,
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.7,
          ),
          // The page read in sight at once.
          controller: ScrollController(initialScrollOffset: (current ~/ 3) * 200.0),
          itemCount: pages.length,
          itemBuilder: (context, i) => InkWell(
            key: ValueKey('reader-thumb-$i'),
            onTap: () => Navigator.pop(context, i),
            child: Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: i == current ? theme.colorScheme.primary : theme.colorScheme.outlineVariant,
                  width: i == current ? 3 : 1,
                ),
                borderRadius: BorderRadius.circular(6),
              ),
              padding: const EdgeInsets.all(4),
              child: Column(
                children: [
                  Expanded(
                    child: Image(
                      image: ResizeImage(FileImage(File(pathOf(pages[i]))), width: px, allowUpscaling: false),
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text('${i + 1}', style: theme.textTheme.labelMedium),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

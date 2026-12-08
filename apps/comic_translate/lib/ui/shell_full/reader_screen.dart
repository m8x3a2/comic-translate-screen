/// "Read" (the owner's wish, 2026-12-07): the chapter on the whole screen,
/// without panels вЂ” the pages turned by a swipe, the arrow keys or the
/// wheel; a tap shows the bar (page number, original or translation, close);
/// Esc goes back to editing. A page with a translation is drawn first (the
/// same picture export makes), so what is read is what is exported.
library;

import 'dart:io';

import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/page_render.dart';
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

class ReaderScreen extends ConsumerStatefulWidget {
  const ReaderScreen({super.key, required this.start});

  final int start;

  @override
  ConsumerState<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends ConsumerState<ReaderScreen> {
  late final PageController _pages = PageController(initialPage: widget.start);
  late int _index = widget.start;
  final _focus = FocusNode();

  /// The bar over the page (shown by a tap).
  var _bar = true;

  /// The original instead of the translation.
  var _original = false;

  /// Pages whose translation is being drawn.
  final _drawing = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focus.requestFocus();
      _precache(_index);
      _draw(_index);
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    _focus.dispose();
    super.dispose();
  }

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
  /// on every turn).
  ImageProvider _picture(String path) {
    final size = MediaQuery.sizeOf(context) * MediaQuery.devicePixelRatioOf(context) * 2;
    return ResizeImage(
      FileImage(File(path)),
      width: size.width.round(),
      height: size.height.round(),
      policy: ResizeImagePolicy.fit,
      allowUpscaling: false,
    );
  }

  String _pathOf(PageEntry page) => _original ? page.path : (page.translatedPath ?? page.path);

  /// Decodes the pages next to [i] ahead, so a turn shows them at once (the
  /// owner: the reader "flickered, as if loading", 2026-12-08 вЂ” the next
  /// page was decoded only when it came into view).
  void _precache(int i) {
    final pages = ref.read(workspaceProvider).pages;
    for (final j in [i - 1, i + 1, i]) {
      if (j >= 0 && j < pages.length) precacheImage(_picture(_pathOf(pages[j])), context);
    }
  }

  void _go(int delta) {
    final count = ref.read(workspaceProvider).pages.length;
    final next = (_index + delta).clamp(0, count - 1);
    if (next != _index) _pages.animateToPage(next, duration: const Duration(milliseconds: 220), curve: Curves.easeOut);
  }

  KeyEventResult _key(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape) {
      Navigator.of(context).maybePop();
    } else if (k == LogicalKeyboardKey.arrowRight ||
        k == LogicalKeyboardKey.pageDown ||
        k == LogicalKeyboardKey.space) {
      _go(1);
    } else if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.pageUp) {
      _go(-1);
    } else if (k == LogicalKeyboardKey.keyO) {
      setState(() => _original = !_original);
      _precache(_index);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final ws = ref.watch(workspaceProvider);
    final pages = ws.pages;
    return Focus(
      focusNode: _focus,
      onKeyEvent: _key,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Listener(
              // The wheel turns pages on a computer.
              onPointerSignal: (s) {
                if (s is PointerScrollEvent) _go(s.scrollDelta.dy > 0 ? 1 : -1);
              },
              child: PageView.builder(
                controller: _pages,
                // The page beyond is built (and laid out) before it slides in.
                allowImplicitScrolling: true,
                itemCount: pages.length,
                onPageChanged: (i) {
                  setState(() => _index = i);
                  _precache(i);
                  _draw(i);
                },
                itemBuilder: (context, i) {
                  final page = pages[i];

                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _bar = !_bar),
                    child: InteractiveViewer(
                      maxScale: 6,
                      child: Center(
                        // Keyed by the page, not the file: when its translation
                        // is drawn, the page keeps showing the old picture
                        // until the new one is decoded (gaplessPlayback).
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
            ),
            if (_bar)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: SafeArea(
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
                        SegmentedButton<bool>(
                          showSelectedIcon: false,
                          style: SegmentedButton.styleFrom(foregroundColor: Colors.white),
                          segments: [
                            ButtonSegment(value: true, label: Text(l.viewOriginal)),
                            ButtonSegment(value: false, label: Text(l.viewTranslated)),
                          ],
                          selected: {_original},
                          onSelectionChanged: (v) {
                            setState(() => _original = v.first);
                            _precache(_index);
                          },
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

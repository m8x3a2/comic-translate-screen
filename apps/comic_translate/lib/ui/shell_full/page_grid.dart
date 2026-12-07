/// All pages over the whole window (the owner's idea): big thumbnails, a
/// click ticks a page for the steps (no Ctrl needed), dragging a page moves
/// it, a double click opens it.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import '../../state/batch.dart';
import '../../state/workspace.dart';
import '../common/info_hint.dart';
import '../common/labels.dart';
import '../common/phone_layout.dart';
import 'page_list.dart' show PageSortButton, removePickedPages, showPageMenu;
import 'page_numbers_field.dart';

/// The grid of pages is open.
final pageGridOpenProvider = NotifierProvider<_GridOpen, bool>(_GridOpen.new);

class _GridOpen extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool open) => state = open;
}

class PageGrid extends ConsumerStatefulWidget {
  const PageGrid({super.key, this.onAddAt, this.onPasteAt});

  /// Files or the clipboard's pages to this place (null: not now).
  final ValueChanged<int>? onAddAt;
  final ValueChanged<int>? onPasteAt;

  @override
  ConsumerState<PageGrid> createState() => _PageGridState();
}

class _PageGridState extends ConsumerState<PageGrid> {
  final _focus = FocusNode();

  /// Where a dragged page would land (index), for the marker.
  int? _target;

  /// The size of the pictures while the slider moves (saved when let go).
  double? _size;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _close() => ref.read(pageGridOpenProvider.notifier).set(false);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final ws = ref.watch(workspaceProvider);
    final notifier = ref.read(workspaceProvider.notifier);
    final locked = ref.watch(batchProvider) is BatchRunning;
    final picked = ws.pickedPageIds;
    final size = _size ?? ref.watch(settingsProvider.select((s) => s.gridTileSize)).toDouble();
    return KeyboardListener(
      focusNode: _focus,
      onKeyEvent: (e) {
        if (e is KeyDownEvent && e.logicalKey == LogicalKeyboardKey.escape) _close();
      },
      child: Material(
        color: theme.colorScheme.surface,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              // Wraps on a phone held upright instead of running off it.
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                alignment: WrapAlignment.spaceBetween,
                children: [
                  Wrap(
                    spacing: 16,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(l.pageGridTitle('${ws.pages.length}'), style: theme.textTheme.titleMedium),
                      Text(l.pageGridPicked('${picked.length}'), style: theme.textTheme.bodyMedium),
                    ],
                  ),
                  Wrap(
                    spacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      TextButton(onPressed: notifier.pickAllPages, child: Text(l.pageGridPickAll)),
                      TextButton(onPressed: notifier.clearPageSelection, child: Text(l.pageGridPickNone)),
                      // Without a right button: the ticked pages go from here.
                      if (!locked && ws.selectedPages.length > 1)
                        TextButton.icon(
                          onPressed: () => removePickedPages(context, ref),
                          icon: const Icon(Icons.delete_sweep_outlined),
                          label: Text(l.removePicked('${ws.selectedPages.length}')),
                        ),
                      FilledButton.tonalIcon(
                        onPressed: _close,
                        icon: const Icon(Icons.close),
                        label: Text(l.pageGridClose),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
              child: Wrap(
                spacing: 16,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // A phone held upright: the hint behind "i", the pages get the room.
                  if (isPhoneLayout(context))
                    InfoHint(locked ? l.pageGridLocked : l.pageGridHintTouch)
                  else
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Text(
                        locked
                            ? l.pageGridLocked
                            : touchFirst
                            ? l.pageGridHintTouch
                            : l.pageGridHint,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                      ),
                    ),
                  const SizedBox(width: 220, child: PageNumbersField(dense: false)),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Tooltip(message: l.gridTileSize, child: const Icon(Icons.photo_size_select_large, size: 20)),
                      SizedBox(
                        width: 160,
                        child: Slider(
                          value: size,
                          min: 100,
                          max: 400,
                          divisions: 12,
                          label: l.gridTileSize,
                          onChanged: (v) => setState(() => _size = v),
                          onChangeEnd: (v) => ref
                              .read(settingsProvider.notifier)
                              .change((s) => s.gridTileSize = v.round())
                              .then((_) => mounted ? setState(() => _size = null) : null),
                        ),
                      ),
                      PageSortButton(enabled: !locked && ws.pages.length > 1),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
                  maxCrossAxisExtent: size,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 0.62,
                ),
                itemCount: ws.pages.length,
                itemBuilder: (context, i) {
                  final page = ws.pages[i];
                  void menu(Offset at) => showPageMenu(
                    context,
                    ref,
                    at,
                    page: page,
                    index: i,
                    onAddAt: widget.onAddAt,
                    onPasteAt: widget.onPasteAt,
                  );
                  final tile = _GridTile(
                    onMenu: locked || !touchFirst ? null : menu,
                    page: page,
                    index: i,
                    picked: picked.contains(page.id),
                    current: i == ws.current,
                    marker: _target == i,
                    onTap: () => notifier.togglePick(i),
                    pictureWidth: (size * MediaQuery.devicePixelRatioOf(context) / 50).ceil() * 50,
                    onOpen: () {
                      notifier.select(i);
                      _close();
                    },
                  );
                  if (locked) return tile;
                  // On a phone a finger scrolls the grid: a page is moved
                  // after a long press, and its menu is behind "⋮".
                  Widget draggable(Widget child) => touchFirst
                      ? LongPressDraggable<int>(
                          data: i,
                          feedback: SizedBox(width: 150, height: 200, child: Opacity(opacity: 0.8, child: tile)),
                          childWhenDragging: Opacity(opacity: 0.3, child: tile),
                          child: child,
                        )
                      : Draggable<int>(
                          data: i,
                          feedback: SizedBox(width: 150, height: 200, child: Opacity(opacity: 0.8, child: tile)),
                          childWhenDragging: Opacity(opacity: 0.3, child: tile),
                          child: child,
                        );
                  return DragTarget<int>(
                    onWillAcceptWithDetails: (d) {
                      setState(() => _target = i);
                      return d.data != i;
                    },
                    onLeave: (_) => setState(() => _target = null),
                    onAcceptWithDetails: (d) {
                      setState(() => _target = null);
                      notifier.movePage(d.data, i);
                    },
                    builder: (context, _, _) =>
                        draggable(GestureDetector(onSecondaryTapDown: (d) => menu(d.globalPosition), child: tile)),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridTile extends StatelessWidget {
  const _GridTile({
    required this.page,
    required this.index,
    required this.picked,
    required this.current,
    required this.marker,
    required this.onTap,
    required this.onOpen,
    required this.pictureWidth,
    this.onMenu,
  });

  /// The page's menu at a place (a "⋮" on the tile; null: none).
  final void Function(Offset at)? onMenu;

  final PageEntry page;
  final int index;
  final bool picked;
  final bool current;

  /// A dragged page would land here.
  final bool marker;
  final VoidCallback onTap;
  final VoidCallback onOpen;

  /// Pixels across the picture is decoded at (sharp at the chosen size).
  final int pictureWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final thumb = page.translatedPath ?? page.finalBasePath;
    return Material(
      color: picked ? theme.colorScheme.secondaryContainer : theme.colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: marker
            ? BorderSide(color: theme.colorScheme.tertiary, width: 3)
            : picked
            ? BorderSide(color: theme.colorScheme.primary, width: 2)
            : BorderSide.none,
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        onDoubleTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: Image.file(
                        File(thumb),
                        key: ValueKey(thumb),
                        cacheWidth: pictureWidth,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) =>
                            const ColoredBox(color: Colors.black12, child: Icon(Icons.broken_image_outlined)),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      top: 0,
                      child: IgnorePointer(
                        child: Checkbox(value: picked, onChanged: (_) {}),
                      ),
                    ),
                    if (onMenu case final menu?)
                      Positioned(
                        right: 0,
                        top: 0,
                        child: Builder(
                          builder: (context) => IconButton.filledTonal(
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.more_vert),
                            onPressed: () {
                              final box = context.findRenderObject() as RenderBox;
                              menu(box.localToGlobal(box.size.bottomLeft(Offset.zero)));
                            },
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '${index + 1}. ${page.name}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(fontWeight: current ? FontWeight.bold : null),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

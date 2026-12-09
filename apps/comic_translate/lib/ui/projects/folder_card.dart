/// A folder of the projects folder as a card or a row: the first page of its
/// newest project, its name and how many projects are in it. A click opens
/// it; its menu renames, shows or deletes it; a project dragged onto it
/// moves in.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../services/project_files.dart';
import '../../state/app_state.dart';
import '../../state/project.dart';
import '../common/labels.dart';
import '../shell_full/main_screen.dart' show showInExplorer;
import 'project_card.dart';
import 'project_dialogs.dart';

enum FolderAction { open, rename, show, delete }

/// Moves the dragged [entry] into [folder] of [library]; [done] after.
Future<void> dropIntoFolder(
  BuildContext context,
  WidgetRef ref,
  ProjectLibrary library,
  String folder,
  ProjectEntry entry,
  VoidCallback? done,
) async {
  if (entry.folder == folder) return;
  final l = context.l10n;
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final to = await moveProjectFile(entry.path, library.pathOf(folder));
    ref.read(projectProvider.notifier).renamed(entry.path, to);
    messenger?.showSnackBar(
      SnackBar(
        content: Text(l.projectMoved(folder.isEmpty ? l.projectsWindowTitle : folder.split('/').last)),
        showCloseIcon: true,
      ),
    );
  } on Object catch (e, st) {
    ref.read(servicesProvider).appLog.error('project_move_failed', e, st);
    messenger?.showSnackBar(SnackBar(content: Text(l.projectActionFailed('$e')), showCloseIcon: true));
  }
  done?.call();
}

/// A place a project can be dropped on: highlighted while one is over it.
class FolderDropTarget extends ConsumerWidget {
  const FolderDropTarget({super.key, required this.library, required this.folder, this.onChanged, required this.child});

  final ProjectLibrary library;
  final String folder;
  final VoidCallback? onChanged;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!dragProjects) return child;
    return DragTarget<ProjectEntry>(
      onWillAcceptWithDetails: (d) => d.data.folder != folder,
      onAcceptWithDetails: (d) => dropIntoFolder(context, ref, library, folder, d.data, onChanged),
      builder: (context, over, _) => over.isEmpty
          ? child
          : DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: Border.all(color: Theme.of(context).colorScheme.primary, width: 3),
                borderRadius: BorderRadius.circular(12),
              ),
              child: child,
            ),
    );
  }
}

/// A folder as a card ([list]: as a row).
class FolderCard extends ConsumerStatefulWidget {
  const FolderCard({
    super.key,
    required this.library,
    required this.folder,
    required this.onOpen,
    this.onChanged,
    this.list = false,
    this.width = 200,
  });

  final ProjectLibrary library;

  /// Relative: `a/b`.
  final String folder;
  final VoidCallback onOpen;
  final VoidCallback? onChanged;
  final bool list;
  final double width;

  @override
  ConsumerState<FolderCard> createState() => _FolderCardState();
}

class _FolderCardState extends ConsumerState<FolderCard> {
  final _menu = MenuController();

  /// The menu is open: the system's Back closes it, not the page.
  var _menuOpen = false;

  String get _name => widget.folder.split('/').last;
  String get _path => widget.library.pathOf(widget.folder);

  Future<void> _run(FolderAction action) async {
    final l = context.l10n;
    final notifier = ref.read(projectProvider.notifier);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final open = ref.read(projectProvider).path;
    try {
      switch (action) {
        case FolderAction.open:
          widget.onOpen();
          return;
        case FolderAction.show:
          await showInExplorer(_path);
          return;
        case FolderAction.rename:
          final to = await askName(
            context,
            title: l.folderRenameTitle,
            initial: _name,
            check: (name) => folderPath(_path, name),
          );
          if (to == null || p.equals(to, _path)) return;
          // The open project is not moved under the window.
          if (open != null && p.isWithin(_path, open)) {
            messenger?.showSnackBar(SnackBar(content: Text(l.folderHasOpenProject), showCloseIcon: true));
            return;
          }
          await Directory(_path).rename(to);
          notifier.folderMoved(_path, to);
        case FolderAction.delete:
          if (open != null && p.isWithin(_path, open)) {
            messenger?.showSnackBar(SnackBar(content: Text(l.folderHasOpenProject), showCloseIcon: true));
            return;
          }
          final count = widget.library.projectsUnder(widget.folder).length;
          if (!await confirmDelete(
            context,
            title: l.folderDeleteTitle(_name),
            body: count == 0 ? null : l.folderDeleteBody(count),
          )) {
            return;
          }
          await deleteProject(_path);
          notifier.folderDeleted(_path);
      }
    } on Object catch (e, st) {
      ref.read(servicesProvider).appLog.error('folder_action_failed', e, st, {'action': action.name});
      messenger?.showSnackBar(
        SnackBar(
          content: Text(l.projectActionFailed(e is FileSystemException ? (e.osError?.message ?? e.message) : '$e')),
          showCloseIcon: true,
        ),
      );
    }
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final inside = widget.library.projectsUnder(widget.folder);
    final newest = sortProjects([
      for (final e in inside)
        if (e.exists) e,
    ], ProjectOrder.modified).firstOrNull;
    final key = widget.folder;
    MenuItemButton item(FolderAction action, IconData icon, String label) => MenuItemButton(
      key: ValueKey('folder-${action.name}-$key'),
      leadingIcon: Icon(icon),
      onPressed: () => _run(action),
      child: Text(label),
    );
    final facts = Text(
      [
        l.folderProjects(inside.length),
        if (widget.library.foldersIn(widget.folder).isNotEmpty) l.folderHasFolders,
      ].join(' · '),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: theme.textTheme.bodySmall,
    );
    final dots = IconButton(
      key: ValueKey('folder-menu-$key'),
      visualDensity: VisualDensity.compact,
      tooltip: l.folderMenu,
      icon: const Icon(Icons.more_vert, size: 18),
      onPressed: () => _menu.isOpen ? _menu.close() : _menu.open(),
    );
    final Widget body;
    if (widget.list) {
      body = ListTile(
        key: ValueKey('folder-row-$key'),
        onTap: widget.onOpen,
        leading: const SizedBox(width: 44, height: 60, child: Icon(Icons.folder_outlined, size: 36)),
        title: Text(_name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: facts,
        trailing: dots,
      );
    } else {
      body = Card.outlined(
        key: ValueKey('folder-card-$key'),
        clipBehavior: Clip.antiAlias,
        color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.35),
        child: InkWell(
          onTap: widget.onOpen,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (newest != null)
                      Opacity(opacity: 0.55, child: ProjectCover(newest, width: widget.width))
                    else
                      ColoredBox(color: theme.colorScheme.surfaceContainerHighest),
                    Center(child: Icon(Icons.folder, size: 64, color: theme.colorScheme.secondary)),
                    Positioned(top: 2, right: 2, child: dots),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_name, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                    facts,
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return FolderDropTarget(
      library: widget.library,
      folder: widget.folder,
      onChanged: widget.onChanged,
      child: MenuAnchor(
        controller: _menu,
        onOpen: () => setState(() => _menuOpen = true),
        onClose: () => setState(() => _menuOpen = false),
        menuChildren: [
          item(FolderAction.open, Icons.folder_open_outlined, l.open),
          item(FolderAction.rename, Icons.drive_file_rename_outline, l.projectRename),
          if (Platform.isWindows) item(FolderAction.show, Icons.open_in_new, l.showInFolder),
          const Divider(height: 8),
          item(FolderAction.delete, Icons.delete_outline, l.projectDelete),
        ],
        child: PopScope(
          canPop: !_menuOpen,
          onPopInvokedWithResult: (popped, _) {
            if (!popped) _menu.close();
          },
          child: GestureDetector(
            onSecondaryTapUp: (d) => _menu.open(position: d.localPosition),
            onLongPressStart: (d) => _menu.open(position: d.localPosition),
            child: body,
          ),
        ),
      ),
    );
  }
}

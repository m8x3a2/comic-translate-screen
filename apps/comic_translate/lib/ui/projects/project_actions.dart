/// What can be done with one project file from the projects page: open,
/// pin, rename, move into a folder, copy, show in the folder, take off the
/// recent list, delete.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../services/project_files.dart';
import '../../state/app_state.dart';
import '../../state/project.dart';
import '../common/labels.dart';
import '../shell_full/main_screen.dart' show saveCopyOf, showInExplorer;
import 'project_dialogs.dart';

enum ProjectAction { open, pin, rename, move, duplicate, show, forget, delete }

/// Whether [path] is the project the window has open (it is not renamed,
/// moved or deleted under the window).
bool isOpenProject(WidgetRef ref, String path) {
  final open = ref.watch(projectProvider.select((s) => s.path));
  return open != null && p.equals(open, path);
}

/// Whether [path] is pinned at the top of the projects page.
bool isPinnedProject(WidgetRef ref, String path) =>
    ref.watch(settingsProvider.select((s) => s.pinnedProjects.any((x) => p.equals(x, path))));

/// The project's menu around [builder]'s widget: it opens from the dots
/// (the [MenuController] given to [builder]), a right click or a long press.
class ProjectMenu extends ConsumerStatefulWidget {
  const ProjectMenu({
    super.key,
    required this.entry,
    required this.onOpen,
    this.onChanged,
    this.library,
    required this.builder,
  });

  final ProjectEntry entry;
  final VoidCallback onOpen;
  final VoidCallback? onChanged;

  /// The folders a project may move into; null: no moving (the start screen).
  final ProjectLibrary? library;
  final Widget Function(BuildContext context, MenuController menu) builder;

  @override
  ConsumerState<ProjectMenu> createState() => _ProjectMenuState();
}

class _ProjectMenuState extends ConsumerState<ProjectMenu> {
  final _menu = MenuController();

  /// The menu is open: the system's Back closes it, not the page.
  var _menuOpen = false;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final entry = widget.entry;
    final busy = isOpenProject(ref, entry.path);
    final pinned = isPinnedProject(ref, entry.path);
    final base = p.basename(entry.path);
    MenuItemButton item(ProjectAction action, IconData icon, String label, {bool enabled = true}) => MenuItemButton(
      key: ValueKey('project-${action.name}-$base'),
      leadingIcon: Icon(icon),
      onPressed: enabled ? () => _run(action) : null,
      child: Text(label),
    );
    return MenuAnchor(
      controller: _menu,
      onOpen: () => setState(() => _menuOpen = true),
      onClose: () => setState(() => _menuOpen = false),
      menuChildren: [
        if (entry.exists) ...[
          item(ProjectAction.open, Icons.auto_stories_outlined, l.open),
          item(
            ProjectAction.pin,
            pinned ? Icons.push_pin : Icons.push_pin_outlined,
            pinned ? l.projectUnpin : l.projectPin,
          ),
          item(ProjectAction.rename, Icons.drive_file_rename_outline, l.projectRename, enabled: !busy),
          if (widget.library?.root != null)
            item(ProjectAction.move, Icons.drive_file_move_outlined, l.projectMove, enabled: !busy),
          item(ProjectAction.duplicate, Icons.copy_outlined, l.projectDuplicate),
          item(
            ProjectAction.show,
            Platform.isAndroid ? Icons.save_alt : Icons.folder_open_outlined,
            Platform.isAndroid ? l.saveCopy : l.showInFolder,
          ),
        ],
        if (entry.recent != null) item(ProjectAction.forget, Icons.playlist_remove, l.removeFromList),
        if (!entry.exists && pinned) item(ProjectAction.pin, Icons.push_pin, l.projectUnpin),
        if (entry.exists) ...[
          const Divider(height: 8),
          item(ProjectAction.delete, Icons.delete_outline, l.projectDelete, enabled: !busy),
        ],
      ],
      child: PopScope(
        canPop: !_menuOpen,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _menu.close();
        },
        child: GestureDetector(
          onSecondaryTapUp: (d) => _menu.open(position: d.localPosition),
          onLongPressStart: (d) => _menu.open(position: d.localPosition),
          child: widget.builder(context, _menu),
        ),
      ),
    );
  }

  Future<void> _run(ProjectAction action) async {
    final entry = widget.entry;
    final notifier = ref.read(projectProvider.notifier);
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = context.l10n;
    void say(String text) => messenger?.showSnackBar(SnackBar(content: Text(text), showCloseIcon: true));
    try {
      switch (action) {
        case ProjectAction.open:
          widget.onOpen();
          return;
        case ProjectAction.show:
          Platform.isAndroid ? await saveCopyOf(entry.path) : await showInExplorer(entry.path);
          return;
        case ProjectAction.pin:
          final pinned = ref.read(settingsProvider).pinnedProjects.any((x) => p.equals(x, entry.path));
          notifier.pin(entry.path, pinned: !pinned);
        case ProjectAction.forget:
          notifier.forget(entry.path);
        case ProjectAction.rename:
          final to = await askName(
            context,
            title: l.projectRenameTitle,
            initial: entry.name,
            check: (name) => renamedPath(entry.path, name),
          );
          if (to == null || p.equals(to, entry.path)) return;
          await File(entry.path).rename(to);
          notifier.renamed(entry.path, to);
        case ProjectAction.move:
          final library = widget.library!;
          final folder = await askFolder(context, library, current: entry.folder);
          if (folder == null) return;
          final to = await moveProjectFile(entry.path, library.pathOf(folder));
          notifier.renamed(entry.path, to);
          say(l.projectMoved(folder.isEmpty ? l.projectsWindowTitle : folder.split('/').last));
        case ProjectAction.duplicate:
          final to = copyPathOf(entry.path);
          await File(entry.path).copy(to);
          // Next to a project outside the projects folder: the list would
          // not show it otherwise.
          if (entry.folder == null) notifier.remember(to);
          say(l.projectCopied(p.basenameWithoutExtension(to)));
        case ProjectAction.delete:
          if (!await confirmDelete(context, title: l.projectDeleteTitle(entry.name))) return;
          await deleteProject(entry.path);
          notifier.deleted(entry.path);
          say(l.projectDeleted(entry.name));
      }
    } on Object catch (e, st) {
      ref.read(servicesProvider).appLog.error('project_action_failed', e, st, {'action': action.name});
      say(l.projectActionFailed(e is FileSystemException ? (e.osError?.message ?? e.message) : '$e'));
    }
    widget.onChanged?.call();
  }
}

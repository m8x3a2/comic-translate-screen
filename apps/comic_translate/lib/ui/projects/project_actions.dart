/// What can be done with one project file from the projects page: open,
/// rename, copy, show in the folder, take off the recent list, delete.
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

enum ProjectAction { open, rename, duplicate, show, forget, delete }

/// The project's menu around [builder]'s widget: it opens from the dots
/// (the [MenuController] given to [builder]), a right click or a long press.
class ProjectMenu extends ConsumerStatefulWidget {
  const ProjectMenu({super.key, required this.entry, required this.onOpen, this.onChanged, required this.builder});

  final ProjectEntry entry;
  final VoidCallback onOpen;
  final VoidCallback? onChanged;
  final Widget Function(BuildContext context, MenuController menu) builder;

  @override
  ConsumerState<ProjectMenu> createState() => _ProjectMenuState();
}

class _ProjectMenuState extends ConsumerState<ProjectMenu> {
  final _menu = MenuController();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final entry = widget.entry;
    final open = ref.watch(projectProvider.select((s) => s.path));
    // The open project is not renamed or deleted under the window.
    final busy = open != null && p.equals(open, entry.path);
    final base = p.basename(entry.path);
    MenuItemButton item(ProjectAction action, IconData icon, String label, {bool enabled = true}) => MenuItemButton(
      key: ValueKey('project-${action.name}-$base'),
      leadingIcon: Icon(icon),
      onPressed: enabled ? () => _run(action) : null,
      child: Text(label),
    );
    return MenuAnchor(
      controller: _menu,
      menuChildren: [
        if (entry.exists) ...[
          item(ProjectAction.open, Icons.auto_stories_outlined, l.open),
          item(ProjectAction.rename, Icons.drive_file_rename_outline, l.projectRename, enabled: !busy),
          item(ProjectAction.duplicate, Icons.copy_outlined, l.projectDuplicate),
          item(
            ProjectAction.show,
            Platform.isAndroid ? Icons.save_alt : Icons.folder_open_outlined,
            Platform.isAndroid ? l.saveCopy : l.showInFolder,
          ),
        ],
        if (entry.recent != null) item(ProjectAction.forget, Icons.playlist_remove, l.removeFromList),
        if (entry.exists) ...[
          const Divider(height: 8),
          item(ProjectAction.delete, Icons.delete_outline, l.projectDelete, enabled: !busy),
        ],
      ],
      child: GestureDetector(
        onSecondaryTapUp: (d) => _menu.open(position: d.localPosition),
        onLongPressStart: (d) => _menu.open(position: d.localPosition),
        child: widget.builder(context, _menu),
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
        case ProjectAction.forget:
          notifier.forget(entry.path);
        case ProjectAction.rename:
          final to = await _askName(entry);
          if (to == null || p.equals(to, entry.path)) return;
          await File(entry.path).rename(to);
          notifier.renamed(entry.path, to);
        case ProjectAction.duplicate:
          final to = copyPathOf(entry.path);
          await File(entry.path).copy(to);
          // Next to a project outside the projects folder: the list would
          // not show it otherwise.
          final projects = ref.read(servicesProvider).paths.projects.path;
          if (!p.isWithin(projects, to)) notifier.remember(to);
          say(l.projectCopied(p.basenameWithoutExtension(to)));
        case ProjectAction.delete:
          if (!await _confirmDelete(entry)) return;
          await deleteProject(entry.path);
          notifier.forget(entry.path);
          say(l.projectDeleted(entry.name));
      }
    } on Object catch (e, st) {
      ref.read(servicesProvider).appLog.error('project_action_failed', e, st, {'action': action.name});
      say(l.projectActionFailed(e is FileSystemException ? (e.osError?.message ?? e.message) : '$e'));
    }
    widget.onChanged?.call();
  }

  /// The new path the user named [entry], or null.
  Future<String?> _askName(ProjectEntry entry) =>
      showDialog<String>(context: context, builder: (_) => _RenameDialog(entry));

  Future<bool> _confirmDelete(ProjectEntry entry) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l = context.l10n;
        return AlertDialog(
          icon: const Icon(Icons.delete_outline),
          title: Text(l.projectDeleteTitle(entry.name)),
          content: Text(Platform.isWindows ? l.projectDeleteBin : l.projectDeleteForever),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.cancel)),
            FilledButton(
              key: const ValueKey('project-delete-ok'),
              style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
              onPressed: () => Navigator.pop(context, true),
              child: Text(l.delete),
            ),
          ],
        );
      },
    );
    return yes ?? false;
  }
}

/// Asks for the project's new name; pops with its new path. The field is its
/// own: it lives until the dialog has gone, closing animation and all.
class _RenameDialog extends StatefulWidget {
  const _RenameDialog(this.entry);

  final ProjectEntry entry;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _field = TextEditingController(text: widget.entry.name)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.entry.name.length);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final check = renamedPath(widget.entry.path, _field.text);
    final error = switch (check.problem) {
      RenameProblem.empty => l.projectNameEmpty,
      RenameProblem.taken => l.projectNameTaken,
      null => null,
    };
    void done() {
      if (check.path != null) Navigator.pop(context, check.path);
    }

    return AlertDialog(
      title: Text(l.projectRenameTitle),
      content: TextField(
        key: const ValueKey('project-rename-field'),
        controller: _field,
        autofocus: true,
        decoration: InputDecoration(errorText: error),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => done(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('project-rename-ok'),
          onPressed: check.path == null ? null : done,
          child: Text(l.save),
        ),
      ],
    );
  }
}

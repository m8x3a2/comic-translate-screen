/// The small windows of the projects page: a name (project or folder), the
/// folder to move a project into, a yes before deleting.
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../services/project_files.dart';
import '../common/labels.dart';

/// Asks for a name; [check] gives the path it would make or the problem.
/// Returns that path, or null.
Future<String?> askName(
  BuildContext context, {
  required String title,
  String initial = '',
  required ({String? path, RenameProblem? problem}) Function(String name) check,
}) => showDialog<String>(
  context: context,
  builder: (_) => _NameDialog(title: title, initial: initial, check: check),
);

/// The field is the dialog's own: it lives until the dialog has gone,
/// closing animation and all.
class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.title, required this.initial, required this.check});

  final String title;
  final String initial;
  final ({String? path, RenameProblem? problem}) Function(String name) check;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _field = TextEditingController(text: widget.initial)
    ..selection = TextSelection(baseOffset: 0, extentOffset: widget.initial.length);

  @override
  void dispose() {
    _field.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final check = widget.check(_field.text);
    final error = switch (check.problem) {
      RenameProblem.empty => _field.text.isEmpty && widget.initial.isEmpty ? null : l.projectNameEmpty,
      RenameProblem.taken => l.projectNameTaken,
      null => null,
    };
    void done() {
      if (check.path != null) Navigator.pop(context, check.path);
    }

    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: const ValueKey('project-name-field'),
        controller: _field,
        autofocus: true,
        decoration: InputDecoration(errorText: error),
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => done(),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('project-name-ok'),
          onPressed: check.path == null ? null : done,
          child: Text(l.save),
        ),
      ],
    );
  }
}

/// A yes before deleting: [title], what is in it ([body]) and whether it
/// can be brought back (Windows: the Recycle Bin).
Future<bool> confirmDelete(BuildContext context, {required String title, String? body}) async {
  final yes = await showDialog<bool>(
    context: context,
    builder: (context) {
      final l = context.l10n;
      return AlertDialog(
        icon: const Icon(Icons.delete_outline),
        title: Text(title),
        content: Text([?body, Platform.isWindows ? l.projectDeleteBin : l.projectDeleteForever].join('\n\n')),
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

/// The folder of [library] to move a project into ('' the projects folder
/// itself); [current] is where it is now. A new folder can be made on the
/// way. Null: not moved.
Future<String?> askFolder(BuildContext context, ProjectLibrary library, {String? current}) => showDialog<String>(
  context: context,
  builder: (_) => _FolderDialog(library: library, current: current),
);

class _FolderDialog extends StatefulWidget {
  const _FolderDialog({required this.library, this.current});

  final ProjectLibrary library;
  final String? current;

  @override
  State<_FolderDialog> createState() => _FolderDialogState();
}

class _FolderDialogState extends State<_FolderDialog> {
  late final _folders = [...widget.library.folders];
  late String _picked = widget.current ?? '';

  Future<void> _newFolder() async {
    final l = context.l10n;
    final parent = widget.library.pathOf(_picked);
    final path = await askName(
      context,
      title: l.folderNewTitle,
      check: (name) => folderPath(parent, name, inside: true),
    );
    if (path == null || !mounted) return;
    await Directory(path).create(recursive: true);
    final folder = [if (_picked.isNotEmpty) _picked, p.basename(path)].join('/');
    setState(() {
      _folders
        ..add(folder)
        ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
      _picked = folder;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    // The tree in order: each folder right after the one it is in.
    final ordered = <String>[];
    void add(String parent) {
      for (final f in _folders.where((f) => parentOf(f) == parent)) {
        ordered.add(f);
        add(f);
      }
    }

    add('');
    Widget row(String folder) {
      final depth = folder.isEmpty ? 0 : folder.split('/').length;
      final name = folder.isEmpty ? l.projectsWindowTitle : folder.split('/').last;
      final here = folder == widget.current;
      return ListTile(
        key: ValueKey('move-to-${folder.isEmpty ? '/' : folder}'),
        dense: true,
        selected: folder == _picked,
        contentPadding: EdgeInsets.only(left: 8.0 + depth * 20, right: 8),
        leading: Icon(folder.isEmpty ? Icons.home_outlined : Icons.folder_outlined),
        title: Text(name),
        subtitle: here ? Text(l.folderHere, style: theme.textTheme.bodySmall) : null,
        onTap: () => setState(() => _picked = folder),
      );
    }

    return AlertDialog(
      title: Text(l.projectMoveTitle),
      content: SizedBox(width: 420, height: 360, child: ListView(children: [row(''), for (final f in ordered) row(f)])),
      actions: [
        TextButton.icon(
          key: const ValueKey('move-new-folder'),
          icon: const Icon(Icons.create_new_folder_outlined),
          label: Text(l.folderNew),
          onPressed: _newFolder,
        ),
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('move-ok'),
          onPressed: _picked == widget.current ? null : () => Navigator.pop(context, _picked),
          child: Text(l.projectMoveButton),
        ),
      ],
    );
  }
}

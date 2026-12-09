/// Android has no "Save as" picker that gives a path to keep saving into:
/// the project goes into the program's projects folder, or a folder of it
/// (the owner's wish of 2026-12-09: projects sorted into folders), under a
/// name the user gives.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../services/project_files.dart';
import '../common/labels.dart';
import 'project_dialogs.dart';

/// The path to save the project to in [projectsDir] ([suggested] as the
/// name, [current] the project's own path, kept when the name is its own);
/// null: not saved.
Future<String?> askProjectPath(
  BuildContext context, {
  required String projectsDir,
  required String suggested,
  String? current,
}) => showDialog<String>(
  context: context,
  builder: (_) => _SaveDialog(projectsDir: projectsDir, suggested: suggested, current: current),
);

class _SaveDialog extends StatefulWidget {
  const _SaveDialog({required this.projectsDir, required this.suggested, this.current});

  final String projectsDir;
  final String suggested;
  final String? current;

  @override
  State<_SaveDialog> createState() => _SaveDialogState();
}

class _SaveDialogState extends State<_SaveDialog> {
  late final _name = TextEditingController(text: safeFileStem(widget.suggested));
  late List<String> _folders = _read();
  late String _folder = _folderOf(widget.current);

  List<String> _read() {
    Directory(widget.projectsDir).createSync(recursive: true);
    return listProjectsNow(recent: const [], projectsDir: widget.projectsDir).folders;
  }

  /// The folder [path] is in, when it is one of the projects folder's.
  String _folderOf(String? path) {
    if (path == null) return '';
    final dir = p.dirname(path);
    if (!p.isWithin(widget.projectsDir, dir)) return '';
    return p.split(p.relative(dir, from: widget.projectsDir)).join('/');
  }

  String get _dir => _folder.isEmpty ? widget.projectsDir : p.joinAll([widget.projectsDir, ..._folder.split('/')]);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? _path() {
    final stem = safeFileStem(_name.text.trim());
    if (_name.text.trim().isEmpty || stem.isEmpty) return null;
    final own = p.join(_dir, '$stem${ProjectFile.extension}');
    // Saving under its own name again; another project is not written over.
    if (widget.current != null && p.equals(own, widget.current!)) return own;
    return freePathIn(_dir, stem);
  }

  Future<void> _newFolder() async {
    final l = context.l10n;
    final path = await askName(context, title: l.folderNewTitle, check: (n) => folderPath(_dir, n, inside: true));
    if (path == null || !mounted) return;
    await Directory(path).create(recursive: true);
    final made = [if (_folder.isNotEmpty) _folder, p.basename(path)].join('/');
    setState(() {
      _folders = _read();
      _folder = made;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final path = _path();
    return AlertDialog(
      title: Text(l.projectSaveTitle),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('save-project-name'),
              controller: _name,
              autofocus: true,
              decoration: InputDecoration(labelText: l.projectNameTitle),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) {
                if (path != null) Navigator.pop(context, path);
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  // A plain dropdown: its value follows a folder made just now.
                  child: InputDecorator(
                    decoration: InputDecoration(labelText: l.projectSaveFolder, isDense: true),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        key: const ValueKey('save-project-folder'),
                        value: _folder,
                        isExpanded: true,
                        isDense: true,
                        items: [
                          DropdownMenuItem(value: '', child: Text(l.projectsWindowTitle)),
                          for (final f in _folders)
                            DropdownMenuItem(
                              value: f,
                              child: Text(
                                [l.projectsWindowTitle, ...f.split('/')].join(' / '),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (v) => setState(() => _folder = v ?? ''),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('save-project-new-folder'),
                  tooltip: l.folderNew,
                  icon: const Icon(Icons.create_new_folder_outlined),
                  onPressed: _newFolder,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(l.projectNameHelp, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('save-project-ok'),
          onPressed: path == null ? null : () => Navigator.pop(context, path),
          child: Text(l.save),
        ),
      ],
    );
  }
}

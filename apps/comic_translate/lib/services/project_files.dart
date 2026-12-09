/// The project files the projects page shows and changes: the recent ones
/// and every project in the program's projects folder (a project that fell
/// off the recent list is not lost from sight).
library;

import 'dart:io';
import 'dart:isolate';

import 'package:ct_core/ct_core.dart';
import 'package:path/path.dart' as p;

/// One project file as the page lists it.
class ProjectEntry {
  const ProjectEntry({required this.path, this.modified, this.bytes = 0, this.recent});

  final String path;

  /// Null when the file is gone.
  final DateTime? modified;
  final int bytes;

  /// The place in the recent list (0 = last opened); null when not in it.
  final int? recent;

  bool get exists => modified != null;
  String get name => p.basenameWithoutExtension(path);
}

/// The recent projects (in their order) and then the other projects of
/// [projectsDir]; read in another isolate (a folder of a few hundred
/// projects is stat-ed without stopping the window).
Future<List<ProjectEntry>> listProjects({required List<String> recent, String? projectsDir}) =>
    Isolate.run(() => listProjectsNow(recent: recent, projectsDir: projectsDir));

List<ProjectEntry> listProjectsNow({required List<String> recent, String? projectsDir}) {
  final entries = <ProjectEntry>[];
  final seen = <String>{};
  ProjectEntry entryOf(String path, int? place) {
    try {
      final stat = File(path).statSync();
      if (stat.type == FileSystemEntityType.file) {
        return ProjectEntry(path: path, modified: stat.modified, bytes: stat.size, recent: place);
      }
    } on FileSystemException {
      // Gone.
    }
    return ProjectEntry(path: path, recent: place);
  }

  for (final (i, path) in recent.indexed) {
    if (seen.add(p.canonicalize(path))) entries.add(entryOf(path, i));
  }
  final dir = projectsDir == null ? null : Directory(projectsDir);
  if (dir != null && dir.existsSync()) {
    try {
      for (final file in dir.listSync().whereType<File>()) {
        if (p.extension(file.path).toLowerCase() != ProjectFile.extension) continue;
        if (seen.add(p.canonicalize(file.path))) entries.add(entryOf(file.path, null));
      }
    } on FileSystemException {
      // The recent ones still show.
    }
  }
  return entries;
}

/// How the page orders the projects.
enum ProjectOrder { recent, modified, name, size }

List<ProjectEntry> sortProjects(List<ProjectEntry> entries, ProjectOrder order) {
  int byModified(ProjectEntry a, ProjectEntry b) => (b.modified ?? DateTime(0)).compareTo(a.modified ?? DateTime(0));
  int byName(ProjectEntry a, ProjectEntry b) => a.name.toLowerCase().compareTo(b.name.toLowerCase());
  final sorted = [...entries];
  sorted.sort(switch (order) {
    // The recent ones as they were opened, then the rest newest first.
    ProjectOrder.recent => (a, b) => switch ((a.recent, b.recent)) {
      (final int x, final int y) => x.compareTo(y),
      (int(), null) => -1,
      (null, int()) => 1,
      _ => byModified(a, b),
    },
    ProjectOrder.modified => byModified,
    ProjectOrder.name => byName,
    ProjectOrder.size => (a, b) => b.bytes.compareTo(a.bytes),
  });
  return sorted;
}

/// The entries whose name or folder holds [query] (any case).
List<ProjectEntry> findProjects(List<ProjectEntry> entries, String query) {
  final q = query.trim().toLowerCase();
  if (q.isEmpty) return entries;
  return [
    for (final e in entries)
      if (e.path.toLowerCase().contains(q)) e,
  ];
}

/// Why a project could not be renamed.
enum RenameProblem { empty, taken }

/// The new path of [path] named [name]; a problem when there is none.
({String? path, RenameProblem? problem}) renamedPath(String path, String name) {
  if (name.trim().isEmpty) return (path: null, problem: RenameProblem.empty);
  final stem = safeFileStem(name.trim());
  if (stem.isEmpty) return (path: null, problem: RenameProblem.empty);
  final to = p.join(p.dirname(path), '$stem${ProjectFile.extension}');
  if (p.equals(to, path)) return (path: to, problem: null);
  // Only the case changes: the same file on Windows.
  if (to.toLowerCase() != path.toLowerCase() && File(to).existsSync()) {
    return (path: null, problem: RenameProblem.taken);
  }
  return (path: to, problem: null);
}

/// A free path for a copy of [path] next to it: "name (2)", "name (3)"…
String copyPathOf(String path) {
  final dir = p.dirname(path);
  final stem = p.basenameWithoutExtension(path).replaceFirst(RegExp(r' \(\d+\)$'), '');
  for (var n = 2; ; n++) {
    final to = p.join(dir, '$stem ($n)${ProjectFile.extension}');
    if (!File(to).existsSync()) return to;
  }
}

/// What the projects page deletes with (tests put the file nowhere, not
/// in the Recycle Bin).
Future<bool> Function(String path) deleteProject = deleteProjectFile;

/// Deletes the project file [path]: on Windows into the Recycle Bin (it can
/// be put back), elsewhere for good. True when it went to the bin.
Future<bool> deleteProjectFile(String path) async {
  if (Platform.isWindows) {
    // The path goes in the environment: nothing in it is read as a command.
    final result = await Process.run(
      'powershell.exe',
      [
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        r'Add-Type -AssemblyName Microsoft.VisualBasic; '
            r"[Microsoft.VisualBasic.FileIO.FileSystem]::DeleteFile($env:CTS_DELETE, 'OnlyErrorDialogs', 'SendToRecycleBin')",
      ],
      environment: {'CTS_DELETE': path},
    );
    if (result.exitCode == 0 && !File(path).existsSync()) return true;
  }
  await File(path).delete();
  return false;
}

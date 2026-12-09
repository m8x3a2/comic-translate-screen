/// The project files the projects page shows and changes: the recent ones
/// and every project in the program's projects folder and its subfolders (a
/// project that fell off the recent list is not lost from sight; the user
/// sorts projects into folders, the owner's wish of 2026-12-09).
library;

import 'dart:io';
import 'dart:isolate';

import 'package:ct_core/ct_core.dart';
import 'package:path/path.dart' as p;

/// One project file as the page lists it.
class ProjectEntry {
  const ProjectEntry({required this.path, this.modified, this.bytes = 0, this.recent, this.folder});

  final String path;

  /// Null when the file is gone.
  final DateTime? modified;
  final int bytes;

  /// The place in the recent list (0 = last opened); null when not in it.
  final int? recent;

  /// Its folder inside the projects folder ('' the projects folder itself,
  /// `a/b` a subfolder); null when it is elsewhere.
  final String? folder;

  bool get exists => modified != null;
  String get name => p.basenameWithoutExtension(path);
}

/// The projects and the folders of the projects folder.
class ProjectLibrary {
  const ProjectLibrary({required this.projects, this.folders = const [], this.root});

  final List<ProjectEntry> projects;

  /// Every subfolder of [root], relative (`a`, `a/b`), sorted.
  final List<String> folders;
  final String? root;

  /// The folders right inside [folder] ('' the projects folder).
  List<String> foldersIn(String folder) => [
    for (final f in folders)
      if (parentOf(f) == folder) f,
  ];

  /// The projects right inside [folder]; the projects folder itself also
  /// shows the recent ones kept elsewhere.
  List<ProjectEntry> projectsIn(String folder) => [
    for (final e in projects)
      if (e.folder == folder || (folder.isEmpty && e.folder == null)) e,
  ];

  /// The projects inside [folder] and its subfolders.
  List<ProjectEntry> projectsUnder(String folder) => [
    for (final e in projects)
      if (e.folder != null && (e.folder == folder || e.folder!.startsWith('$folder/'))) e,
  ];

  /// The path of [folder] on disk.
  String pathOf(String folder) => folder.isEmpty ? root! : p.joinAll([root!, ...folder.split('/')]);
}

/// The folder [folder] is in ('' for a top one).
String parentOf(String folder) {
  final i = folder.lastIndexOf('/');
  return i < 0 ? '' : folder.substring(0, i);
}

/// The recent projects (in their order), the [also] ones (pinned, kept
/// elsewhere), then the other projects of [projectsDir] and its subfolders;
/// read in another isolate (a folder of a few hundred projects is gone
/// through without stopping the window).
Future<ProjectLibrary> listProjects({
  required List<String> recent,
  List<String> also = const [],
  String? projectsDir,
}) => Isolate.run(() => listProjectsNow(recent: recent, also: also, projectsDir: projectsDir));

ProjectLibrary listProjectsNow({required List<String> recent, List<String> also = const [], String? projectsDir}) {
  final entries = <ProjectEntry>[];
  final folders = <String>[];
  final seen = <String>{};
  final root = projectsDir == null ? null : p.normalize(p.absolute(projectsDir));
  String? folderOf(String path) {
    if (root == null) return null;
    final dir = p.dirname(p.normalize(p.absolute(path)));
    if (p.equals(dir, root)) return '';
    if (!p.isWithin(root, dir)) return null;
    return p.split(p.relative(dir, from: root)).join('/');
  }

  ProjectEntry entryOf(String path, int? place) {
    try {
      final stat = File(path).statSync();
      if (stat.type == FileSystemEntityType.file) {
        return ProjectEntry(
          path: path,
          modified: stat.modified,
          bytes: stat.size,
          recent: place,
          folder: folderOf(path),
        );
      }
    } on FileSystemException {
      // Gone.
    }
    return ProjectEntry(path: path, recent: place, folder: folderOf(path));
  }

  for (final (i, path) in recent.indexed) {
    if (seen.add(p.canonicalize(path))) entries.add(entryOf(path, i));
  }
  for (final path in also) {
    if (seen.add(p.canonicalize(path))) entries.add(entryOf(path, null));
  }
  final dir = root == null ? null : Directory(root);
  if (dir != null && dir.existsSync()) {
    try {
      for (final e in dir.listSync(recursive: true, followLinks: false)) {
        if (e is Directory) {
          folders.add(p.split(p.relative(e.path, from: root)).join('/'));
        } else if (e is File && p.extension(e.path).toLowerCase() == ProjectFile.extension) {
          if (seen.add(p.canonicalize(e.path))) entries.add(entryOf(e.path, null));
        }
      }
    } on FileSystemException {
      // The recent ones still show.
    }
  }
  folders.sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return ProjectLibrary(projects: entries, folders: folders, root: root);
}

/// How the page orders the projects.
enum ProjectOrder { recent, modified, name, size }

/// [entries] in [order] ([reverse]: the other way round, oldest or Z
/// first); the [pinned] ones first, in the order pinned, either way.
List<ProjectEntry> sortProjects(
  List<ProjectEntry> entries,
  ProjectOrder order, {
  List<String> pinned = const [],
  bool reverse = false,
}) {
  int byModified(ProjectEntry a, ProjectEntry b) => (b.modified ?? DateTime(0)).compareTo(a.modified ?? DateTime(0));
  int byName(ProjectEntry a, ProjectEntry b) => a.name.toLowerCase().compareTo(b.name.toLowerCase());
  int pin(ProjectEntry e) {
    final i = pinned.indexWhere((x) => p.equals(x, e.path));
    return i < 0 ? pinned.length : i;
  }

  final by = switch (order) {
    // The recent ones as they were opened, then the rest newest first.
    ProjectOrder.recent => (ProjectEntry a, ProjectEntry b) => switch ((a.recent, b.recent)) {
      (final int x, final int y) => x.compareTo(y),
      (int(), null) => -1,
      (null, int()) => 1,
      _ => byModified(a, b),
    },
    ProjectOrder.modified => byModified,
    ProjectOrder.name => byName,
    ProjectOrder.size => (ProjectEntry a, ProjectEntry b) => b.bytes.compareTo(a.bytes),
  };
  return [...entries]..sort((a, b) {
    final pins = pin(a).compareTo(pin(b));
    return pins != 0 ? pins : (reverse ? by(b, a) : by(a, b));
  });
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

/// Why a project or a folder could not get a name.
enum RenameProblem { empty, taken }

/// The new path of [path] named [name]; a problem when there is none.
({String? path, RenameProblem? problem}) renamedPath(String path, String name) {
  if (name.trim().isEmpty) return (path: null, problem: RenameProblem.empty);
  final stem = safeFileStem(name.trim());
  final to = p.join(p.dirname(path), '$stem${ProjectFile.extension}');
  return _free(path, to);
}

/// The new path of the folder [path] named [name] (or of a new folder named
/// [name] inside [path] when [inside]).
({String? path, RenameProblem? problem}) folderPath(String path, String name, {bool inside = false}) {
  if (name.trim().isEmpty) return (path: null, problem: RenameProblem.empty);
  final stem = safeFileStem(name.trim(), fallback: 'folder');
  if (inside) {
    final to = p.join(path, stem);
    return FileSystemEntity.typeSync(to) == FileSystemEntityType.notFound
        ? (path: to, problem: null)
        : (path: null, problem: RenameProblem.taken);
  }
  return _free(path, p.join(p.dirname(path), stem));
}

({String? path, RenameProblem? problem}) _free(String path, String to) {
  if (p.equals(to, path)) return (path: to, problem: null);
  // Only the case changes: the same file on Windows.
  if (to.toLowerCase() != path.toLowerCase() && FileSystemEntity.typeSync(to) != FileSystemEntityType.notFound) {
    return (path: null, problem: RenameProblem.taken);
  }
  return (path: to, problem: null);
}

/// A free path for [stem] in [dir]: "name", then "name (2)", "name (3)"…
String freePathIn(String dir, String stem) {
  var to = p.join(dir, '$stem${ProjectFile.extension}');
  for (var n = 2; File(to).existsSync(); n++) {
    to = p.join(dir, '$stem ($n)${ProjectFile.extension}');
  }
  return to;
}

/// A free path for a copy of [path] next to it: "name (2)", "name (3)"…
String copyPathOf(String path) =>
    freePathIn(p.dirname(path), p.basenameWithoutExtension(path).replaceFirst(RegExp(r' \(\d+\)$'), ''));

/// Moves the project [path] into the folder [dir] (a free name there);
/// its new path. Another drive: copied, then deleted.
Future<String> moveProjectFile(String path, String dir) async {
  if (p.equals(p.dirname(path), dir)) return path;
  final to = freePathIn(dir, p.basenameWithoutExtension(path));
  await Directory(dir).create(recursive: true);
  try {
    await File(path).rename(to);
  } on FileSystemException {
    await File(path).copy(to);
    await File(path).delete();
  }
  return to;
}

/// [path] after the folder [from] became [to] ([path] itself when it was
/// not inside).
String movedWith(String path, String from, String to) {
  if (!p.isWithin(from, path)) return path;
  return p.join(to, p.relative(path, from: from));
}

/// What the projects page deletes with (tests put the file nowhere, not
/// in the Recycle Bin).
Future<bool> Function(String path) deleteProject = deleteProjectFile;

/// Deletes the project file or folder [path]: on Windows into the Recycle
/// Bin (it can be put back), elsewhere for good. True when it went to the
/// bin.
Future<bool> deleteProjectFile(String path) async {
  final folder = FileSystemEntity.isDirectorySync(path);
  if (Platform.isWindows) {
    // The path goes in the environment: nothing in it is read as a command.
    final result = await Process.run(
      'powershell.exe',
      [
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        'Add-Type -AssemblyName Microsoft.VisualBasic; '
            "[Microsoft.VisualBasic.FileIO.FileSystem]::${folder ? 'DeleteDirectory' : 'DeleteFile'}"
            r"($env:CTS_DELETE, 'OnlyErrorDialogs', 'SendToRecycleBin')",
      ],
      environment: {'CTS_DELETE': path},
    );
    if (result.exitCode == 0 && FileSystemEntity.typeSync(path) == FileSystemEntityType.notFound) return true;
  }
  folder ? await Directory(path).delete(recursive: true) : await File(path).delete();
  return false;
}

/// The program's data in a folder of the user's choice (Settings → About;
/// the owner's wish of 2026-12-09: one folder of their own, seen in
/// Explorer, for everything the program downloads and keeps).
///
/// The data are copied while the program runs, the standard folder notes the
/// new one ([AppPaths.locationFileName]), the program starts again from it,
/// and the folder the data came from loses its program entries at that
/// start ([finishDataFolderMove]). A copy cut off leaves everything as it was.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:path/path.dart' as p;

import 'uninstall.dart';

/// Why [to] cannot take the data of [from]; null when it can.
enum DataFolderProblem {
  /// The same folder.
  same,

  /// One folder inside the other.
  nested,

  /// Not a folder that can be written to.
  notWritable,
}

/// What a move to a folder would be.
class DataFolderPlan {
  const DataFolderPlan({required this.entries, required this.bytes, required this.existing});

  /// The program's entries of the current folder that are copied.
  final List<String> entries;
  final int bytes;

  /// The new folder already holds the program's data (settings): they are
  /// taken as they are, nothing is copied.
  final bool existing;
}

DataFolderProblem? checkDataFolder(String from, String to) {
  final a = p.normalize(p.absolute(from)), b = p.normalize(p.absolute(to));
  if (p.equals(a, b)) return DataFolderProblem.same;
  if (p.isWithin(a, b) || p.isWithin(b, a)) return DataFolderProblem.nested;
  try {
    Directory(b).createSync(recursive: true);
    final probe = File(p.join(b, '.cts_write_probe'))..writeAsStringSync('ok');
    probe.deleteSync();
  } on FileSystemException {
    return DataFolderProblem.notWritable;
  }
  return null;
}

/// The program's entries of [dir] (as [programDataEntries] names them),
/// but those that are or hold a folder of [keep] (the models folder in use,
/// set apart from the data: it stays where it is).
List<String> programEntriesOf(Directory dir, {List<String> keep = const []}) => [
  if (dir.existsSync())
    for (final e in dir.listSync(followLinks: false))
      if (isProgramEntry(p.basename(e.path)) && !keep.any((k) => p.equals(k, e.path) || p.isWithin(e.path, k))) e.path,
];

/// What moving the data of [from] to [to] copies.
/// [standard]'s note may name [to] as the folder still to be emptied (data
/// moved away and back before it was): then its data are old, and copied
/// over.
DataFolderPlan planDataFolderMove(String from, String to, {String? standard, List<String> keep = const []}) {
  final old = standard == null ? null : AppPaths.readLocation(standard).previous;
  final stale = old != null && p.equals(old, to);
  if (!stale && File(p.join(to, 'settings.json')).existsSync()) {
    return const DataFolderPlan(entries: [], bytes: 0, existing: true);
  }
  final entries = programEntriesOf(Directory(from), keep: keep);
  var bytes = 0;
  for (final e in entries) {
    bytes += _sizeOf(e);
  }
  return DataFolderPlan(entries: entries, bytes: bytes, existing: false);
}

int _sizeOf(String path) {
  final type = FileSystemEntity.typeSync(path, followLinks: false);
  if (type == FileSystemEntityType.file) return File(path).lengthSync();
  if (type != FileSystemEntityType.directory) return 0;
  var total = 0;
  for (final f in Directory(path).listSync(recursive: true, followLinks: false)) {
    if (f is File) total += f.lengthSync();
  }
  return total;
}

/// Copies the program's data of [from] into [to] and notes [to] in the
/// standard folder [standard]: the program reads it from the next start.
/// [progress] gets the bytes copied so far. When [to] is [standard], the
/// note goes (the standard folder needs none).
Future<void> moveDataFolder({
  required String from,
  required String to,
  required String standard,
  List<String> keep = const [],
  void Function(int copied)? progress,
}) async {
  final plan = planDataFolderMove(from, to, standard: standard, keep: keep);
  if (!plan.existing) {
    var copied = 0;
    for (final entry in plan.entries) {
      final target = p.join(to, p.basename(entry));
      if (FileSystemEntity.isDirectorySync(entry)) {
        await for (final f in Directory(entry).list(recursive: true, followLinks: false)) {
          if (f is! File) continue;
          final out = File(p.join(target, p.relative(f.path, from: entry)));
          await out.parent.create(recursive: true);
          await f.copy(out.path);
          copied += await out.length();
          progress?.call(copied);
        }
      } else {
        await File(entry).copy(target);
        copied += await File(target).length();
        progress?.call(copied);
      }
    }
  }
  final home = p.equals(p.normalize(to), p.normalize(standard));
  AppPaths.writeLocation(standard, root: home ? null : to, previous: plan.existing ? null : from);
}

/// At start: empties the folder the data were moved from (its program
/// entries but the folders of [keep]; the standard folder keeps the note),
/// then forgets it. What cannot go yet (a file still open) is tried again
/// next start. Returns the entries removed.
Future<int> finishDataFolderMove(
  AppPaths paths, {
  required String standard,
  List<String> keep = const [],
  EventLog? log,
}) async {
  final note = AppPaths.readLocation(standard);
  final previous = note.previous;
  if (previous == null) return 0;
  // Never the folder in use, and never one the data are in now.
  if (p.equals(p.normalize(previous), p.normalize(paths.root.path)) || p.isWithin(previous, paths.root.path)) {
    AppPaths.writeLocation(standard, root: note.root);
    return 0;
  }
  var removed = 0, left = 0;
  for (final entry in programEntriesOf(Directory(previous), keep: keep)) {
    try {
      await FileSystemEntity.isDirectory(entry) ? Directory(entry).delete(recursive: true) : File(entry).delete();
      removed++;
    } on FileSystemException catch (e) {
      left++;
      log?.warn('data_folder_old_left', {'entry': p.basename(entry), 'error': e.osError?.message ?? e.message});
    }
  }
  if (left == 0) AppPaths.writeLocation(standard, root: note.root);
  log?.info('data_folder_moved', {'removed': removed, 'left': left});
  return removed;
}

/// Some of the program's data in a folder of the user's choice (Settings →
/// About; the owner's wishes of 2026-12-09: "one folder of my own, seen in
/// Explorer"; "choose what to move: what is not chosen keeps working in the
/// program's folder and goes with the program"). The data come in groups
/// ([DataGroup]): projects, models, the user's files, the history, the
/// settings, the service files.
///
/// A move copies the groups that change place while the program runs, the
/// standard folder notes the chosen folder, its groups and what is left to
/// delete ([AppPaths.locationFileName]), the program starts again, and the
/// copies left behind go at that start ([finishDataMove]). A copy cut off
/// leaves everything as it was.
library;

import 'dart:io';
import 'dart:isolate';

import 'package:ct_core/ct_core.dart';
import 'package:path/path.dart' as p;

/// Why a folder cannot take the program's data; null when it can.
enum DataFolderProblem {
  /// The program's own folder.
  same,

  /// One folder inside the other.
  nested,

  /// Not a folder that can be written to.
  notWritable,
}

DataFolderProblem? checkDataFolder(String standard, String to) {
  final a = p.normalize(p.absolute(standard)), b = p.normalize(p.absolute(to));
  if (p.equals(a, b)) return DataFolderProblem.same;
  if (p.isWithin(a, b) || p.isWithin(b, a)) return DataFolderProblem.nested;
  try {
    Directory(b).createSync(recursive: true);
  } on FileSystemException {
    return DataFolderProblem.notWritable;
  }
  return AppPaths.canWrite(b) ? null : DataFolderProblem.notWritable;
}

/// The entries of [group] in [dir] (full paths), but those that are or hold
/// a folder of [keep] (the models folder set apart: it stays where it is).
List<String> groupEntriesIn(String dir, DataGroup group, {List<String> keep = const []}) => [
  if (Directory(dir).existsSync())
    for (final e in Directory(dir).listSync(followLinks: false))
      if (group.holds(p.basename(e.path)) && !keep.any((k) => p.equals(k, e.path) || p.isWithin(e.path, k))) e.path,
];

/// One group that changes place.
class GroupMove {
  const GroupMove({
    required this.group,
    required this.from,
    required this.to,
    required this.entries,
    required this.bytes,
    required this.existing,
  });

  final DataGroup group;
  final String from;
  final String to;

  /// Its entries in [from] that are copied.
  final List<String> entries;
  final int bytes;

  /// [to] already holds entries of the group (the program installed again):
  /// they stay, what comes is added next to them.
  final bool existing;
}

/// What a move would be.
class DataMovePlan {
  const DataMovePlan({required this.moves, required this.place, required this.groups});

  final List<GroupMove> moves;

  /// The chosen folder after the move; null: none.
  final String? place;
  final Set<DataGroup> groups;

  int get bytes => moves.fold(0, (sum, m) => sum + m.bytes);
}

/// The size of [group] where it is now (the models set apart in [keep]: 0).
int groupSize(AppPaths paths, DataGroup group, {List<String> keep = const []}) =>
    groupEntriesIn(paths.folderOfGroup(group), group, keep: keep).fold(0, (sum, e) => sum + _sizeOf(e));

/// The size of each group where it is now, gone through in another isolate
/// (folders of models and projects without stopping the window).
Future<Map<DataGroup, int>> groupSizes(AppPaths paths, {List<String> keep = const []}) =>
    Isolate.run(() => {for (final g in DataGroup.values) g: groupSize(paths, g, keep: keep)});

/// What putting [groups] in [place] (none: everything back in the program's
/// folder) moves from where the data are now.
DataMovePlan planDataMove(
  AppPaths paths, {
  String? place,
  required Set<DataGroup> groups,
  List<String> keep = const [],
}) {
  final there = place == null || groups.isEmpty ? null : p.normalize(p.absolute(place));
  final moves = <GroupMove>[];
  for (final group in DataGroup.values) {
    final from = paths.folderOfGroup(group);
    final to = there != null && groups.contains(group) ? there : paths.root.path;
    if (p.equals(from, to)) continue;
    final entries = groupEntriesIn(from, group, keep: keep);
    moves.add(
      GroupMove(
        group: group,
        from: from,
        to: to,
        entries: entries,
        bytes: entries.fold(0, (sum, e) => sum + _sizeOf(e)),
        existing: groupEntriesIn(to, group).isNotEmpty,
      ),
    );
  }
  return DataMovePlan(moves: moves, place: there, groups: there == null ? const {} : {...groups});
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

/// The groups whose files are the user's own work: a file of the same name
/// already there is kept, and the one that comes gets a free name next to
/// it. In the other groups the one there wins (the program installed again
/// takes its old settings and history).
const _keepBoth = {DataGroup.projects, DataGroup.userFiles};

/// Copies what [plan] moves and notes the result in the standard folder:
/// the program reads it from the next start, and deletes the copies left
/// behind then. [progress] gets the bytes copied so far.
Future<void> moveData(AppPaths paths, DataMovePlan plan, {void Function(int copied)? progress}) async {
  var copied = 0;
  for (final move in plan.moves) {
    for (final entry in move.entries) {
      final target = p.join(move.to, p.basename(entry));
      if (FileSystemEntity.isDirectorySync(entry)) {
        await for (final f in Directory(entry).list(recursive: true, followLinks: false)) {
          if (f is! File) continue;
          copied += await _copyTo(f, p.join(target, p.relative(f.path, from: entry)), move.group);
          progress?.call(copied);
        }
      } else {
        copied += await _copyTo(File(entry), target, move.group);
        progress?.call(copied);
      }
    }
  }
  final note = AppPaths.readLocation(paths.standard);
  AppPaths.writeLocation(
    paths.standard,
    root: plan.place,
    groups: plan.groups,
    cleanup: {...note.cleanup, for (final move in plan.moves) ...move.entries}.toList(),
  );
}

/// Copies [file] to [to] as [_keepBoth] says; the bytes copied.
Future<int> _copyTo(File file, String to, DataGroup group) async {
  var target = to;
  if (File(target).existsSync()) {
    if (!_keepBoth.contains(group)) return 0;
    final dir = p.dirname(to), stem = p.basenameWithoutExtension(to), ext = p.extension(to);
    for (var n = 2; File(target).existsSync(); n++) {
      target = p.join(dir, '$stem ($n)$ext');
    }
  }
  await Directory(p.dirname(target)).create(recursive: true);
  await file.copy(target);
  return file.lengthSync();
}

/// The entries of the data that are not where [paths] has them now (a
/// group moved): the copies a move left behind ([DataLocation.cleanup]) and
/// the program folder's own entries of the groups now in the chosen folder.
List<String> formerEntries(AppPaths paths, DataLocation note) => {
  ...note.cleanup,
  if (paths.place != null)
    for (final g in paths.moved)
      for (final name in g.entries)
        if (!name.endsWith('*')) p.join(paths.root.path, name),
}.toList();

/// Where [path] is now when it was inside one of the [former] entries of
/// the data (a project of the projects folder that moved with its group);
/// null when it was not, or is not there.
String? movedPath(AppPaths paths, String path, List<String> former) {
  for (final old in former) {
    final name = p.basename(old);
    if (DataGroup.of(name) == null || !(p.equals(old, path) || p.isWithin(old, path))) continue;
    final now = paths.entry(name);
    if (p.equals(now, old)) continue;
    final moved = p.join(now, p.relative(path, from: old));
    return FileSystemEntity.typeSync(moved) == FileSystemEntityType.notFound ? null : moved;
  }
  return null;
}

/// The settings' paths into the data (recent and pinned projects, where
/// reading stopped) after the groups moved: true when any changed.
bool followMovedPaths(AppSettings settings, AppPaths paths, List<String> former) {
  if (former.isEmpty) return false;
  var changed = false;
  String follow(String path) {
    final to = movedPath(paths, path, former);
    if (to == null) return path;
    changed = true;
    return to;
  }

  settings.recentProjects.setAll(0, settings.recentProjects.map(follow).toList());
  settings.pinnedProjects.setAll(0, settings.pinnedProjects.map(follow).toList());
  final places = {for (final e in settings.readingPlaces.entries) follow(e.key): e.value};
  settings.readingPlaces
    ..clear()
    ..addAll(places);
  return changed;
}

/// The copies a move left behind as they may go now: never an entry in use
/// (where [paths] has it), never one holding a folder of [keep]; a folder
/// of a note of before the groups loses only the program's entries.
List<String> _deletable(AppPaths paths, String path, List<String> keep) {
  final name = p.basename(path);
  final group = DataGroup.of(name);
  if (group == null) {
    // A whole data folder (a note of before the groups): its program entries.
    if (!FileSystemEntity.isDirectorySync(path) || p.equals(path, paths.root.path)) return const [];
    if (paths.place != null && p.equals(path, paths.place!)) return const [];
    return [
      for (final g in DataGroup.values)
        for (final e in groupEntriesIn(path, g, keep: keep)) ..._deletable(paths, e, keep),
    ];
  }
  if (p.equals(p.normalize(path), p.normalize(p.join(paths.folderOfGroup(group), name)))) return const [];
  if (keep.any((k) => p.equals(k, path) || p.isWithin(path, k))) return const [];
  return [path];
}

/// At start: deletes the copies the last move left behind (see
/// [moveData]); what cannot go yet (a file still open) is tried again next
/// start. Returns the entries removed.
Future<int> finishDataMove(AppPaths paths, {List<String> keep = const [], EventLog? log}) async {
  // The chosen folder not there: nothing is touched until it is.
  if (paths.unreachable != null) return 0;
  final note = AppPaths.readLocation(paths.standard);
  if (note.cleanup.isEmpty) return 0;
  var removed = 0;
  final left = <String>[];
  for (final path in note.cleanup) {
    for (final entry in _deletable(paths, path, keep)) {
      try {
        await (FileSystemEntity.isDirectorySync(entry)
            ? Directory(entry).delete(recursive: true)
            : File(entry).delete());
        removed++;
      } on FileSystemException catch (e) {
        left.add(entry);
        log?.warn('data_folder_old_left', {'entry': p.basename(entry), 'error': e.osError?.message ?? e.message});
      }
    }
  }
  AppPaths.writeLocation(paths.standard, root: paths.place, groups: paths.moved, cleanup: left);
  log?.info('data_folder_moved', {'removed': removed, 'left': left.length});
  return removed;
}

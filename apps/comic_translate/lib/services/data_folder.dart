/// The groups of the program's data ([DataGroup]: projects, models, the
/// user's files, the history, the settings, the service files) in folders
/// of the user's choice, each group its own (Settings → Storage; the
/// owner's wishes of 2026-12-09/10: "one folder of my own, seen in
/// Explorer"; "choose what to move: what is not chosen keeps working in the
/// program's folder"; "a folder for each group"; "nothing may be lost if
/// the phone or computer stops the program or goes off while moving").
///
/// A move, safe at every step:
/// 1. the note in the standard folder ([AppPaths.locationFileName]) first
///    names the copies about to be made ([DataLocation.pending]): the
///    program cut off then still reads the old places, and the next start
///    removes those copies;
/// 2. every file is copied as `*.cts-part` and renamed when whole: a file
///    cut off is never taken for a whole one, and a file already copied
///    whole (a move done again) is not copied twice;
/// 3. the note then names the new places and the old copies still to go
///    ([DataLocation.cleanup]), written whole at once;
/// 4. the program starts again and deletes the old copies
///    ([finishDataMove]); what could not go yet is tried at the next start.
/// The originals stay until the program runs from the new places.
library;

import 'dart:io';
import 'dart:isolate';

import 'package:ct_core/ct_core.dart';
import 'package:path/path.dart' as p;

import 'project_files.dart' show deleteProject;

/// Why a folder cannot take a group of the program's data; null when it can.
enum DataFolderProblem {
  /// The program's own folder.
  same,

  /// One folder inside the other.
  nested,

  /// Inside a folder of the data (the projects folder, say).
  insideData,

  /// Not a folder that can be written to.
  notWritable,
}

/// Whether [to] may take a group of the data of [paths].
DataFolderProblem? checkDataFolder(AppPaths paths, String to) {
  final a = p.normalize(paths.root.path), b = p.normalize(p.absolute(to));
  if (p.equals(a, b)) return DataFolderProblem.same;
  if (p.isWithin(a, b) || p.isWithin(b, a)) return DataFolderProblem.nested;
  // Inside an entry of the data where it is now: the projects page would
  // list the history as projects, a clean-up would take it along.
  for (final g in DataGroup.values) {
    for (final e in groupEntriesIn(paths.folderOfGroup(g), g)) {
      if (p.equals(e, b) || p.isWithin(e, b)) return DataFolderProblem.insideData;
    }
  }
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
  const DataMovePlan({required this.moves, required this.places});

  final List<GroupMove> moves;

  /// The folder of each group kept apart after the move.
  final Map<DataGroup, String> places;

  int get bytes => moves.fold(0, (sum, m) => sum + m.bytes);

  /// The room each disk needs: the bytes going to each folder.
  Map<String, int> get bytesTo =>
      {for (final m in moves) m.to: 0}
        ..updateAll((to, _) => moves.where((m) => m.to == to).fold(0, (sum, m) => sum + m.bytes));
}

/// The size of [group] where it is now (the models set apart in [keep]: 0).
int groupSize(AppPaths paths, DataGroup group, {List<String> keep = const []}) =>
    groupEntriesIn(paths.folderOfGroup(group), group, keep: keep).fold(0, (sum, e) => sum + sizeOfEntry(e));

/// The size of each group where it is now, gone through in another isolate
/// (folders of models and projects without stopping the window).
Future<Map<DataGroup, int>> groupSizes(AppPaths paths, {List<String> keep = const []}) =>
    Isolate.run(() => {for (final g in DataGroup.values) g: groupSize(paths, g, keep: keep)});

/// What putting each group of [changes] in its folder (null: back in the
/// program's folder) moves from where the data are now; the other groups
/// stay where they are.
DataMovePlan planDataMove(AppPaths paths, Map<DataGroup, String?> changes, {List<String> keep = const []}) {
  final places = {...paths.places};
  for (final MapEntry(key: g, value: to) in changes.entries) {
    if (to == null || p.equals(p.normalize(p.absolute(to)), paths.root.path)) {
      places.remove(g);
    } else {
      places[g] = p.normalize(p.absolute(to));
    }
  }
  final moves = <GroupMove>[];
  for (final group in DataGroup.values) {
    final from = paths.folderOfGroup(group);
    final to = places[group] ?? paths.root.path;
    if (p.equals(from, to)) continue;
    final entries = groupEntriesIn(from, group, keep: keep);
    moves.add(
      GroupMove(
        group: group,
        from: from,
        to: to,
        entries: entries,
        bytes: entries.fold(0, (sum, e) => sum + sizeOfEntry(e)),
        existing: groupEntriesIn(to, group).isNotEmpty,
      ),
    );
  }
  return DataMovePlan(moves: moves, places: places);
}

int sizeOfEntry(String path) {
  final type = FileSystemEntity.typeSync(path, followLinks: false);
  if (type == FileSystemEntityType.file) return File(path).lengthSync();
  if (type != FileSystemEntityType.directory) return 0;
  var total = 0;
  for (final f in Directory(path).listSync(recursive: true, followLinks: false)) {
    if (f is File) total += f.lengthSync();
  }
  return total;
}

/// The groups whose files are the user's own work: a different file of
/// the same name already there is kept, and the one that comes gets a free
/// name next to it. In the other groups the one there wins (the program
/// installed again takes its old settings and history).
const _keepBoth = {DataGroup.projects, DataGroup.userFiles};

/// The end of a copy not yet whole.
const partSuffix = '.cts-part';

/// Copies what [plan] moves and notes the result in the standard folder:
/// the program reads it from the next start, and deletes the copies left
/// behind then. [progress] gets the bytes copied so far. Cut off at any
/// point, nothing is lost (see the library's comment).
Future<void> moveData(AppPaths paths, DataMovePlan plan, {void Function(int copied)? progress}) async {
  final note = AppPaths.readLocation(paths.standard);
  // 1. The copies about to be made, noted before the first byte.
  final pending = [
    for (final m in plan.moves)
      for (final e in m.entries)
        if (FileSystemEntity.typeSync(p.join(m.to, p.basename(e))) == FileSystemEntityType.notFound)
          p.join(m.to, p.basename(e)),
  ];
  AppPaths.writeLocation(
    paths.standard,
    places: paths.places,
    cleanup: note.cleanup,
    pending: {...note.pending, ...pending}.toList(),
  );
  // 2. The copies.
  var copied = 0;
  for (final move in plan.moves) {
    await Directory(move.to).create(recursive: true);
    for (final entry in move.entries) {
      final target = p.join(move.to, p.basename(entry));
      if (FileSystemEntity.isDirectorySync(entry)) {
        await Directory(target).create(recursive: true);
        await for (final f in Directory(entry).list(recursive: true, followLinks: false)) {
          if (f is Directory) {
            await Directory(p.join(target, p.relative(f.path, from: entry))).create(recursive: true);
            continue;
          }
          if (f is! File || f.path.endsWith(partSuffix)) continue;
          copied += await _copyTo(f, p.join(target, p.relative(f.path, from: entry)), move.group);
          progress?.call(copied);
        }
      } else {
        copied += await _copyTo(File(entry), target, move.group);
        progress?.call(copied);
      }
    }
  }
  // 3. The new places, and the old copies to go once they are not used.
  AppPaths.writeLocation(
    paths.standard,
    places: plan.places,
    cleanup: {...note.cleanup, for (final move in plan.moves) ...move.entries}.toList(),
  );
}

/// Copies [file] to [to] as [_keepBoth] says; the bytes it counts for.
Future<int> _copyTo(File file, String to, DataGroup group) async {
  final length = await file.length();
  var target = to;
  if (File(target).existsSync()) {
    // Copied whole already (a move cut off and done again).
    if (await _same(file, File(target))) return length;
    if (!_keepBoth.contains(group)) return length;
    final dir = p.dirname(to), stem = p.basenameWithoutExtension(to), ext = p.extension(to);
    for (var n = 2; File(target).existsSync(); n++) {
      target = p.join(dir, '$stem ($n)$ext');
      if (File(target).existsSync() && await _same(file, File(target))) return length;
    }
  }
  await Directory(p.dirname(target)).create(recursive: true);
  final part = '$target$partSuffix';
  await file.copy(part);
  await File(part).rename(target);
  return length;
}

/// Whether [a] and [b] hold the same bytes (read a block at a time: a
/// model is gigabytes).
Future<bool> _same(File a, File b) async {
  if (await a.length() != await b.length()) return false;
  final x = await a.open(), y = await b.open();
  try {
    const block = 1 << 20;
    while (true) {
      final u = await x.read(block), v = await y.read(block);
      if (u.length != v.length) return false;
      if (u.isEmpty) return true;
      for (var i = 0; i < u.length; i++) {
        if (u[i] != v[i]) return false;
      }
    }
  } finally {
    await x.close();
    await y.close();
  }
}

/// The entries of the data that are not where [paths] has them now (a
/// group moved): the copies a move left behind ([DataLocation.cleanup]) and
/// the program folder's own entries of the groups now kept apart.
List<String> formerEntries(AppPaths paths, DataLocation note) => {
  ...note.cleanup,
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
  if (FileSystemEntity.typeSync(path, followLinks: false) == FileSystemEntityType.notFound) return const [];
  final name = p.basename(path);
  final group = DataGroup.of(name);
  if (group == null) {
    // A whole data folder (a note of before the groups): its program entries.
    if (!FileSystemEntity.isDirectorySync(path) || p.equals(path, paths.root.path)) return const [];
    if (paths.folders.any((f) => p.equals(f, path))) return const [];
    return [
      for (final g in DataGroup.values)
        for (final e in groupEntriesIn(path, g, keep: keep)) ..._deletable(paths, e, keep),
    ];
  }
  if (p.equals(p.normalize(path), p.normalize(p.join(paths.folderOfGroup(group), name)))) return const [];
  if (keep.any((k) => p.equals(k, path) || p.isWithin(path, k))) return const [];
  return [path];
}

/// At start: removes the copies of a move cut off ([DataLocation.pending])
/// and the old copies a finished move left behind ([DataLocation.cleanup]);
/// what cannot go yet (a file still open) is tried again next start.
/// Returns the entries removed.
Future<int> finishDataMove(AppPaths paths, {List<String> keep = const [], EventLog? log}) async {
  // A chosen folder not there: nothing is touched until it is.
  if (paths.unreachable.isNotEmpty) return 0;
  final note = AppPaths.readLocation(paths.standard);
  if (note.cleanup.isEmpty && note.pending.isEmpty) return 0;
  var removed = 0;
  final left = <String>[];
  for (final path in [...note.pending, ...note.cleanup]) {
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
  if (note.pending.isNotEmpty) log?.warn('data_folder_move_cut_off', {'copies': note.pending.length});
  AppPaths.writeLocation(paths.standard, places: paths.places, cleanup: left);
  log?.info('data_folder_moved', {'removed': removed, 'left': left.length});
  return removed;
}

/// What clearing [group] deletes where it is now: its entries, but what the
/// running program needs (the copy kept for after a crash, the settings of
/// before incognito, the files unpacked out of the program, the pages open
/// now in the cache's sessions, those [keepSession] names).
List<String> clearableEntries(AppPaths paths, DataGroup group, {bool Function(String session)? keepSession}) {
  const keepService = {'autosave', 'incognito', 'assets'};
  final out = <String>[];
  for (final e in groupEntriesIn(paths.folderOfGroup(group), group)) {
    final name = p.basename(e);
    if (group == DataGroup.service && keepService.contains(name)) continue;
    if (group == DataGroup.service && name == 'cache' && Directory(e).existsSync()) {
      // The cache but the session of the pages open now.
      for (final c in Directory(e).listSync(followLinks: false)) {
        if (p.basename(c.path) == 'sessions' && c is Directory) {
          for (final s in c.listSync(followLinks: false)) {
            if (!(keepSession?.call(p.basename(s.path)) ?? false)) out.add(s.path);
          }
        } else {
          out.add(c.path);
        }
      }
      continue;
    }
    out.add(e);
  }
  return out;
}

/// Deletes [entries] (on Windows the projects into the Recycle Bin); what is
/// in use stays. The bytes freed.
Future<int> clearEntries(List<String> entries, {bool recycle = false}) async {
  var freed = 0;
  for (final e in entries) {
    final size = sizeOfEntry(e);
    try {
      if (recycle) {
        await deleteProject(e);
      } else if (FileSystemEntity.isDirectorySync(e)) {
        await _removeTree(Directory(e));
      } else {
        await File(e).delete();
      }
      freed += size - (FileSystemEntity.typeSync(e) == FileSystemEntityType.notFound ? 0 : sizeOfEntry(e));
    } on FileSystemException {
      freed += size - sizeOfEntry(e);
    }
  }
  return freed;
}

/// Deletes [dir] whole but the files in use (today's log), which stay.
Future<void> _removeTree(Directory dir) async {
  await for (final f in dir.list(followLinks: false)) {
    try {
      f is Directory ? await _removeTree(f) : await f.delete();
    } on FileSystemException {
      // In use.
    }
  }
  try {
    await dir.delete();
  } on FileSystemException {
    // Something in it is in use.
  }
}

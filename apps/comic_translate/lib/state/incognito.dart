/// Incognito (the owner's wish of 2026-12-05): the program works as always,
/// and when incognito is left, what was done meanwhile is gone, as in a
/// browser: the translator's and the Screen Translator's history, the
/// recent projects, folders and languages, the lines of the log, the
/// copies of the pages opened (the program's cache) and the copy for a
/// crash. The settings and keys changed meanwhile stay; projects
/// the user saved and exports stay too (made on purpose, as a browser's
/// downloads).
///
/// How: entering writes what is there now into `incognito/` (copies of the
/// history files, the recent lists, the log's length, the time) with a
/// marker; leaving puts it back and removes the folder. The marker survives
/// a crash or a hang: the next start sees it ([IncognitoNotifier.crashed])
/// and offers to restore the work of that session (and stay incognito) or
/// to remove all of it.
library;

import 'dart:convert';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import 'app_state.dart';
import 'project.dart';
import 'workspace.dart';

final incognitoProvider = NotifierProvider<IncognitoNotifier, bool>(IncognitoNotifier.new);

/// What incognito keeps of before, in `incognito/`.
class IncognitoSnapshot {
  IncognitoSnapshot(this.dir);

  final Directory dir;

  File get marker => File(p.join(dir.path, 'session.json'));

  /// The files put back on leaving (a missing one: removed then).
  static List<File> trackedFiles(AppPaths paths) => [paths.historyFile, paths.screenHistoryFile];

  File _copyOf(File f) => File(p.join(dir.path, 'files', p.basename(f.path)));

  /// Writes what is there now; [settings] for the recent lists.
  Future<void> take(AppPaths paths, AppSettings settings) async {
    await Directory(p.join(dir.path, 'files')).create(recursive: true);
    final had = <String>[];
    for (final f in trackedFiles(paths)) {
      if (await f.exists()) {
        await f.copy(_copyOf(f).path);
        had.add(p.basename(f.path));
      }
    }
    final log = paths.appLog;
    await marker.writeAsString(
      jsonEncode({
        'started': DateTime.now().toUtc().toIso8601String(),
        'had': had,
        'log_length': await log.exists() ? await log.length() : 0,
        'recent_projects': settings.recentProjects,
        'recent_sources': settings.recentSources,
        'recent_targets': settings.recentTargets,
      }),
      flush: true,
    );
  }

  Map<String, Object?>? read() {
    try {
      return jsonDecode(marker.readAsStringSync()) as Map<String, Object?>;
    } on Object {
      return null;
    }
  }

  /// Puts back what was there before (files, log length, cache), and
  /// returns the settings' recent lists to apply. Removes the snapshot.
  Future<void Function(AppSettings s)> restore(AppPaths paths) async {
    final info = read() ?? const <String, Object?>{};
    final had = {...?(info['had'] as List?)?.whereType<String>()};
    for (final f in trackedFiles(paths)) {
      try {
        if (had.contains(p.basename(f.path))) {
          await _copyOf(f).copy(f.path);
        } else if (await f.exists()) {
          await f.delete();
        }
      } on FileSystemException {
        // Left as it is; the next leaving tries no more (the snapshot goes).
      }
    }
    // The log's lines of the session go (a log that was rotated meanwhile
    // keeps its new file: it has only lines of the session then).
    final log = paths.appLog;
    final length = (info['log_length'] as num?)?.toInt() ?? 0;
    try {
      if (await log.exists()) {
        final now = await log.length();
        if (now >= length) {
          final raf = await log.open(mode: FileMode.append);
          await raf.truncate(length);
          await raf.close();
        } else {
          await log.writeAsString('');
        }
      }
    } on FileSystemException {
      // The log is busy: its lines stay.
    }
    // The pages opened meanwhile: their copies in the cache.
    final started = DateTime.tryParse('${info['started']}');
    if (started != null) await _removeNewer(paths.cache, started);
    final projects = [...?(info['recent_projects'] as List?)?.whereType<String>()];
    final sources = [...?(info['recent_sources'] as List?)?.whereType<String>()];
    final targets = [...?(info['recent_targets'] as List?)?.whereType<String>()];
    try {
      await dir.delete(recursive: true);
    } on FileSystemException {
      // Removed on the next leaving.
    }
    return (s) => s
      ..recentProjects = projects
      ..recentSources = sources
      ..recentTargets = targets;
  }

  /// Removes what in [root] (one level and the sessions' folders) was made
  /// after [since].
  static Future<void> _removeNewer(Directory root, DateTime since) async {
    if (!await root.exists()) return;
    Future<void> sweep(Directory dir) async {
      await for (final e in dir.list(followLinks: false)) {
        try {
          // The folders of sessions and opened folders hold older ones too
          // (their own time changes with each new one): looked into.
          if (e is Directory && const {'sessions', 'opened'}.contains(p.basename(e.path))) {
            await sweep(e);
          } else if ((await e.stat()).modified.toUtc().isAfter(since)) {
            await e.delete(recursive: true);
          }
        } on FileSystemException {
          // Still in use: the cache's own cleanup removes it later.
        }
      }
    }

    await sweep(root);
  }
}

class IncognitoNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  IncognitoSnapshot get _snapshot =>
      IncognitoSnapshot(Directory(p.join(ref.read(servicesProvider).paths.root.path, 'incognito')));

  /// A session of incognito that did not end (a crash, a hang, the program
  /// killed): its start, or null.
  DateTime? crashed() {
    final s = _snapshot;
    if (state || !s.marker.existsSync()) return null;
    return DateTime.tryParse('${s.read()?['started']}')?.toLocal() ?? DateTime.now();
  }

  Future<void> enter() async {
    if (state) return;
    final services = ref.read(servicesProvider);
    await _snapshot.take(services.paths, ref.read(settingsProvider));
    services.appLog.info('incognito_on', const {});
    state = true;
  }

  /// After a crash in incognito: go on in it (the work restored by the
  /// usual copy for a crash).
  void resume() => state = true;

  /// Leaves incognito ([crashed]: the session of a crash): the pages close,
  /// what was done meanwhile goes.
  Future<void> leave() async {
    final services = ref.read(servicesProvider);
    // The pages and the copy for a crash first: their files are then free.
    ref.read(workspaceProvider.notifier).clear();
    await ref.read(projectProvider.notifier).discardRecovery();
    final recent = await _snapshot.restore(services.paths);
    await ref.read(settingsProvider.notifier).change(recent);
    state = false;
  }
}

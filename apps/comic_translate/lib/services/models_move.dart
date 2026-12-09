/// Models moved between the program's own folder and a folder of the shared
/// storage (the owner's wish of 2026-12-08: on the phone the models were
/// in the program's private folder, which no file manager can open, so a
/// model could not be deleted by hand).
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

const _app = MethodChannel('cts/app');

/// The program may read and write the shared storage (Android 11+: "All
/// files access").
Future<bool> hasAllFilesAccess() async => await _app.invokeMethod<bool>('allFilesAccess') ?? false;

/// Opens the system page where "All files access" is given.
Future<void> askAllFilesAccess() => _app.invokeMethod<void>('askAllFilesAccess');

/// The program's folder in the shared storage:
/// `<internal storage>/ComicTranslateScreen` (the data may move there,
/// Settings → About).
Future<String> sharedDataDir() async =>
    p.join(await _app.invokeMethod<String>('sharedStorage') ?? '/storage/emulated/0', 'ComicTranslateScreen');

/// The folder for the models in the shared storage:
/// `<internal storage>/ComicTranslateScreen/models`.
Future<String> sharedModelsDir() async => p.join(await sharedDataDir(), 'models');

/// The folder on disk of a folder the system's picker gave ([uri], a tree of
/// the external storage provider): `primary:comics` is [shared]`/comics`, a
/// card's `1234-ABCD:comics` is `/storage/1234-ABCD/comics`, a `raw:` one
/// its path. Null for a folder of another kind (a cloud, "Downloads" as a
/// collection): the data need a plain folder.
String? treeUriToPath(String uri, {required String shared}) {
  final parsed = Uri.tryParse(uri);
  if (parsed == null || parsed.scheme != 'content') return null;
  final segments = parsed.pathSegments;
  final tree = segments.indexOf('tree');
  if (tree < 0 || tree + 1 >= segments.length) return null;
  final id = segments[tree + 1];
  if (id.startsWith('raw:')) return id.substring(4);
  if (parsed.host != 'com.android.externalstorage.documents') return null;
  final colon = id.indexOf(':');
  if (colon < 0) return null;
  final volume = id.substring(0, colon), rest = id.substring(colon + 1);
  // Android's paths: '/' whatever system runs the tests.
  final base = volume == 'primary' ? shared : p.posix.join('/storage', volume);
  return rest.isEmpty ? base : p.posix.join(base, rest);
}

/// The program again from the start (the data folder moved), this process
/// ended.
Future<void> restartApp() => _app.invokeMethod<void>('restart');

/// Moves every file under [from] into [to] (the same places inside), one at
/// a time: a file is copied, then deleted, so only one file needs room
/// twice. [onFile] is told how many of how many are done. Empty folders left
/// behind go.
Future<void> moveModels(Directory from, Directory to, {void Function(int done, int total)? onFile}) async {
  if (p.equals(from.absolute.path, to.absolute.path) || !from.existsSync()) return;
  final files = [
    for (final e in from.listSync(recursive: true))
      if (e is File) e,
  ];
  for (final (i, f) in files.indexed) {
    final target = File(p.join(to.path, p.relative(f.path, from: from.path)));
    await target.parent.create(recursive: true);
    // Another filesystem (the program's folder and the shared storage): a
    // rename fails, so copy and delete.
    try {
      await f.rename(target.path);
    } on FileSystemException {
      await f.copy(target.path);
      await f.delete();
    }
    onFile?.call(i + 1, files.length);
  }
  for (final d in from.listSync(recursive: true).whereType<Directory>().toList().reversed) {
    if (d.existsSync() && d.listSync().isEmpty) await d.delete();
  }
}

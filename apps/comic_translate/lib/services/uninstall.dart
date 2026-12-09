/// "Delete the program…" (Settings → General → Data): the program and its
/// data go, the models with them or kept for a later install.
///
/// Windows (a folder unpacked from the zip, nothing installed): the keys of
/// this data folder go from the secure storage at once; a small script in the
/// temporary folder waits until the program has closed, then deletes what is
/// plainly the program's, and itself:
/// - the data folder whole only when it is the program's default one
///   (`%LOCALAPPDATA%\ComicTranslateScreen`, not a link); a folder of the
///   user's own (`CTS_DATA_DIR`) loses only the program's entries and goes
///   only when empty;
/// - kept models: the actual models folder (wherever it is) and the folders
///   above it are kept, everything else of the program goes;
/// - the program's folder: only the entries its package lists
///   (`cts-files.txt`, written by `tools/package_windows.ps1`), the folder
///   itself only when empty; without that list it opens in Explorer to be
///   deleted by hand;
/// - a link (junction, symbolic link) is removed itself, never followed.
///
/// Android: the system's uninstall dialog. With the models nothing is
/// deleted before it (a cancel there loses nothing). Keeping the models,
/// everything else is deleted first, which the user agrees to apart; the
/// system offers to keep the app's data (`android:hasFragileUserData`).
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;

/// What the program keeps in its data folder: in a folder of the user's
/// own (`CTS_DATA_DIR`), only these go. `settings.json*` covers its
/// temporary and unreadable copies.
const programDataEntries = [
  'settings.json*',
  'logs',
  'runs',
  'models',
  'reports',
  'cache',
  'crashes',
  'fonts',
  'settings_templates',
  'icon',
  'usage.json',
  'translator_history.json',
  'screen_history.jsonl',
  'chats',
  'exchange',
  'autosave',
  'help',
  'projects',
  'languages',
  'incognito',
  'assets',
  'sent_pictures',
];

/// The list of the files of the program's package, next to the program.
const packageListName = 'cts-files.txt';

/// Whether [name] is one of [programDataEntries].
bool isProgramEntry(String name) => programDataEntries.any(
  (e) => e.endsWith('*') ? name.toLowerCase().startsWith(e.substring(0, e.length - 1)) : name.toLowerCase() == e,
);

/// Whether [dataDir] is the program's default data folder (not one given by
/// `CTS_DATA_DIR` or `--data-dir`, not a link): only that one is deleted
/// whole.
bool isDefaultDataFolder(
  String dataDir, {
  Map<String, String>? environment,
  bool Function(String path)? isLink,
  bool? windows,
}) => AppPaths.isDefaultRoot(dataDir, environment: environment, isLink: isLink, windows: windows);

/// The entries of the program's folder [dir] its package lists (names only,
/// nothing above it); null without a list, or one that does not name the
/// program.
List<String>? packageEntries(String dir, {String? Function(String path)? read}) {
  String? text;
  try {
    text = read != null
        ? read(p.windows.join(dir, packageListName))
        : File(p.join(dir, packageListName)).readAsStringSync();
  } on FileSystemException {
    return null;
  }
  if (text == null) return null;
  // PowerShell 5 writes UTF-8 with a byte order mark.
  text = text.replaceFirst('\uFEFF', '');
  final names = [
    for (final line in text.split(RegExp(r'\r?\n')))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  final bad = names.any(
    (n) => n.contains('\\') || n.contains('/') || n.contains(':') || n == '.' || n == '..' || n.startsWith('..'),
  );
  if (bad || !names.any((n) => n.toLowerCase() == 'comic_translate.exe')) return null;
  return [...names, packageListName];
}

/// What goes of the data folder [dataDir]: whole when it is the default one
/// and nothing in it is kept, else entry by entry ([list] gives a folder's
/// entries, full paths; empty for a file). Keeping the models, [modelsRoot]
/// and every folder above it stay, their other entries go.
List<String> planDataDeletion({
  required String dataDir,
  required bool defaultFolder,
  required bool keepModels,
  required String modelsRoot,
  required List<String> Function(String dir) list,
}) {
  final ctx = p.windows;
  final keep = keepModels ? ctx.normalize(modelsRoot) : null;
  final keepInside = keep != null && (ctx.isWithin(dataDir, keep) || ctx.equals(dataDir, keep));
  if (defaultFolder && !keepInside) return [dataDir];
  final candidates = [
    for (final entry in list(dataDir))
      if (defaultFolder || isProgramEntry(ctx.basename(entry))) entry,
  ];
  return keepFolder(candidates, keep: keep, list: list);
}

/// [entries] as they may go with the folder [keep] kept: an entry that is it
/// stays, one above it is gone through (its other entries go), the rest go
/// whole. The one guard for every list of what goes (the data folder's, the
/// program folder's package list: models chosen in `data\models` next to the
/// program stay too).
List<String> keepFolder(
  List<String> entries, {
  required String? keep,
  required List<String> Function(String dir) list,
}) {
  final ctx = p.windows;
  final out = <String>[];
  void visit(String entry) {
    if (keep != null && ctx.equals(entry, keep)) return;
    if (keep != null && ctx.isWithin(entry, keep)) {
      for (final child in list(entry)) {
        visit(child);
      }
      return;
    }
    out.add(entry);
  }

  for (final entry in entries) {
    visit(entry);
  }
  return out;
}

/// The script that deletes the program on Windows once process [pid] ended:
/// [targets] (files and folders, a link only itself), then [emptyDirs] when
/// empty; [explorerDir] opens for what is left to the user.
String windowsUninstallScript({
  required int pid,
  required List<String> targets,
  List<String> emptyDirs = const [],
  String? explorerDir,
}) {
  // In a batch file "%" starts a variable: doubled, and doubled again for
  // "call", which reads its line twice.
  String q(String path) => '"${path.replaceAll('%', '%%')}"';
  String qc(String path) => '"${path.replaceAll('%', '%%%%')}"';
  final lines = <String>[
    '@echo off',
    'chcp 65001 >nul',
    'rem Comic Translate Screen: deleted once the program has closed.',
    ':wait',
    'tasklist /FI "PID eq $pid" /NH 2>nul | find " $pid " >nul',
    'if not errorlevel 1 (timeout /t 1 /nobreak >nul & goto wait)',
    // Its browser windows close a moment after it.
    'timeout /t 2 /nobreak >nul',
    'cd /d "%TEMP%"',
    'set tries=0',
    ':again',
    'set left=0',
    for (final t in targets) 'call :rm ${qc(t)}',
    'set /a tries+=1',
    // Something still in use: a few more tries.
    'if %left% gtr 0 if %tries% lss 5 (timeout /t 2 /nobreak >nul & goto again)',
    for (final d in emptyDirs) 'rmdir ${q(d)} 2>nul',
    if (explorerDir != null) 'start "" explorer.exe ${q(explorerDir)}',
    '(goto) 2>nul & del "%~f0"',
    // A link (attribute "l") goes itself, its target stays; a folder goes
    // with what is in it; a file goes.
    ':rm',
    'if not exist "%~1" goto :eof',
    'set "a=%~a1"',
    'if "%a:~8,1%"=="l" (rmdir "%~1" 2>nul || del /f /q "%~1" 2>nul & goto :done)',
    'if "%a:~0,1%"=="d" (rmdir /s /q "%~1" 2>nul) else (del /f /q "%~1" 2>nul)',
    ':done',
    'if exist "%~1" set /a left+=1',
    'goto :eof',
  ];
  return '${lines.join('\r\n')}\r\n';
}

/// The entries of [dir] as full paths, links not followed (none for a
/// file or a link).
List<String> listEntries(String dir) {
  if (FileSystemEntity.isLinkSync(dir) || !FileSystemEntity.isDirectorySync(dir)) return const [];
  try {
    return [for (final e in Directory(dir).listSync(followLinks: false)) e.path];
  } on FileSystemException {
    return const [];
  }
}

/// Deletes the program on Windows: the keys of this data folder now (see
/// [SecureSecretStore]'s scope), the rest by the script once the program has
/// closed (it closes right after).
Future<void> uninstallOnWindows({
  required AppPaths paths,
  required SecretStore secrets,
  required Directory modelsRoot,
  required bool keepModels,
}) async {
  for (final key in await secrets.keys()) {
    await secrets.delete(key);
  }
  final root = paths.root.path;
  final targets = planDataDeletion(
    dataDir: root,
    defaultFolder: isDefaultDataFolder(root),
    keepModels: keepModels,
    modelsRoot: modelsRoot.path,
    list: listEntries,
  );
  final emptyDirs = <String>[if (!targets.contains(root)) root];
  // The groups kept in a folder the user chose: their entries there go
  // (the models kept, when they are), the folder itself only when empty.
  final place = paths.place;
  if (place != null) {
    targets.addAll(
      keepFolder(
        [for (final g in paths.moved) ...groupEntriesOf(place, g)],
        keep: keepModels ? p.normalize(modelsRoot.path) : null,
        list: listEntries,
      ),
    );
    emptyDirs.add(place);
  }
  // Models in a folder of the user's choice: only their own folders.
  final outside = !p.isWithin(root, modelsRoot.path) && !p.equals(root, modelsRoot.path);
  if (!keepModels && outside) {
    targets.addAll([for (final spec in ModelCatalog.all) p.join(modelsRoot.path, spec.id)]);
  }
  final exeDir = p.dirname(Platform.resolvedExecutable);
  final package = packageEntries(exeDir);
  if (package != null) {
    targets.addAll(
      keepFolder(
        [for (final name in package) p.join(exeDir, name)],
        keep: keepModels ? p.normalize(modelsRoot.path) : null,
        list: listEntries,
      ),
    );
    emptyDirs.add(exeDir);
  }
  final script = windowsUninstallScript(
    pid: pid,
    targets: targets,
    emptyDirs: emptyDirs,
    explorerDir: package == null ? exeDir : null,
  );
  final file = File(p.join(Directory.systemTemp.path, 'cts_uninstall_$pid.cmd'));
  await file.writeAsString(script);
  await Process.start('cmd.exe', ['/c', file.path], mode: ProcessStartMode.detached);
}

/// The entries of [group] in the folder [dir] (full paths).
List<String> groupEntriesOf(String dir, DataGroup group) => [
  if (Directory(dir).existsSync())
    for (final e in Directory(dir).listSync(followLinks: false))
      if (group.holds(p.basename(e.path))) e.path,
];

/// Deletes everything of the program in [root] but the models folder
/// [modelsRoot] (and the folders above it, inside [root]): the keys too,
/// and the [moved] groups' entries in [place] (a folder the user chose).
/// Android, keeping the models over an uninstall (agreed to apart).
Future<void> clearAllButModels(
  Directory root,
  SecretStore secrets, {
  required String modelsRoot,
  String? place,
  Set<DataGroup> moved = const {},
}) async {
  for (final key in await secrets.keys()) {
    await secrets.delete(key);
  }
  final keepModels = p.normalize(modelsRoot);
  if (place != null) {
    for (final entry in [for (final g in moved) ...groupEntriesOf(place, g)]) {
      if (p.equals(entry, keepModels) || p.isWithin(entry, keepModels)) continue;
      try {
        FileSystemEntity.isDirectorySync(entry)
            ? Directory(entry).deleteSync(recursive: true)
            : File(entry).deleteSync();
      } on FileSystemException {
        // In use: goes with the folder by hand.
      }
    }
  }
  if (!root.existsSync()) return;
  final keep = p.normalize(modelsRoot);
  void visit(FileSystemEntity e) {
    if (p.equals(e.path, keep)) return;
    if (p.isWithin(e.path, keep) && e is Directory) {
      for (final child in e.listSync(followLinks: false)) {
        visit(child);
      }
      return;
    }
    try {
      e.deleteSync(recursive: true);
    } on FileSystemException {
      // In use (today's log): goes with the app.
    }
  }

  for (final e in root.listSync(followLinks: false)) {
    visit(e);
  }
}

const _app = MethodChannel('cts/app');

/// The system's dialog to uninstall the program (Android).
Future<void> uninstallOnAndroid() => _app.invokeMethod<void>('uninstall');

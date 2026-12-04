/// "Delete the program…" (Settings → General → Data): the program and its
/// data go, the models with them or kept for a later install.
///
/// Windows (a folder unpacked from the zip, nothing installed): the keys go
/// from the secure storage at once; a small script in the temporary folder
/// waits until the program has closed, deletes the data folder (all of it,
/// or all but the models) and the program's folder, then itself. The
/// program's folder goes only when it is plainly the one unpacked from the
/// zip; otherwise it opens in Explorer to be deleted by hand.
///
/// Android: the system's uninstall dialog. Keeping the models, everything
/// else of the program goes first, and the system is asked to keep the app's
/// data (`android:hasFragileUserData`: the dialog offers to keep it).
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
  'web_chat',
];

/// Whether [dir] is plainly the program's folder unpacked from its zip
/// (`ComicTranslateScreen-…`, with the program and its Flutter files): only
/// such a folder is deleted whole.
bool isOwnProgramFolder(String dir, {bool Function(String path)? exists}) {
  final there = exists ?? (path) => FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound;
  final name = p.windows.basename(dir).toLowerCase();
  final parent = p.windows.dirname(dir);
  return name.startsWith('comictranslatescreen') &&
      parent != dir &&
      there(p.windows.join(dir, 'comic_translate.exe')) &&
      there(p.windows.join(dir, 'data', 'flutter_assets'));
}

/// Whether [dataDir] is the program's own data folder (the default
/// `%LOCALAPPDATA%\ComicTranslateScreen`): deleted whole, else only
/// [programDataEntries] in it.
bool isOwnDataFolder(String dataDir) => p.windows.basename(dataDir).toLowerCase() == 'comictranslatescreen';

/// The script that deletes the program on Windows once process [pid] ended.
/// [modelDirs]: folders of models outside the data folder (a models folder
/// of the user's choice), deleted unless [keepModels].
String windowsUninstallScript({
  required int pid,
  required String dataDir,
  required bool keepModels,
  String? programDir,
  String? explorerDir,
  List<String> modelDirs = const [],
}) {
  // In a batch file "%" starts a variable: doubled in paths.
  String q(String path) => '"${path.replaceAll('%', '%%')}"';
  final data = dataDir.replaceAll('%', '%%');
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
  ];
  if (isOwnDataFolder(dataDir) && !keepModels) {
    lines.add('if exist ${q(dataDir)} rmdir /s /q ${q(dataDir)}');
  } else if (isOwnDataFolder(dataDir)) {
    lines
      ..add('for /d %%D in ("$data\\*") do if /i not "%%~nxD"=="models" rmdir /s /q "%%D"')
      ..add('for %%F in ("$data\\*") do del /f /q "%%F"');
  } else {
    for (final entry in programDataEntries) {
      if (keepModels && entry == 'models') continue;
      if (entry.endsWith('*')) {
        lines.add('del /f /q "$data\\$entry" 2>nul');
      } else {
        lines.add(
          'if exist "$data\\$entry\\" (rmdir /s /q "$data\\$entry") else if exist "$data\\$entry" del /f /q "$data\\$entry"',
        );
      }
    }
    // Empty now (nothing of the user's own in it): the folder goes too.
    lines.add('rmdir ${q(dataDir)} 2>nul');
  }
  if (!keepModels) {
    for (final dir in modelDirs) {
      lines.add('if exist ${q(dir)} rmdir /s /q ${q(dir)}');
    }
  }
  if (programDir != null) lines.add('if exist ${q(programDir)} rmdir /s /q ${q(programDir)}');
  // Something still in use: a few more tries.
  final left = [if (isOwnDataFolder(dataDir) && !keepModels) dataDir, ?programDir];
  if (left.isNotEmpty) {
    lines
      ..add('set /a tries+=1')
      ..add(
        'if %tries% lss 5 (${[for (final d in left) 'if exist ${q(d)} (timeout /t 2 /nobreak >nul & goto again)'].join(' & ')})',
      );
  }
  if (explorerDir != null) lines.add('start "" explorer.exe ${q(explorerDir)}');
  lines.add('(goto) 2>nul & del "%~f0"');
  return '${lines.join('\r\n')}\r\n';
}

/// Deletes the program on Windows: the keys now, the rest by the script once
/// the program has closed (it closes right after). [modelsRoot]: where the
/// models are (a folder of the user's choice outside the data folder too).
Future<void> uninstallOnWindows({
  required AppPaths paths,
  required SecretStore secrets,
  required Directory modelsRoot,
  required bool keepModels,
}) async {
  for (final key in await secrets.keys()) {
    await secrets.delete(key);
  }
  final exeDir = p.dirname(Platform.resolvedExecutable);
  final own = isOwnProgramFolder(exeDir);
  final outside = !p.isWithin(paths.root.path, modelsRoot.path) && !p.equals(paths.root.path, modelsRoot.path);
  final script = windowsUninstallScript(
    pid: pid,
    dataDir: paths.root.path,
    keepModels: keepModels,
    programDir: own ? exeDir : null,
    explorerDir: own ? null : exeDir,
    modelDirs: outside ? [for (final spec in ModelCatalog.all) p.join(modelsRoot.path, spec.id)] : const [],
  );
  final file = File(p.join(Directory.systemTemp.path, 'cts_uninstall_$pid.cmd'));
  await file.writeAsString(script);
  await Process.start('cmd.exe', ['/c', file.path], mode: ProcessStartMode.detached);
}

/// Deletes everything of the program in [root] but its models (Android,
/// keeping them over an uninstall): the keys too.
Future<void> clearAllButModels(Directory root, SecretStore secrets) async {
  for (final key in await secrets.keys()) {
    await secrets.delete(key);
  }
  if (!root.existsSync()) return;
  for (final e in root.listSync(followLinks: false)) {
    if (p.basename(e.path) == 'models') continue;
    try {
      e.deleteSync(recursive: true);
    } on FileSystemException {
      // In use (today's log): goes with the app.
    }
  }
}

const _app = MethodChannel('cts/app');

/// The system's dialog to uninstall the program (Android).
Future<void> uninstallOnAndroid() => _app.invokeMethod<void>('uninstall');

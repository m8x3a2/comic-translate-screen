// "Delete the program…": the Windows script deletes only what is the
// program's, keeps the models when asked, and never a folder of the user's.

import 'dart:io';

import 'package:comic_translate/services/uninstall.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  const data = r'C:\Users\me\AppData\Local\ComicTranslateScreen';
  const program = r'D:\Apps\ComicTranslateScreen-0.1.8-windows-x64';

  test('the program\'s own folder only: unpacked from the zip, with the program and its Flutter files', () {
    bool has(Set<String> files) => isOwnProgramFolder(program, exists: files.contains);
    final all = {p.windows.join(program, 'comic_translate.exe'), p.windows.join(program, 'data', 'flutter_assets')};
    expect(has(all), isTrue);
    expect(has({all.first}), isFalse, reason: 'no Flutter files');
    expect(
      isOwnProgramFolder(
        r'C:\Users\me\Desktop',
        exists: (path) => path.endsWith('comic_translate.exe') || path.endsWith('flutter_assets'),
      ),
      isFalse,
      reason: 'the program put on the desktop: the desktop never goes',
    );
    expect(isOwnProgramFolder(r'C:\', exists: (_) => true), isFalse);
    expect(isOwnDataFolder(data), isTrue);
    expect(isOwnDataFolder(r'C:\Users\me\Documents'), isFalse);
  });

  test('everything: the data folder and the program\'s folder, once the program has closed', () {
    final s = windowsUninstallScript(pid: 4242, dataDir: data, keepModels: false, programDir: program);
    expect(s, contains('tasklist /FI "PID eq 4242"'));
    expect(s, contains('rmdir /s /q "$data"'));
    expect(s, contains('rmdir /s /q "$program"'));
    expect(s, contains('del "%~f0"'));
    expect(s, isNot(contains('explorer.exe')));
    expect(s.indexOf('goto wait'), lessThan(s.indexOf('rmdir')), reason: 'waits first');
    expect(s, contains('\r\n'));
  });

  test('keeping the models: all of the data folder but "models"', () {
    final s = windowsUninstallScript(pid: 1, dataDir: data, keepModels: true, programDir: program);
    expect(s, isNot(contains('rmdir /s /q "$data"')));
    expect(s, contains('if /i not "%%~nxD"=="models" rmdir /s /q "%%D"'));
    expect(s, contains(r'for %%F in ("' '$data' r'\*") do del /f /q "%%F"'));
  });

  test('a data folder of the user\'s own (CTS_DATA_DIR): only the program\'s entries in it', () {
    const own = r'E:\My stuff 100%';
    final s = windowsUninstallScript(pid: 1, dataDir: own, keepModels: true, explorerDir: r'E:\tools');
    expect(s, isNot(contains(r'rmdir /s /q "E:\My stuff 100%%"')));
    expect(s, contains(r'rmdir /s /q "E:\My stuff 100%%\logs"'));
    expect(s, contains(r'del /f /q "E:\My stuff 100%%\settings.json*"'));
    expect(s, isNot(contains(r'100%%\models')), reason: 'models kept');
    expect(s, contains(r'rmdir "E:\My stuff 100%%" 2>nul'), reason: 'the folder itself only when empty');
    // The program's folder was not plainly its own: opened for the user.
    expect(s, contains(r'start "" explorer.exe "E:\tools"'));
  });

  test('models in a folder of the user\'s choice go with "with the models", only their own folders', () {
    final s = windowsUninstallScript(
      pid: 1,
      dataDir: data,
      keepModels: false,
      modelDirs: [r'F:\models\rtdetr-v2-int8'],
    );
    expect(s, contains(r'rmdir /s /q "F:\models\rtdetr-v2-int8"'));
    final kept = windowsUninstallScript(
      pid: 1,
      dataDir: data,
      keepModels: true,
      modelDirs: [r'F:\models\rtdetr-v2-int8'],
    );
    expect(kept, isNot(contains(r'F:\models')));
  });

  test('Android, keeping the models: everything else of the program goes, the keys too', () async {
    final root = await Directory.systemTemp.createTemp('cts_uninstall');
    addTearDown(() => root.delete(recursive: true));
    for (final f in ['settings.json', 'logs/app.jsonl', 'models/rtdetr-v2-int8/a.onnx', 'web_chat/recipes/x.json']) {
      File(p.join(root.path, f))
        ..createSync(recursive: true)
        ..writeAsStringSync('x');
    }
    final secrets = MemorySecretStore({'plugin.openrouter.api_key': 'k'});
    await clearAllButModels(root, secrets);
    expect(await secrets.keys(), isEmpty);
    expect(root.listSync().map((e) => p.basename(e.path)), ['models']);
    expect(File(p.join(root.path, 'models/rtdetr-v2-int8/a.onnx')).existsSync(), isTrue);
  });

  test('every folder and file the program names in its data folder is one the script knows', () {
    final paths = AppPaths(r'C:\data');
    final named = {
      for (final e in [
        paths.logs,
        paths.runs,
        paths.models,
        paths.reports,
        paths.cache,
        paths.crashes,
        paths.fonts,
        paths.settingsTemplates,
        paths.customIcon.parent,
        paths.usageFile,
        paths.historyFile,
        paths.screenHistoryFile,
      ])
        p.basename(e.path),
    };
    final known = programDataEntries.map((e) => e.replaceAll('*', '')).toSet();
    expect(known.containsAll(named), isTrue, reason: '${named.difference(known)}');
    expect(known, contains(p.basename(paths.settingsFile.path)));
  });
}

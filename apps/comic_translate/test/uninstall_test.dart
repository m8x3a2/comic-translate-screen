// "Delete the program…": only what is plainly the program's goes: the
// default data folder whole, else the program's entries; the actual models
// folder kept when asked; the program's folder by its package's list; links
// never followed; the keys of one data folder only.

import 'dart:io';

import 'package:comic_translate/services/secure_secret_store.dart';
import 'package:comic_translate/services/uninstall.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// A folder tree for [planDataDeletion]: folder → its entries.
List<String> Function(String) _tree(Map<String, List<String>> folders) =>
    (dir) => [for (final name in folders[dir] ?? const <String>[]) p.windows.join(dir, name)];

void main() {
  const env = {'LOCALAPPDATA': r'C:\Users\me\AppData\Local', 'USERPROFILE': r'C:\Users\me'};
  const data = r'C:\Users\me\AppData\Local\ComicTranslateScreen';

  group('the data folder', () {
    test('whole only when it is the default one: a folder of the user\'s own with the same name is not', () {
      expect(isDefaultDataFolder(data, environment: env, isLink: (_) => false, windows: true), isTrue);
      expect(isDefaultDataFolder(data.toLowerCase(), environment: env, isLink: (_) => false, windows: true), isTrue);
      // Codex: CTS_DATA_DIR pointing at a folder named like the program's.
      expect(
        isDefaultDataFolder(
          r'D:\Mine\ComicTranslateScreen',
          environment: {...env, 'CTS_DATA_DIR': r'D:\Mine\ComicTranslateScreen'},
          isLink: (_) => false,
        ),
        isFalse,
      );
      expect(
        isDefaultDataFolder(data, environment: env, isLink: (_) => true, windows: true),
        isFalse,
        reason: 'a link',
      );
    });

    test('the default folder with nothing kept: one target, the folder', () {
      final plan = planDataDeletion(
        dataDir: data,
        defaultFolder: true,
        keepModels: false,
        modelsRoot: '$data\\models',
        list: _tree({}),
      );
      expect(plan, [data]);
    });

    test('a folder of the user\'s own: only the program\'s entries, never the user\'s files', () {
      const own = r'D:\Mine\ComicTranslateScreen';
      final plan = planDataDeletion(
        dataDir: own,
        defaultFolder: false,
        keepModels: false,
        modelsRoot: '$own\\models',
        list: _tree({
          own: ['settings.json', 'settings.json.bad-1', 'logs', 'models', 'web_chat', 'my_photos', 'thesis.docx'],
        }),
      );
      expect(
        plan.map(p.windows.basename),
        unorderedEquals(['settings.json', 'settings.json.bad-1', 'logs', 'models', 'web_chat']),
      );
    });

    test('keeping models nested in another folder (cache): that folder is gone through, the models stay', () {
      // Codex: "Models folder" chosen inside cache.
      final plan = planDataDeletion(
        dataDir: data,
        defaultFolder: true,
        keepModels: true,
        modelsRoot: '$data\\cache\\models',
        list: _tree({
          data: ['cache', 'logs', 'models', 'settings.json'],
          '$data\\cache': ['models', 'sessions'],
        }),
      );
      expect(plan, unorderedEquals(['$data\\cache\\sessions', '$data\\logs', '$data\\models', '$data\\settings.json']));
      expect(plan, isNot(contains('$data\\cache')));
      expect(plan, isNot(contains(data)));
    });

    test('keeping models in the usual place: everything else of the folder', () {
      final plan = planDataDeletion(
        dataDir: data,
        defaultFolder: true,
        keepModels: true,
        modelsRoot: '$data\\models',
        list: _tree({
          data: ['cache', 'models', 'web_chat'],
        }),
      );
      expect(plan, unorderedEquals(['$data\\cache', '$data\\web_chat']));
    });

    test('keeping models outside the data folder: the default folder goes whole', () {
      final plan = planDataDeletion(
        dataDir: data,
        defaultFolder: true,
        keepModels: true,
        modelsRoot: r'F:\models',
        list: _tree({}),
      );
      expect(plan, [data]);
    });
  });

  group('the program\'s folder', () {
    const program = r'D:\Apps\ComicTranslateScreen-0.1.8-windows-x64';

    test('only the entries its package lists; none without the list or with a path in it', () {
      expect(
        packageEntries(program, read: (_) => '\uFEFFcomic_translate.exe\r\ncts.exe\r\ndata\r\nflutter_windows.dll\r\n'),
        ['comic_translate.exe', 'cts.exe', 'data', 'flutter_windows.dll', packageListName],
      );
      expect(packageEntries(program, read: (_) => null), isNull);
      expect(packageEntries(program, read: (_) => throw const FileSystemException('none')), isNull);
      expect(packageEntries(program, read: (_) => 'comic_translate.exe\n..\\Desktop\n'), isNull);
      expect(packageEntries(program, read: (_) => 'comic_translate.exe\nC:\\Windows\n'), isNull);
      expect(packageEntries(program, read: (_) => 'readme.txt\n'), isNull, reason: 'not the program\'s list');
    });

    test('the script: listed entries one by one, the folder only when empty, a stranger file stays', () {
      final entries = packageEntries(program, read: (_) => 'comic_translate.exe\ndata\n')!;
      final s = windowsUninstallScript(
        pid: 4242,
        targets: [data, for (final e in entries) p.windows.join(program, e)],
        emptyDirs: [program],
      );
      expect(s, contains('tasklist /FI "PID eq 4242"'));
      expect(s.indexOf('goto wait'), lessThan(s.indexOf('call :rm')), reason: 'waits first');
      expect(s, contains('call :rm "$program\\comic_translate.exe"'));
      expect(s, contains('call :rm "$program\\data"'));
      expect(s, contains('rmdir "$program" 2>nul'));
      expect(s, isNot(contains('rmdir /s /q "$program"')), reason: 'never the whole folder');
      expect(s, contains('del "%~f0"'));
      expect(s, contains('\r\n'));
    });
  });

  test('links are removed themselves, never followed; "%" in a path survives "call"', () {
    final s = windowsUninstallScript(pid: 1, targets: [r'E:\My 100% stuff\logs'], explorerDir: r'E:\tools');
    expect(s, contains(r'call :rm "E:\My 100%%%% stuff\logs"'));
    // The attribute "l" (a junction or a symbolic link): rmdir without /s.
    expect(s, contains('if "%a:~8,1%"=="l" (rmdir "%~1" 2>nul || del /f /q "%~1" 2>nul & goto :done)'));
    expect(s, contains(r'start "" explorer.exe "E:\tools"'));
    // The subroutine is never run by falling through.
    expect(s.indexOf('del "%~f0"'), lessThan(s.indexOf(':rm\r\n')));
  });

  test('Android, keeping the models: everything else of the program goes, the actual models folder stays', () async {
    final root = await Directory.systemTemp.createTemp('cts_uninstall');
    addTearDown(() => root.delete(recursive: true));
    for (final f in [
      'settings.json',
      'logs/app.jsonl',
      'cache/models/m/a.onnx',
      'cache/sessions/x',
      'web_chat/recipes/x.json',
    ]) {
      File(p.join(root.path, f))
        ..createSync(recursive: true)
        ..writeAsStringSync('x');
    }
    final secrets = MemorySecretStore({'plugin.openrouter.api_key': 'k'});
    await clearAllButModels(root, secrets, modelsRoot: p.join(root.path, 'cache', 'models'));
    expect(await secrets.keys(), isEmpty);
    expect(root.listSync().map((e) => p.basename(e.path)), ['cache']);
    expect(File(p.join(root.path, 'cache/models/m/a.onnx')).existsSync(), isTrue);
    expect(Directory(p.join(root.path, 'cache/sessions')).existsSync(), isFalse);
  });

  test('keys: the default data folder under "cts.", any other under a prefix of its own', () {
    expect(SecureSecretStore.prefixFor(SecureSecretStore.scopeOf(data, defaultFolder: true)), 'cts.');
    final a = SecureSecretStore.prefixFor(SecureSecretStore.scopeOf(r'D:\test-copy', defaultFolder: false));
    final b = SecureSecretStore.prefixFor(SecureSecretStore.scopeOf(r'D:\other', defaultFolder: false));
    expect(a, startsWith('cts@'));
    expect(a, isNot(b));
    expect(a.startsWith('cts.'), isFalse, reason: 'the default folder never lists the keys of a copy');
    expect(
      SecureSecretStore.scopeOf(r'D:\Test-Copy', defaultFolder: false),
      SecureSecretStore.scopeOf(r'd:\test-copy', defaultFolder: false),
    );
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

  test('models kept in "data\\models" next to the program: the package\'s "data" is gone through, the models stay', () {
    const program = r'D:\Apps\ComicTranslateScreen-0.1.8-windows-x64';
    final entries = packageEntries(program, read: (_) => 'comic_translate.exe\ndata\n')!;
    final plan = keepFolder(
      [for (final e in entries) p.windows.join(program, e)],
      keep: '$program\\data\\models',
      list: _tree({
        '$program\\data': ['flutter_assets', 'icudtl.dat', 'models'],
      }),
    );
    expect(plan, contains('$program\\comic_translate.exe'));
    expect(plan, contains('$program\\data\\flutter_assets'));
    expect(plan, isNot(contains('$program\\data')));
    expect(plan, isNot(contains('$program\\data\\models')));
    // Nothing kept: "data" goes whole.
    final all = keepFolder([for (final e in entries) p.windows.join(program, e)], keep: null, list: _tree({}));
    expect(all, contains('$program\\data'));
  });
}

// Groups of the program's data in folders of the user's choice, each group
// its own (the owner's wishes of 2026-12-09/10): copied there, noted in the
// standard folder, the copies left behind go at the next start; a move cut
// off (the program stopped, the device off) loses nothing.

import 'dart:io';

import 'package:comic_translate/services/data_folder.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;
  late String standard;
  setUp(() {
    tmp = Directory.systemTemp.createTempSync('cts_data_folder_test_');
    standard = p.join(tmp.path, 'standard');
    File(p.join(standard, 'settings.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync('{"theme":"dark"}');
    File(p.join(standard, 'models', 'lama', 'model.onnx'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(1000, 1));
    File(p.join(standard, 'projects', 'Manga', 'a.ctsproj'))
      ..createSync(recursive: true)
      ..writeAsStringSync('project');
    File(p.join(standard, 'chats', 'c.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync('chat');
    File(p.join(standard, 'logs', 'app.jsonl'))
      ..createSync(recursive: true)
      ..writeAsStringSync('log');
    File(p.join(standard, 'autosave', 'recovery.ctsproj'))
      ..createSync(recursive: true)
      ..writeAsStringSync('unsaved');
    File(p.join(standard, 'cache', 'sessions', '20261210-111', 'page.png'))
      ..createSync(recursive: true)
      ..writeAsStringSync('open page');
    File(p.join(standard, 'cache', 'sessions', '20261201-222', 'page.png'))
      ..createSync(recursive: true)
      ..writeAsStringSync('old page');
    File(p.join(standard, 'crashes', 'x.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync('{}');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  /// The paths of the next start (the note read again).
  AppPaths start() => AppPaths.resolve(environment: const {}, standard: standard);

  test('problems: the program\'s own folder, one inside the other, inside the data', () {
    final paths = start();
    expect(checkDataFolder(paths, standard), DataFolderProblem.same);
    expect(checkDataFolder(paths, p.join(standard, 'inner')), DataFolderProblem.nested);
    expect(checkDataFolder(paths, tmp.path), DataFolderProblem.nested);
    expect(checkDataFolder(paths, p.join(tmp.path, 'mine')), isNull);
  });

  test('a folder inside another group\'s data is refused', () async {
    final comics = p.join(tmp.path, 'Comics');
    await moveData(start(), planDataMove(start(), {DataGroup.projects: comics}));
    expect(checkDataFolder(start(), p.join(comics, 'projects', 'History')), DataFolderProblem.insideData);
    expect(checkDataFolder(start(), comics), isNull, reason: 'beside the projects is fine');
  });

  test('each group to its own folder; the rest stays; the copies behind go at the next start; and back', () async {
    final comics = p.join(tmp.path, 'Comics');
    final big = p.join(tmp.path, 'Big disk');
    File(p.join(comics, 'my notes.txt'))
      ..createSync(recursive: true)
      ..writeAsStringSync('mine');
    final now = start();
    expect(groupSize(now, DataGroup.projects), 7);
    final plan = planDataMove(now, {DataGroup.projects: comics, DataGroup.models: big});
    expect([for (final m in plan.moves) m.group], [DataGroup.projects, DataGroup.models]);
    expect(plan.bytesTo, {p.normalize(comics): 7, p.normalize(big): 1000});
    final seen = <int>[];
    await moveData(now, plan, progress: seen.add);
    expect(seen.last, plan.bytes);
    expect(File(p.join(big, 'models', 'lama', 'model.onnx')).lengthSync(), 1000);
    expect(File(p.join(comics, 'projects', 'Manga', 'a.ctsproj')).readAsStringSync(), 'project');
    expect(File(p.join(standard, 'projects', 'Manga', 'a.ctsproj')).existsSync(), isTrue, reason: 'until the restart');
    expect(AppPaths.readLocation(standard).pending, isEmpty);

    // The next start: each group in its folder, the copies behind go.
    final next = start();
    expect(next.projects.path, p.join(p.normalize(comics), 'projects'));
    expect(next.models.path, p.join(p.normalize(big), 'models'));
    expect(next.settingsFile.path, p.join(p.normalize(standard), 'settings.json'));
    expect(await finishDataMove(next), 2);
    expect(Directory(p.join(standard, 'projects')).existsSync(), isFalse);
    expect(Directory(p.join(standard, 'models')).existsSync(), isFalse);
    expect(AppPaths.readLocation(standard).cleanup, isEmpty);
    expect(await finishDataMove(next), 0);

    // The models next to the projects.
    await moveData(next, planDataMove(next, {DataGroup.models: comics}));
    final third = start();
    await finishDataMove(third);
    expect(third.folders, {p.normalize(comics)});
    expect(Directory(p.join(big, 'models')).existsSync(), isFalse);

    // The chosen ones back: my folder keeps what was mine, the note goes.
    await moveData(third, planDataMove(third, {DataGroup.projects: null, DataGroup.models: null}));
    final last = start();
    expect(last.chosen, isFalse);
    await finishDataMove(last);
    expect(File(p.join(standard, AppPaths.locationFileName)).existsSync(), isFalse);
    expect(Directory(comics).listSync().map((e) => p.basename(e.path)), ['my notes.txt']);
    expect(File(p.join(standard, 'projects', 'Manga', 'a.ctsproj')).readAsStringSync(), 'project');
    expect(File(p.join(standard, 'models', 'lama', 'model.onnx')).lengthSync(), 1000);
  });

  test('a move cut off (the program stopped, the device off): the old places stay, its copies go', () async {
    final comics = p.join(tmp.path, 'Comics');
    final plan = planDataMove(start(), {DataGroup.projects: comics, DataGroup.history: comics});
    // As moveData leaves it when stopped while copying: the note names the
    // copies about to be made, one file half written, nothing else.
    AppPaths.writeLocation(standard, pending: [p.join(comics, 'projects'), p.join(comics, 'chats')]);
    File(p.join(comics, 'projects', 'Manga', 'a.ctsproj$partSuffix'))
      ..createSync(recursive: true)
      ..writeAsStringSync('proj');
    final next = start();
    expect(next.chosen, isFalse, reason: 'the data are read where they were');
    expect(next.projects.path, p.join(p.normalize(standard), 'projects'));
    expect(await finishDataMove(next), 1);
    expect(Directory(p.join(comics, 'projects')).existsSync(), isFalse);
    expect(File(p.join(standard, 'projects', 'Manga', 'a.ctsproj')).readAsStringSync(), 'project');
    expect(File(p.join(standard, AppPaths.locationFileName)).existsSync(), isFalse);

    // Done again: it goes through.
    await moveData(start(), plan);
    expect(start().projects.path, p.join(p.normalize(comics), 'projects'));
  });

  test('a move done again after being cut off: files copied whole are not copied twice', () async {
    final comics = p.join(tmp.path, 'Comics');
    // The first try copied the project whole before it stopped.
    File(p.join(comics, 'projects', 'Manga', 'a.ctsproj'))
      ..createSync(recursive: true)
      ..writeAsStringSync('project');
    await moveData(start(), planDataMove(start(), {DataGroup.projects: comics}));
    expect(
      Directory(p.join(comics, 'projects', 'Manga')).listSync().map((e) => p.basename(e.path)),
      ['a.ctsproj'],
      reason: 'no "a (2)" of the same file, no part left',
    );
  });

  test(
    'a folder that has the program\'s data already (installed again): theirs win, my projects go next to them',
    () async {
      final mine = p.join(tmp.path, 'Old');
      File(p.join(mine, 'settings.json'))
        ..createSync(recursive: true)
        ..writeAsStringSync('{"theme":"light"}');
      File(p.join(mine, 'projects', 'Manga', 'a.ctsproj'))
        ..createSync(recursive: true)
        ..writeAsStringSync('old project');
      final plan = planDataMove(start(), {DataGroup.settings: mine, DataGroup.projects: mine});
      expect(plan.moves.every((m) => m.existing), isTrue);
      await moveData(start(), plan);
      expect(File(p.join(mine, 'settings.json')).readAsStringSync(), '{"theme":"light"}');
      expect(File(p.join(mine, 'projects', 'Manga', 'a.ctsproj')).readAsStringSync(), 'old project');
      expect(File(p.join(mine, 'projects', 'Manga', 'a (2).ctsproj')).readAsStringSync(), 'project');
      expect(start().settingsFile.path, p.join(p.normalize(mine), 'settings.json'));
    },
  );

  test('the models folder set apart is neither copied nor deleted', () async {
    final shared = p.join(tmp.path, 'ComicTranslateScreen');
    final models = p.join(shared, 'models');
    File(p.join(models, 'paddleocr_vl', 'model.gguf'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(500, 2));
    final plan = planDataMove(start(), {DataGroup.models: shared}, keep: [models]);
    expect(plan.moves.single.entries, [p.join(standard, 'models')]);
    await moveData(start(), plan);
    await finishDataMove(start(), keep: [models]);
    final back = planDataMove(start(), {DataGroup.models: null}, keep: [models]);
    expect(back.moves.single.entries, isEmpty);
    await moveData(start(), back);
    await finishDataMove(start(), keep: [models]);
    expect(File(p.join(models, 'paddleocr_vl', 'model.gguf')).lengthSync(), 500);
  });

  test('a note of before the groups: the old folder loses only the program\'s entries', () async {
    final old = p.join(tmp.path, 'Old');
    File(p.join(old, 'logs', 'app.jsonl'))
      ..createSync(recursive: true)
      ..writeAsStringSync('log');
    File(p.join(old, 'my notes.txt')).writeAsStringSync('mine');
    File(
      p.join(standard, AppPaths.locationFileName),
    ).writeAsStringSync('{"previous": ${'"${old.replaceAll(r'\', r'\\')}"'}}');
    await finishDataMove(start());
    expect(Directory(old).listSync().map((e) => p.basename(e.path)), ['my notes.txt']);
  });

  test('clearing: the service files but the crash copy and the pages open now; the history whole', () async {
    final paths = start();
    final service = clearableEntries(paths, DataGroup.service, keepSession: (s) => s.endsWith('-111'));
    expect(service.map((e) => p.relative(e, from: standard)).toSet(), {
      'logs',
      p.join('cache', 'sessions', '20261201-222'),
    });
    expect(await clearEntries(service), 3 + 8);
    expect(File(p.join(standard, 'autosave', 'recovery.ctsproj')).existsSync(), isTrue);
    expect(File(p.join(standard, 'cache', 'sessions', '20261210-111', 'page.png')).existsSync(), isTrue);
    expect(clearableEntries(paths, DataGroup.history).map(p.basename), ['chats']);
  });

  test('the recent and pinned projects follow their group, before and after the copies behind go', () async {
    final mine = p.join(tmp.path, 'mine');
    final old = p.join(standard, 'projects', 'Manga', 'a.ctsproj');
    AppSettings settings() => AppSettings()
      ..recentProjects.addAll([old, p.join(tmp.path, 'elsewhere.ctsproj')])
      ..pinnedProjects.add(old)
      ..readingPlaces[old] = 'page 3';
    await moveData(start(), planDataMove(start(), {DataGroup.projects: mine}));
    final moved = p.join(p.normalize(mine), 'projects', 'Manga', 'a.ctsproj');

    // The next start, the copies behind still there.
    final next = start();
    final first = settings();
    expect(followMovedPaths(first, next, formerEntries(next, AppPaths.readLocation(standard))), isTrue);
    expect(first.recentProjects, [moved, p.join(tmp.path, 'elsewhere.ctsproj')]);
    expect(first.pinnedProjects, [moved]);
    expect(first.readingPlaces, {moved: 'page 3'});

    // Lists of before, the copies gone (the phone of 2026-12-09): still found.
    await finishDataMove(next);
    final late = settings();
    expect(followMovedPaths(late, start(), formerEntries(start(), AppPaths.readLocation(standard))), isTrue);
    expect(late.recentProjects.first, moved);
    expect(followMovedPaths(late, start(), formerEntries(start(), AppPaths.readLocation(standard))), isFalse);

    // And back: the lists follow again.
    await moveData(start(), planDataMove(start(), {DataGroup.projects: null}));
    final back = start();
    expect(followMovedPaths(late, back, formerEntries(back, AppPaths.readLocation(standard))), isTrue);
    expect(late.recentProjects.first, p.join(p.normalize(standard), 'projects', 'Manga', 'a.ctsproj'));
  });
}

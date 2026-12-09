// Groups of the program's data in a folder of the user's choice (the
// owner's wishes of 2026-12-09): what is ticked is copied there, noted in
// the standard folder, the copies left behind go at the next start; what is
// not ticked keeps working in the program's folder.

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
    File(p.join(standard, 'crashes', 'x.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync('{}');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  /// The paths of the next start (the note read again).
  AppPaths start() => AppPaths.resolve(environment: const {}, standard: standard);

  test('problems: the program\'s own folder, one inside the other', () {
    expect(checkDataFolder(standard, standard), DataFolderProblem.same);
    expect(checkDataFolder(standard, p.join(standard, 'inner')), DataFolderProblem.nested);
    expect(checkDataFolder(standard, tmp.path), DataFolderProblem.nested);
    expect(checkDataFolder(standard, p.join(tmp.path, 'mine')), isNull);
  });

  test('projects and models to my folder; the rest stays; the copies behind go at the next start; and back', () async {
    final mine = p.join(tmp.path, 'My comics');
    File(p.join(mine, 'my notes.txt'))
      ..createSync(recursive: true)
      ..writeAsStringSync('mine');
    final now = start();
    expect(groupSize(now, DataGroup.projects), 7);
    final plan = planDataMove(now, place: mine, groups: {DataGroup.projects, DataGroup.models});
    expect([for (final m in plan.moves) m.group], [DataGroup.projects, DataGroup.models]);
    expect((plan.bytes, plan.moves.any((m) => m.existing)), (1007, false));
    final seen = <int>[];
    await moveData(now, plan, progress: seen.add);
    expect(seen.last, plan.bytes);
    expect(File(p.join(mine, 'models', 'lama', 'model.onnx')).lengthSync(), 1000);
    expect(File(p.join(mine, 'projects', 'Manga', 'a.ctsproj')).readAsStringSync(), 'project');
    expect(File(p.join(standard, 'projects', 'Manga', 'a.ctsproj')).existsSync(), isTrue, reason: 'until the restart');

    // The next start: the groups are in my folder, the copies behind go.
    final next = start();
    expect(next.projects.path, p.join(p.normalize(mine), 'projects'));
    expect(next.settingsFile.path, p.join(p.normalize(standard), 'settings.json'));
    expect(await finishDataMove(next), 2);
    expect(Directory(standard).listSync().map((e) => p.basename(e.path)).toSet(), {
      'settings.json',
      'chats',
      'crashes',
      AppPaths.locationFileName,
    });
    expect(AppPaths.readLocation(standard).cleanup, isEmpty);
    expect(await finishDataMove(next), 0);

    // Only the models back: the projects stay in my folder.
    await moveData(next, planDataMove(next, place: mine, groups: {DataGroup.projects}));
    final third = start();
    await finishDataMove(third);
    expect(third.models.path, p.join(p.normalize(standard), 'models'));
    expect(File(p.join(standard, 'models', 'lama', 'model.onnx')).lengthSync(), 1000);
    expect(Directory(p.join(mine, 'models')).existsSync(), isFalse);

    // Everything back: my folder keeps what was mine, the note goes.
    await moveData(third, planDataMove(third, groups: const {}));
    final last = start();
    expect(last.chosen, isFalse);
    await finishDataMove(last);
    expect(File(p.join(standard, AppPaths.locationFileName)).existsSync(), isFalse);
    expect(Directory(mine).listSync().map((e) => p.basename(e.path)), ['my notes.txt']);
    expect(File(p.join(standard, 'projects', 'Manga', 'a.ctsproj')).readAsStringSync(), 'project');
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
      final plan = planDataMove(start(), place: mine, groups: {DataGroup.settings, DataGroup.projects});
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
    // The models were moved there apart before; the projects follow.
    final plan = planDataMove(start(), place: shared, groups: {DataGroup.projects, DataGroup.models}, keep: [models]);
    expect(plan.moves.where((m) => m.group == DataGroup.models).single.entries, [p.join(standard, 'models')]);
    // Back: the models apart are not taken along.
    await moveData(start(), planDataMove(start(), place: shared, groups: {DataGroup.models}));
    await finishDataMove(start(), keep: [models]);
    final back = planDataMove(start(), groups: const {}, keep: [models]);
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
    File(p.join(standard, AppPaths.locationFileName))
        .writeAsStringSync('{"previous": ${'"${old.replaceAll(r'\', r'\\')}"'}}');
    await finishDataMove(start());
    expect(Directory(old).listSync().map((e) => p.basename(e.path)), ['my notes.txt']);
  });

  test('the recent and pinned projects follow their group, before and after the copies behind go', () async {
    final mine = p.join(tmp.path, 'mine');
    final old = p.join(standard, 'projects', 'Manga', 'a.ctsproj');
    AppSettings settings() => AppSettings()
      ..recentProjects.addAll([old, p.join(tmp.path, 'elsewhere.ctsproj')])
      ..pinnedProjects.add(old)
      ..readingPlaces[old] = 'page 3';
    await moveData(start(), planDataMove(start(), place: mine, groups: {DataGroup.projects}));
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
    await moveData(start(), planDataMove(start(), groups: const {}));
    final back = start();
    expect(followMovedPaths(late, back, formerEntries(back, AppPaths.readLocation(standard))), isTrue);
    expect(late.recentProjects.first, p.join(p.normalize(standard), 'projects', 'Manga', 'a.ctsproj'));
  });
}

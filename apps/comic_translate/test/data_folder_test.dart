// The program's data in a folder of the user's choice (the owner's wish of
// 2026-12-09): copied, noted in the standard folder, the old one emptied of
// the program's entries at the next start, and back again.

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
    File(p.join(standard, 'projects', 'a.ctsproj'))
      ..createSync(recursive: true)
      ..writeAsStringSync('project');
  });
  tearDown(() => tmp.deleteSync(recursive: true));

  test('problems: the same folder, one inside the other', () {
    expect(checkDataFolder(standard, standard), DataFolderProblem.same);
    expect(checkDataFolder(standard, p.join(standard, 'inner')), DataFolderProblem.nested);
    expect(checkDataFolder(standard, tmp.path), DataFolderProblem.nested);
    expect(checkDataFolder(standard, p.join(tmp.path, 'mine')), isNull);
  });

  test('moved, the old folder emptied at the next start, the user\'s own files kept; and back', () async {
    final mine = p.join(tmp.path, 'My comics');
    File(p.join(mine, 'my notes.txt'))
      ..createSync(recursive: true)
      ..writeAsStringSync('mine');
    final plan = planDataFolderMove(standard, mine, standard: standard);
    expect((plan.existing, plan.bytes), (false, 1000 + 7 + 16));
    final seen = <int>[];
    await moveDataFolder(from: standard, to: mine, standard: standard, progress: seen.add);
    expect(seen.last, plan.bytes);
    expect(File(p.join(mine, 'models', 'lama', 'model.onnx')).lengthSync(), 1000);
    expect(File(p.join(mine, 'settings.json')).readAsStringSync(), '{"theme":"dark"}');
    expect(AppPaths.readLocation(standard).root, mine);
    expect(File(p.join(standard, 'settings.json')).existsSync(), isTrue, reason: 'nothing goes before the restart');

    // The next start.
    final paths = AppPaths(mine, chosen: true);
    expect(await finishDataFolderMove(paths, standard: standard), 3);
    expect(Directory(standard).listSync().map((e) => p.basename(e.path)), [AppPaths.locationFileName]);
    expect(AppPaths.readLocation(standard).previous, isNull);
    expect(AppPaths.readLocation(standard).root, mine);

    // And back: the user's folder keeps what was theirs.
    await moveDataFolder(from: mine, to: standard, standard: standard);
    expect(File(p.join(standard, AppPaths.locationFileName)).existsSync(), isTrue, reason: 'the old folder to empty');
    await finishDataFolderMove(AppPaths(standard), standard: standard);
    expect(File(p.join(standard, AppPaths.locationFileName)).existsSync(), isFalse);
    expect(Directory(mine).listSync().map((e) => p.basename(e.path)), ['my notes.txt']);
    expect(File(p.join(standard, 'projects', 'a.ctsproj')).readAsStringSync(), 'project');
  });

  test('a folder that already holds the program\'s data is taken as it is; the current one stays', () async {
    final other = p.join(tmp.path, 'Other');
    File(p.join(other, 'settings.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync('{}');
    expect(planDataFolderMove(standard, other, standard: standard).existing, isTrue);
    await moveDataFolder(from: standard, to: other, standard: standard);
    expect(File(p.join(other, 'settings.json')).readAsStringSync(), '{}');
    expect(AppPaths.readLocation(standard).previous, isNull);
    expect(await finishDataFolderMove(AppPaths(other, chosen: true), standard: standard), 0);
    expect(File(p.join(standard, 'projects', 'a.ctsproj')).existsSync(), isTrue);
  });

  test('the models folder set apart is neither copied nor deleted with the data', () async {
    // The models were moved to the shared folder before (Android), the data follow.
    final shared = p.join(tmp.path, 'ComicTranslateScreen');
    final models = p.join(shared, 'models');
    File(p.join(models, 'paddleocr_vl', 'model.gguf'))
      ..createSync(recursive: true)
      ..writeAsBytesSync(List.filled(500, 2));
    await moveDataFolder(from: standard, to: shared, standard: standard, keep: [models]);
    expect(
      File(p.join(shared, 'models', 'lama', 'model.onnx')).existsSync(),
      isTrue,
      reason: 'the private ones join them',
    );
    await finishDataFolderMove(AppPaths(shared, chosen: true), standard: standard, keep: [models]);

    // And back: the models stay in the shared folder.
    final plan = planDataFolderMove(shared, standard, standard: standard, keep: [models]);
    expect(plan.entries.map(p.basename), isNot(contains('models')));
    await moveDataFolder(from: shared, to: standard, standard: standard, keep: [models]);
    await finishDataFolderMove(AppPaths(standard), standard: standard, keep: [models]);
    expect(File(p.join(models, 'paddleocr_vl', 'model.gguf')).lengthSync(), 500);
    expect(File(p.join(models, 'lama', 'model.onnx')).existsSync(), isTrue);
    expect(Directory(shared).listSync().map((e) => p.basename(e.path)), ['models']);
    expect(File(p.join(standard, 'projects', 'a.ctsproj')).readAsStringSync(), 'project');
  });
}

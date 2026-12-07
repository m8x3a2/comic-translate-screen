import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:ct_core/ct_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

// The text crash_guard.cpp writes (the real crash of 2026-11-21, shortened).
const _crashText = '''kind=exception
code=0xC0000005
name=access_violation
where=flutter_windows.dll+0x3ff05
version=0.1.7+8
process=gui
pid=16788
thread=1234
access=read 0x8
frames:
  flutter_windows.dll+0x3ff05
  UIAutomationCore.dll+0x1a2b
  comic_translate.exe+0x1234
''';

void main() {
  late Directory tmp;
  late AppPaths paths;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('crash_records_');
    paths = AppPaths(tmp.path);
    paths.crashes.createSync(recursive: true);
  });

  tearDown(() => tmp.deleteSync(recursive: true));

  File write(String name, String text) => File(p.join(paths.crashes.path, name))..writeAsStringSync(text);

  test('a crash file: fields, frames, time from the name, place', () {
    write('crash-20261121-233848.txt', _crashText);
    final r = CrashRecords(paths).all().single;
    expect(r.crashed, isTrue);
    expect(r.time, DateTime(2026, 11, 21, 23, 38, 48));
    expect(r.code, '0xC0000005');
    expect(r.name, 'access_violation');
    expect(r.where, 'flutter_windows.dll+0x3ff05');
    expect(r.fields['access'], 'read 0x8');
    expect(r.frames, ['flutter_windows.dll+0x3ff05', 'UIAutomationCore.dll+0x1a2b', 'comic_translate.exe+0x1234']);
    expect(r.place, CrashPlace.windowEngine);
    expect(r.gui, isTrue);
  });

  test('an unclean end: time from "started", or from the FILETIME of the name', () {
    write(
      'unclean-134087999280000000-42.json',
      jsonEncode({'pid': 42, 'start': 134087999280000000, 'started': '2026-11-25T11:43:14Z', 'version': '0.1.7+8'}),
    );
    write('unclean-134087999280000000-43.json', '{"pid":43,'); // cut off
    final all = CrashRecords(paths).all();
    expect(all, hasLength(2));
    expect(all.every((r) => !r.crashed), isTrue);
    final full = all.firstWhere((r) => r.id.endsWith('-42.json'));
    expect(full.time, DateTime.utc(2026, 11, 25, 11, 43, 14).toLocal());
    expect(full.version, '0.1.7+8');
    final cut = all.firstWhere((r) => r.id.endsWith('-43.json'));
    // 134087999280000000 × 100 ns after 1601 = 2025-11-28 (just a number to check the sum)
    expect(cut.time, DateTime.utc(1601).add(const Duration(microseconds: 13408799928000000)).toLocal());
  });

  test('places by module', () {
    expect(CrashRecord.placeOf('onnxruntime.dll+0x1'), CrashPlace.neuralEngine);
    expect(CrashRecord.placeOf('DirectML.dll+0x1'), CrashPlace.neuralEngine);
    expect(CrashRecord.placeOf('ggml-cpu.dll+0x1'), CrashPlace.languageModels);
    expect(CrashRecord.placeOf('llama.dll+0x1'), CrashPlace.languageModels);
    expect(CrashRecord.placeOf('dartcv.dll+0x1'), CrashPlace.pictures);
    expect(CrashRecord.placeOf('comic_translate.exe+0x1'), CrashPlace.program);
    expect(CrashRecord.placeOf('ntdll.dll+0x1'), CrashPlace.other);
    expect(CrashRecord.placeOf(null), CrashPlace.other);
  });

  test('unseen until marked; oldest first', () {
    write('crash-20261121-233848.txt', _crashText);
    write('crash-20261122-101010.txt', _crashText);
    final records = CrashRecords(paths);
    expect(records.unseen().map((r) => r.id), ['crash-20261121-233848.txt', 'crash-20261122-101010.txt']);
    records.markSeen(records.unseen().take(1));
    expect(records.unseen().map((r) => r.id), ['crash-20261122-101010.txt']);
    records.markSeen(records.unseen());
    expect(records.unseen(), isEmpty);
    write('crash-20261123-000000.txt', _crashText);
    expect(records.unseen().map((r) => r.id), ['crash-20261123-000000.txt']);
  });

  test('prune keeps the newest, with their minidumps', () {
    for (var i = 0; i < CrashRecords.keep + 3; i++) {
      final stamp = '202611${(i + 1).toString().padLeft(2, '0')}-120000';
      write('crash-$stamp.txt', _crashText);
      write('crash-$stamp.dmp', 'dump');
    }
    CrashRecords(paths).prune();
    final left = paths.crashes.listSync().map((e) => p.basename(e.path)).toList()..sort();
    expect(left.where((n) => n.endsWith('.txt')), hasLength(CrashRecords.keep));
    expect(left.where((n) => n.endsWith('.dmp')), hasLength(CrashRecords.keep));
    expect(left, isNot(contains('crash-20261101-120000.txt')));
    expect(left, isNot(contains('crash-20261101-120000.dmp')));
  });

  test('a bug report takes the records, not the minidumps', () async {
    write('crash-20261121-233848.txt', _crashText);
    write('crash-20261121-233848.dmp', 'secret memory');
    final zip = await BugReportBuilder(paths: paths, redactor: Redactor()).build(environment: const {});
    final archive = ZipDecoder().decodeBytes(zip.readAsBytesSync());
    final names = archive.files.map((f) => f.name).toList();
    expect(names, contains('crashes/crash-20261121-233848.txt'));
    expect(names.where((n) => n.endsWith('.dmp')), isEmpty);
  });
}

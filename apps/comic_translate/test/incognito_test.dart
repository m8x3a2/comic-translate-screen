// Incognito (a wish of 2026-12-05): what was there before comes back on
// leaving, what the session made goes; a crash leaves the marker for the
// next start.

import 'dart:convert';
import 'dart:io';

import 'package:comic_translate/state/incognito.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late AppPaths paths;
  setUp(() {
    root = Directory.systemTemp.createTempSync('cts_incognito_');
    paths = AppPaths(root.path);
  });
  tearDown(() => root.deleteSync(recursive: true));

  test('leaving puts back the histories, the log and the recent lists; the session\'s cache goes', () async {
    paths.historyFile.writeAsStringSync('before');
    paths.appLog.parent.createSync(recursive: true);
    paths.appLog.writeAsStringSync('{"line":1}\n');
    final old = File(p.join(paths.cache.path, 'sessions', 'old', 'page.png'))..createSync(recursive: true);
    final settings = AppSettings()
      ..recentProjects = ['a.ctsproj']
      ..recentSources = ['Japanese'];
    final snapshot = IncognitoSnapshot(Directory(p.join(root.path, 'incognito')));
    await snapshot.take(paths, settings);
    expect(snapshot.marker.existsSync(), isTrue, reason: 'a crash leaves it for the next start');

    // The session: a history written, a new screen history, log lines,
    // pages opened, a project and a language remembered.
    await Future<void>.delayed(const Duration(milliseconds: 20));
    paths.historyFile.writeAsStringSync('during');
    paths.screenHistoryFile.writeAsStringSync('{"read":"secret"}\n');
    paths.appLog.writeAsStringSync('{"line":2}\n', mode: FileMode.append);
    final opened = Directory(p.join(paths.cache.path, 'opened', '1'))..createSync(recursive: true);
    final session = Directory(p.join(paths.cache.path, 'sessions', 'new'))..createSync(recursive: true);
    settings
      ..recentProjects = ['b.ctsproj', 'a.ctsproj']
      ..recentSources = ['Korean', 'Japanese'];

    final recent = await snapshot.restore(paths);
    recent(settings);
    expect(paths.historyFile.readAsStringSync(), 'before');
    expect(paths.screenHistoryFile.existsSync(), isFalse, reason: 'there was none before');
    expect(paths.appLog.readAsStringSync(), '{"line":1}\n');
    expect(opened.existsSync(), isFalse);
    expect(session.existsSync(), isFalse);
    expect(old.existsSync(), isTrue, reason: 'what was there before stays');
    expect(settings.recentProjects, ['a.ctsproj']);
    expect(settings.recentSources, ['Japanese']);
    expect(snapshot.dir.existsSync(), isFalse);
    expect(jsonEncode(settings.toJson()), isNot(contains('b.ctsproj')));
  });
}

// Settings → Storage (the owner's wishes of 2026-12-10): each group with its
// folder, moved from its menu to a folder already chosen or another, back
// with one button; the projects cleared only once "delete" is typed.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/services/project_files.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/ui/settings/sections/storage_section.dart';
import 'package:comic_translate/ui/settings/storage_actions.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/fake_plugins.dart';

void main() {
  late Directory dir;
  late AppServices services;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cts_storage_test_');
    final data = p.join(dir.path, 'data');
    File(p.join(data, 'projects', 'a.ctsproj'))
      ..createSync(recursive: true)
      ..writeAsStringSync('project');
    File(p.join(data, 'chats', 'c.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync('chat');
  });

  tearDown(() async {
    debugPickDataFolder = null;
    debugRestart = null;
    deleteProject = deleteProjectFile;
    await services.dispose();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // still open; the folder is in temp
    }
  });

  Future<ProviderContainer> show(WidgetTester tester) async {
    services = (await tester.runAsync(
      () async => AppServices.create(
        dataDirOverride: p.join(dir.path, 'data'),
        secretStore: MemorySecretStore(),
        registry: fakeRegistry(),
      ),
    ))!;
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(fakeSettings()),
        workerRegistryProvider.overrideWithValue(fakeRegistry),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: SingleChildScrollView(child: StorageSection())),
        ),
      ),
    );
    await settle(tester);
    return container;
  }

  testWidgets('each group and where it is; the projects moved to a folder picked, the program restarts', (
    tester,
  ) async {
    final mine = p.join(dir.path, 'My comics');
    var restarted = 0;
    debugPickDataFolder = () async => mine;
    debugRestart = () => restarted++;
    await show(tester);
    expect(find.text('В папке программы'), findsNWidgets(DataGroup.values.length));
    expect(find.textContaining('Программа занимает: 11 B'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('storage-menu-projects')));
    await tester.pumpAndSettle();
    // The move starts here and continues after the dialogs close. It uses
    // real file I/O, so start its future outside the widget test's fake clock.
    final move = tester.widget<MenuItemButton>(find.byKey(const ValueKey('storage-move-projects')));
    await tester.runAsync(() async {
      move.onPressed!();
    });
    await settle(tester);
    // No folder chosen yet: only "Another folder…".
    expect(find.byKey(const ValueKey('storage-target-home')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('storage-target-other')));
    await settle(tester);
    expect(find.textContaining('Проекты · 7 B'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('storage-move-confirm')));
    await settle(tester);
    expect(restarted, 1);
    expect(File(p.join(mine, 'projects', 'a.ctsproj')).readAsStringSync(), 'project');
    expect(AppPaths.readLocation(services.paths.standard).places, {DataGroup.projects: p.normalize(mine)});
  });

  testWidgets('the projects cleared only once "delete" is typed', (tester) async {
    final deleted = <String>[];
    deleteProject = (path) async {
      deleted.add(path);
      Directory(path).deleteSync(recursive: true);
      return false;
    };
    await show(tester);
    await tester.tap(find.byKey(const ValueKey('storage-menu-projects')));
    await tester.pumpAndSettle();
    final clear = tester.widget<MenuItemButton>(find.byKey(const ValueKey('storage-clear-projects')));
    await tester.runAsync(() async {
      clear.onPressed!();
    });
    await settle(tester);
    final yes = find.byKey(const ValueKey('storage-clear-confirm'));
    expect(tester.widget<FilledButton>(yes).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('storage-clear-word')), 'delet');
    await tester.pump();
    expect(tester.widget<FilledButton>(yes).onPressed, isNull);
    await tester.enterText(find.byKey(const ValueKey('storage-clear-word')), 'delete');
    await tester.pump();
    await tester.tap(yes);
    await settle(tester);
    expect(Directory(p.join(dir.path, 'data', 'projects')).existsSync(), isFalse);
    expect(File(p.join(dir.path, 'data', 'chats', 'c.json')).existsSync(), isTrue, reason: 'only that group');
  });
}

/// Files, the other isolate and the dialogs: real time between frames.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
  }
  await tester.pumpAndSettle();
}

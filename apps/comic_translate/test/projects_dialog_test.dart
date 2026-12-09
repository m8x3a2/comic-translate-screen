// The recent projects as cards with their first page (the owner's idea of
// 2026-12-09): a submenu of names is no good when there are many projects.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/ui/shell_full/projects_dialog.dart';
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
    dir = Directory.systemTemp.createTempSync('cts_projects_dialog_test_');
    services = AppServices.create(
      dataDirOverride: dir.path,
      secretStore: MemorySecretStore(),
      registry: fakeRegistry(),
    );
  });

  tearDown(() async {
    await services.dispose();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // still open; the folder is in temp
    }
  });

  /// A project of [pages] pages, the first one a small picture.
  String project(String name, int pages) {
    final png = File(p.join(dir.path, '$name.png'))
      ..writeAsBytesSync(ImageCodec.encodePng(RgbImage.filled(8, 12, 200, 40, 40)));
    final path = p.join(dir.path, '$name.ctsproj');
    ProjectFile.save(
      path,
      ProjectData(
        pages: [for (var i = 0; i < pages; i++) ProjectPage(id: '$i', name: '$i.png', image: png.path)],
      ),
    );
    return path;
  }

  testWidgets('cards show the first page, pages and folder; one opens, one is taken off, a name is found', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final names = ['Witch chapter 1', 'Witch chapter 2', 'Pirates', 'Robots', 'Dragons'];
    final paths = await tester.runAsync(() async => [for (final (i, n) in names.indexed) project(n, i + 1)]);
    final missing = p.join(dir.path, 'Gone.ctsproj');
    final settings = fakeSettings()..recentProjects.addAll([...paths!, missing]);
    final container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(settings),
        workerRegistryProvider.overrideWithValue(fakeRegistry),
      ],
    );
    addTearDown(container.dispose);
    ProjectChoice? chosen;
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
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => chosen = await showProjectsDialog(context),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // The previews are read in another isolate.
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 2)));
    await tester.pumpAndSettle();

    expect(find.text('Недавние проекты'), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(5), reason: 'the first page of each project that is there');
    expect(find.textContaining('3 страницы'), findsOneWidget);
    expect(find.textContaining('5 страниц'), findsOneWidget);
    expect(find.text('Файл не найден'), findsOneWidget);

    // Found by name.
    await tester.enterText(find.byKey(const ValueKey('projects-find')), 'witch');
    await tester.pumpAndSettle();
    expect(find.byType(Card), findsNWidgets(2));

    // Taken off the list: the file stays.
    await tester.tap(find.byKey(const ValueKey('project-forget-Witch chapter 1.ctsproj')));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).recentProjects, isNot(contains(paths[0])));
    expect(File(paths[0]).existsSync(), isTrue);

    await tester.tap(find.byKey(const ValueKey('project-card-Witch chapter 2.ctsproj')));
    await tester.pumpAndSettle();
    expect(chosen, (path: paths[1], browse: false));

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('projects-open-other')));
    await tester.pumpAndSettle();
    expect(chosen, (path: null, browse: true));
  });
}

// All the projects on a page of the whole window (the owner's wishes of
// 2026-12-09): the first page of each, found, ordered, managed.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/services/project_files.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/ui/projects/projects_page.dart';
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
    dir = Directory.systemTemp.createTempSync('cts_projects_page_test_');
    services = AppServices.create(
      dataDirOverride: dir.path,
      secretStore: MemorySecretStore(),
      registry: fakeRegistry(),
    );
  });

  tearDown(() async {
    deleteProject = deleteProjectFile;
    await services.dispose();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // still open; the folder is in temp
    }
  });

  /// A project of [pages] pages in [folder], the first page a small picture.
  String project(String folder, String name, int pages) {
    Directory(folder).createSync(recursive: true);
    final png = File(p.join(dir.path, '$name.png'))
      ..writeAsBytesSync(ImageCodec.encodePng(RgbImage.filled(8, 12, 200, 40, 40)));
    final path = p.join(folder, '$name.ctsproj');
    ProjectFile.save(
      path,
      ProjectData(
        pages: [for (var i = 0; i < pages; i++) ProjectPage(id: '$i', name: '$i.png', image: png.path)],
      ),
    );
    return path;
  }

  group('project files', () {
    test('the recent ones in order, then the others of the projects folder; a gone one shows', () {
      final folder = p.join(dir.path, 'projects');
      final a = project(folder, 'A', 1);
      final b = project(folder, 'B', 1);
      final elsewhere = project(p.join(dir.path, 'elsewhere'), 'C', 1);
      final gone = p.join(dir.path, 'Gone.ctsproj');
      final entries = listProjectsNow(recent: [elsewhere, gone, b], projectsDir: folder);
      expect([for (final e in entries) e.name], ['C', 'Gone', 'B', 'A']);
      expect([for (final e in entries) e.recent], [0, 1, 2, null]);
      expect(entries[1].exists, isFalse);
      expect(entries.first.bytes, greaterThan(0));
      expect(a, entries.last.path);
    });

    test('ordered and found', () {
      final now = DateTime(2026, 12, 9);
      final entries = [
        ProjectEntry(path: '/p/b.ctsproj', modified: now, bytes: 10, recent: 1),
        ProjectEntry(path: '/p/A.ctsproj', modified: now.subtract(const Duration(days: 2)), bytes: 30),
        ProjectEntry(path: '/q/c.ctsproj', modified: now.add(const Duration(days: 1)), bytes: 20),
        const ProjectEntry(path: '/p/d.ctsproj', recent: 0),
      ];
      List<String> names(List<ProjectEntry> list) => [for (final e in list) e.name];
      expect(names(sortProjects(entries, ProjectOrder.recent)), ['d', 'b', 'c', 'A']);
      expect(names(sortProjects(entries, ProjectOrder.modified)), ['c', 'b', 'A', 'd']);
      expect(names(sortProjects(entries, ProjectOrder.name)), ['A', 'b', 'c', 'd']);
      expect(names(sortProjects(entries, ProjectOrder.size)), ['A', 'c', 'b', 'd']);
      expect(names(findProjects(entries, ' /Q ')), ['c'], reason: 'by folder, any case');
      expect(names(findProjects(entries, 'a.cts')), ['A']);
    });

    test('a new name: not empty, not taken; a copy gets the next free number', () {
      final folder = p.join(dir.path, 'projects');
      final a = project(folder, 'Witch', 1);
      project(folder, 'Pirates', 1);
      expect(renamedPath(a, '  ').problem, RenameProblem.empty);
      expect(renamedPath(a, 'Pirates').problem, RenameProblem.taken);
      expect(renamedPath(a, 'witch').path, p.join(folder, 'witch.ctsproj'), reason: 'only the case changes');
      expect(renamedPath(a, 'Witch 2').path, p.join(folder, 'Witch 2.ctsproj'));
      expect(copyPathOf(a), p.join(folder, 'Witch (2).ctsproj'));
      File(p.join(folder, 'Witch (2).ctsproj')).writeAsStringSync('');
      expect(copyPathOf(p.join(folder, 'Witch (2).ctsproj')), p.join(folder, 'Witch (3).ctsproj'));
    });
  });

  testWidgets('the whole window: first pages, folder projects, found, ordered, renamed, copied, deleted', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final folder = services.paths.projects.path;
    final names = ['Witch chapter 1', 'Witch chapter 2', 'Pirates', 'Robots', 'Dragons'];
    final paths = (await tester.runAsync(() async => [for (final (i, n) in names.indexed) project(folder, n, i + 1)]))!;
    final missing = p.join(dir.path, 'Gone.ctsproj');
    // Two recent ones; the rest only in the projects folder.
    final settings = fakeSettings()..recentProjects.addAll([paths[1], missing, paths[0]]);
    final deleted = <String>[];
    deleteProject = (path) async {
      deleted.add(path);
      File(path).deleteSync();
      return false;
    };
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
            builder: (context) =>
                TextButton(onPressed: () async => chosen = await showProjectsPage(context), child: const Text('open')),
          ),
        ),
      ),
    );
    // Files, the other isolate: real time.
    Future<void> settle() async {
      // Not to rest: the spinner turns while the list is read; then the
      // cards read their first pages.
      for (var i = 0; i < 2; i++) {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1500)));
      }
      await tester.pumpAndSettle();
    }

    Future<void> menu(String action, String file) async {
      await tester.tap(find.byKey(ValueKey('project-menu-$file')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey('project-$action-$file')));
      await settle();
    }

    List<String> cardOrder() => [
      for (final card in tester.widgetList<Card>(find.byType(Card)))
        (card.key! as ValueKey<String>).value.replaceFirst('project-card-', ''),
    ];

    await tester.tap(find.text('open'));
    await settle();

    expect(find.text('Проекты'), findsOneWidget);
    expect(find.byType(Image), findsNWidgets(5), reason: 'the first page of each project that is there');
    expect(find.text('Файл не найден'), findsOneWidget);
    expect(cardOrder().take(3), [
      'Witch chapter 2.ctsproj',
      'Gone.ctsproj',
      'Witch chapter 1.ctsproj',
    ], reason: 'the recent ones first, as they were opened');
    expect(cardOrder(), hasLength(6), reason: 'the projects of the folder too');

    // Ordered by name.
    await tester.tap(find.byKey(const ValueKey('projects-order')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('По названию').last);
    await tester.pumpAndSettle();
    expect(cardOrder().first, 'Dragons.ctsproj');

    // Found by name; the list view shows the same.
    await tester.enterText(find.byKey(const ValueKey('projects-find')), 'witch');
    await tester.pumpAndSettle();
    expect(find.byType(Card), findsNWidgets(2));
    expect(find.text('2 из 6'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.view_list));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('project-row-Witch chapter 1.ctsproj')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.grid_view).first);
    await tester.pumpAndSettle();

    // Renamed: the file and the recent list.
    await menu('rename', 'Witch chapter 1.ctsproj');
    await tester.enterText(find.byKey(const ValueKey('project-rename-field')), 'Witch chapter 2');
    await tester.pump();
    expect(find.text('Проект с таким именем уже есть'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('project-rename-field')), 'Witch first');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('project-rename-ok')));
    await settle();
    final renamed = p.join(folder, 'Witch first.ctsproj');
    expect(File(renamed).existsSync(), isTrue);
    expect(File(paths[0]).existsSync(), isFalse);
    expect(container.read(settingsProvider).recentProjects, [paths[1], missing, renamed]);

    // Copied next to it.
    await menu('duplicate', 'Witch first.ctsproj');
    expect(File(p.join(folder, 'Witch first (2).ctsproj')).existsSync(), isTrue);
    expect(find.byKey(const ValueKey('project-card-Witch first (2).ctsproj')), findsOneWidget);

    // Deleted after a yes, and off the recent list.
    await menu('delete', 'Witch first.ctsproj');
    await tester.tap(find.byKey(const ValueKey('project-delete-ok')));
    await settle();
    expect(deleted, [renamed]);
    expect(container.read(settingsProvider).recentProjects, [paths[1], missing]);
    expect(find.byKey(const ValueKey('project-card-Witch first.ctsproj')), findsNothing);

    // The ones not found go off the list at once.
    await tester.enterText(find.byKey(const ValueKey('projects-find')), '');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('projects-forget-missing')));
    await settle();
    expect(container.read(settingsProvider).recentProjects, [paths[1]]);

    // Opened by a click.
    await tester.tap(find.byKey(const ValueKey('project-card-Pirates.ctsproj')));
    await tester.pumpAndSettle();
    expect(chosen, (path: paths[2], browse: false));

    await tester.tap(find.text('open'));
    await settle();
    await tester.tap(find.byKey(const ValueKey('projects-open-other')));
    await tester.pumpAndSettle();
    expect(chosen, (path: null, browse: true));
  });
}

// All the projects on a page of the whole window (the owner's wishes of
// 2026-12-09): the first page of each, the recently opened and pinned ones,
// folders, found, ordered, managed.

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
    test('the recent ones in order, the pinned elsewhere, then the projects folder and its subfolders', () {
      final folder = p.join(dir.path, 'projects');
      final a = project(folder, 'A', 1);
      final b = project(folder, 'B', 1);
      final d = project(p.join(folder, 'Manga', 'Witch'), 'D', 1);
      Directory(p.join(folder, 'Empty')).createSync();
      final elsewhere = project(p.join(dir.path, 'elsewhere'), 'C', 1);
      final pinnedOut = project(p.join(dir.path, 'elsewhere'), 'P', 1);
      final gone = p.join(dir.path, 'Gone.ctsproj');
      final library = listProjectsNow(recent: [elsewhere, gone, b], also: [pinnedOut, b], projectsDir: folder);
      final entries = library.projects;
      expect([for (final e in entries) e.name].take(4), ['C', 'Gone', 'B', 'P']);
      expect({for (final e in entries.skip(4)) e.name}, {'A', 'D'});
      expect([for (final e in entries) e.recent].take(4), [0, 1, 2, null]);
      expect(entries[1].exists, isFalse);
      expect(entries.first.bytes, greaterThan(0));
      expect(entries.firstWhere((e) => e.path == a).folder, '');
      expect(entries.firstWhere((e) => e.path == d).folder, 'Manga/Witch');
      expect(entries.first.folder, isNull, reason: 'kept elsewhere');
      expect(library.folders, ['Empty', 'Manga', 'Manga/Witch']);
      expect(library.foldersIn(''), ['Empty', 'Manga']);
      expect(library.foldersIn('Manga'), ['Manga/Witch']);
      expect([for (final e in library.projectsIn('')) e.name], containsAll(['C', 'Gone', 'B', 'P', 'A']));
      expect([for (final e in library.projectsUnder('Manga')) e.name], ['D']);
      expect(library.pathOf('Manga/Witch'), p.join(folder, 'Manga', 'Witch'));
    });

    test('ordered (the pinned first) and found', () {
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
      final pinned = [p.normalize('/q/c.ctsproj'), p.normalize('/p/d.ctsproj')];
      final withPins = [for (final e in entries) ProjectEntry(path: p.normalize(e.path), modified: e.modified)];
      expect(names(sortProjects(withPins, ProjectOrder.name, pinned: pinned)), ['c', 'd', 'A', 'b']);
      expect(names(sortProjects(entries, ProjectOrder.modified, reverse: true)), [
        'd',
        'A',
        'b',
        'c',
      ], reason: 'oldest first');
      expect(names(sortProjects(entries, ProjectOrder.name, reverse: true)), ['d', 'c', 'b', 'A']);
      expect(names(findProjects(entries, ' /Q ')), ['c'], reason: 'by folder, any case');
      expect(names(findProjects(entries, 'a.cts')), ['A']);
    });

    test('a new name: not empty, not taken; a copy gets the next free number; folders too', () async {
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

      Directory(p.join(folder, 'Manga')).createSync();
      expect(folderPath(folder, 'Manga', inside: true).problem, RenameProblem.taken);
      expect(folderPath(folder, 'Comics', inside: true).path, p.join(folder, 'Comics'));
      expect(folderPath(p.join(folder, 'Manga'), 'Manhwa').path, p.join(folder, 'Manhwa'));

      // Moved into a folder that has one of that name: the next free name.
      project(p.join(folder, 'Manga'), 'Witch', 1);
      final moved = await moveProjectFile(a, p.join(folder, 'Manga'));
      expect(moved, p.join(folder, 'Manga', 'Witch (2).ctsproj'));
      expect(File(a).existsSync(), isFalse);
      expect(
        movedWith(moved, p.join(folder, 'Manga'), p.join(folder, 'Manhwa')),
        p.join(folder, 'Manhwa', 'Witch (2).ctsproj'),
      );
    });
  });

  testWidgets('the whole window: tabs, pins, folders, found, ordered, renamed, moved, copied, deleted', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final folder = services.paths.projects.path;
    final names = ['Witch chapter 1', 'Witch chapter 2', 'Pirates', 'Robots', 'Dragons'];
    final paths = (await tester.runAsync(() async => [for (final (i, n) in names.indexed) project(folder, n, i + 1)]))!;
    final inManga = (await tester.runAsync(() async => project(p.join(folder, 'Manga'), 'One Piece', 2)))!;
    final missing = p.join(dir.path, 'Gone.ctsproj');
    // Two recent ones; the rest only in the projects folder.
    final settings = fakeSettings()..recentProjects.addAll([paths[1], missing, paths[0]]);
    final deleted = <String>[];
    deleteProject = (path) async {
      deleted.add(path);
      FileSystemEntity.isDirectorySync(path) ? Directory(path).deleteSync(recursive: true) : File(path).deleteSync();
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

    Future<void> name(String text) async {
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('project-name-field')), text);
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('project-name-ok')));
      await settle();
      await settle();
    }

    List<String> cardOrder() => [
      for (final card in tester.widgetList<Card>(find.byType(Card)))
        (card.key! as ValueKey<String>).value.replaceFirst('project-card-', ''),
    ];

    await tester.tap(find.text('open'));
    await settle();

    // "Recent": the recently opened, as they were opened.
    expect(find.widgetWithText(AppBar, 'Проекты'), findsOneWidget);
    expect(find.text('Недавно открытые'), findsOneWidget);
    expect(find.text('Закреплённые'), findsNothing);
    expect(cardOrder(), ['Witch chapter 2.ctsproj', 'Gone.ctsproj', 'Witch chapter 1.ctsproj']);
    expect(find.text('Файл не найден'), findsOneWidget);

    // The system's Back with a project's menu open closes the menu, not the page.
    await tester.tap(find.byKey(const ValueKey('project-menu-Witch chapter 2.ctsproj')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('project-rename-Witch chapter 2.ctsproj')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('project-rename-Witch chapter 2.ctsproj')), findsNothing);
    expect(find.widgetWithText(AppBar, 'Проекты'), findsOneWidget);

    // "All": every project, the folder's too; one pinned goes first.
    await tester.tap(find.byKey(const ValueKey('projects-tab-all')));
    await settle();
    expect(find.byType(Image), findsNWidgets(6), reason: 'the first page of each project that is there');
    expect(cardOrder(), hasLength(7));
    await menu('pin', 'Robots.ctsproj');
    expect(container.read(settingsProvider).pinnedProjects, [paths[3]]);
    expect(cardOrder().first, 'Robots.ctsproj');

    // Ordered by name: the pinned one stays first.
    await tester.tap(find.byKey(const ValueKey('projects-order')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('projects-sort-name')));
    await tester.pumpAndSettle();
    expect(cardOrder().take(2), ['Robots.ctsproj', 'Dragons.ctsproj']);
    expect(find.text('Сортировка: Имя'), findsOneWidget);

    // Descending, as in Explorer: Z first; the pinned one stays first.
    await tester.tap(find.byKey(const ValueKey('projects-order')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('projects-sort-down')));
    await tester.pumpAndSettle();
    expect(cardOrder().take(2), ['Robots.ctsproj', 'Witch chapter 2.ctsproj']);
    // Back up again.
    await tester.tap(find.byKey(const ValueKey('projects-order')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('projects-sort-up')));
    await tester.pumpAndSettle();
    expect(cardOrder().take(2), ['Robots.ctsproj', 'Dragons.ctsproj']);

    // Pinned on top of "Recent".
    await tester.tap(find.byKey(const ValueKey('projects-tab-recent')));
    await settle();
    expect(find.text('Закреплённые'), findsOneWidget);
    expect(cardOrder().first, 'Robots.ctsproj');

    // Found by name from any tab; the list view shows the same.
    await tester.enterText(find.byKey(const ValueKey('projects-find')), 'witch');
    await tester.pumpAndSettle();
    expect(find.byType(Card), findsNWidgets(2));
    expect(find.text('2 из 7'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.view_list));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('project-row-Witch chapter 1.ctsproj')), findsOneWidget);
    await tester.tap(find.byIcon(Icons.grid_view).first);
    await tester.pumpAndSettle();

    // Renamed: the file and the recent list.
    await tester.tap(find.byKey(const ValueKey('project-menu-Witch chapter 1.ctsproj')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('project-rename-Witch chapter 1.ctsproj')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('project-name-field')), 'Witch chapter 2');
    await tester.pump();
    expect(find.text('Проект с таким именем уже есть'), findsOneWidget);
    await name('Witch first');
    final renamed = p.join(folder, 'Witch first.ctsproj');
    expect(File(renamed).existsSync(), isTrue);
    expect(File(paths[0]).existsSync(), isFalse);
    expect(container.read(settingsProvider).recentProjects, [paths[1], missing, renamed]);

    // "Folders": the projects folder, its folder "Manga".
    await tester.enterText(find.byKey(const ValueKey('projects-find')), '');
    await tester.tap(find.byKey(const ValueKey('projects-tab-folders')));
    await settle();
    expect(find.byKey(const ValueKey('folder-card-Manga')), findsOneWidget);
    expect(find.text('1 проект'), findsOneWidget);
    expect(find.byKey(const ValueKey('project-card-One Piece.ctsproj')), findsNothing, reason: 'inside Manga');

    // A new folder, and a project moved into it: its place in the lists goes along.
    await tester.tap(find.byKey(const ValueKey('projects-new-folder')));
    await name('Witches');
    // The folder is made once the dialog has closed; then the list is read again.
    await settle();
    expect(Directory(p.join(folder, 'Witches')).existsSync(), isTrue);
    expect(find.byKey(const ValueKey('folder-card-Witches')), findsOneWidget);
    await menu('move', 'Witch first.ctsproj');
    await tester.tap(find.byKey(const ValueKey('move-to-Witches')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('move-ok')));
    await settle();
    await settle();
    final moved = p.join(folder, 'Witches', 'Witch first.ctsproj');
    expect(File(moved).existsSync(), isTrue);
    expect(container.read(settingsProvider).recentProjects.last, moved);

    // Into the folder; renamed; back by the path above.
    await tester.tap(find.byKey(const ValueKey('folder-card-Witches')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('project-card-Witch first.ctsproj')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('crumb-/')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('folder-menu-Witches')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('folder-rename-Witches')));
    await name('Witch books');
    final inBooks = p.join(folder, 'Witch books', 'Witch first.ctsproj');
    expect(File(inBooks).existsSync(), isTrue);
    expect(container.read(settingsProvider).recentProjects.last, inBooks);

    // A folder deleted after a yes, with what is in it.
    await tester.tap(find.byKey(const ValueKey('folder-menu-Witch books')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('folder-delete-Witch books')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Проектов в ней, вместе с вложенными папками: 1'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('project-delete-ok')));
    await settle();
    expect(deleted, [p.join(folder, 'Witch books')]);
    expect(container.read(settingsProvider).recentProjects, [paths[1], missing]);

    // Copied next to it.
    await menu('duplicate', 'Pirates.ctsproj');
    expect(File(p.join(folder, 'Pirates (2).ctsproj')).existsSync(), isTrue);
    expect(find.byKey(const ValueKey('project-card-Pirates (2).ctsproj')), findsOneWidget);

    // A project deleted after a yes, and off the lists, its pin too.
    await menu('delete', 'Robots.ctsproj');
    await tester.tap(find.byKey(const ValueKey('project-delete-ok')));
    await settle();
    expect(deleted.last, paths[3]);
    expect(container.read(settingsProvider).pinnedProjects, isEmpty);

    // The ones not found go off the list at once.
    await tester.tap(find.byKey(const ValueKey('projects-forget-missing')));
    await settle();
    expect(container.read(settingsProvider).recentProjects, [paths[1]]);

    // Opened by a click, from inside a folder.
    await tester.tap(find.byKey(const ValueKey('folder-card-Manga')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('project-card-One Piece.ctsproj')));
    await tester.pumpAndSettle();
    expect(chosen, (path: inManga, browse: false));

    await tester.tap(find.text('open'));
    await settle();
    await tester.tap(find.byKey(const ValueKey('projects-open-other')));
    await tester.pumpAndSettle();
    expect(chosen, (path: null, browse: true));
  });
}

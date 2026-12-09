// Projects in the window: recent projects, asking before unsaved work goes.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/state/project.dart';
import 'package:comic_translate/state/workspace.dart';
import 'package:comic_translate/ui/app.dart';
import 'package:comic_translate/ui/shell_full/export_dialog.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/fake_plugins.dart';

void main() {
  late Directory dir;
  late AppServices services;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cts_project_ui_test_');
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

  Future<ProviderContainer> start(WidgetTester tester, AppSettings settings) async {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          servicesProvider.overrideWithValue(services),
          initialSettingsProvider.overrideWithValue(settings),
          workerRegistryProvider.overrideWithValue(fakeRegistry),
        ],
        child: const ComicTranslateApp(),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
  }

  testWidgets('the start screen lists recent projects; missing ones can be removed', (tester) async {
    final saved = p.join(dir.path, 'Глава 1.ctsproj');
    await tester.runAsync(() async {
      final image = p.join(dir.path, 'a.png');
      await ImageCodec.writeFile(image, RgbImage.filled(20, 20, 255, 255, 255));
      ProjectFile.save(
        saved,
        ProjectData(
          pages: [ProjectPage(id: '0', name: 'a.png', image: image)],
        ),
      );
    });
    final container = await start(
      tester,
      fakeSettings()..recentProjects.addAll([saved, p.join(dir.path, 'gone.ctsproj')]),
    );
    expect(find.text('Недавние проекты'), findsOneWidget);
    expect(find.text('Глава 1'), findsOneWidget);
    expect(find.textContaining('Файл не найден'), findsOneWidget);
    expect(find.text('Открыть проект…'), findsOneWidget);

    // The card's menu takes it off.
    await tester.tap(find.byKey(const ValueKey('project-menu-gone.ctsproj')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('project-forget-gone.ctsproj')));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).recentProjects, [saved]);
  });

  testWidgets('closing unsaved pages asks first; "Don\'t save" closes them', (tester) async {
    final container = await start(tester, fakeSettings());
    await tester.runAsync(() async {
      final image = p.join(dir.path, 'a.png');
      await ImageCodec.writeFile(image, RgbImage.filled(20, 20, 255, 255, 255));
      await container.read(workspaceProvider.notifier).addInputs([image]);
    });
    await tester.pumpAndSettle();
    expect(container.read(projectProvider).dirty, isTrue);
    expect(find.textContaining('Ещё не сохранено в проект'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.folder_open));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Закрыть все страницы'));
    await tester.pumpAndSettle();
    expect(find.text('Сохранить изменения?'), findsOneWidget);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(container.read(workspaceProvider).pages, hasLength(1));

    await tester.tap(find.byIcon(Icons.folder_open));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Закрыть все страницы'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Не сохранять'));
    await tester.pumpAndSettle();
    expect(container.read(workspaceProvider).pages, isEmpty);
    expect(container.read(projectProvider).dirty, isFalse);
  });

  testWidgets('the export window: reader formats take pictures only; choices come back', (tester) async {
    await start(tester, fakeSettings());
    final context = tester.element(find.byType(Scaffold).first);
    ExportChoice? choice;
    var closed = false;
    showExportDialog(
      context,
      initial: const ExportSettings(withRawText: true),
      pageCount: 5,
      chapters: 2,
      currentAvailable: true,
      hasSevenZip: false,
    ).then((c) {
      choice = c;
      closed = true;
    });
    await tester.pumpAndSettle();
    expect(find.text('Все готовые (5)'), findsOneWidget);
    expect(find.text('Отдельный файл для каждой главы (2)'), findsOneWidget);

    await tester.tap(find.text('CBZ'));
    await tester.pumpAndSettle();
    expect(find.textContaining('для читалок комиксов'), findsOneWidget);
    final raw = tester.widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, 'Распознанный текст (JSON)'));
    expect(raw.onChanged, isNull, reason: 'no texts in a CBZ');
    final cb7 = tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'CB7'));
    expect(cb7.onSelected, isNull, reason: '7-Zip is not installed');

    // Both off at first; ticked, they come back with the choice.
    for (final label in ['Убрать выгруженные страницы из проекта', 'Запоминать эти настройки']) {
      final box = find.widgetWithText(CheckboxListTile, label);
      expect(tester.widget<CheckboxListTile>(box).value, isFalse);
      await tester.ensureVisible(box);
      await tester.tap(box);
      await tester.pumpAndSettle();
    }

    await tester.tap(find.text('Экспортировать…'));
    await tester.pumpAndSettle();
    expect(closed, isTrue);
    expect(choice!.settings.container, ExportContainer.cbz);
    expect(choice!.currentOnly, isFalse);
    expect(choice!.removeFromProject, isTrue);
    expect(choice!.settings.remember, isTrue);
  });

  testWidgets('the export window of a webtoon: one picture or cut again, with the part height', (tester) async {
    await start(tester, fakeSettings());
    final context = tester.element(find.byType(Scaffold).first);
    ExportChoice? choice;
    showExportDialog(
      context,
      initial: const ExportSettings(),
      pageCount: 3,
      chapters: 1,
      currentAvailable: true,
      hasSevenZip: false,
      webtoon: true,
    ).then((c) => choice = c);
    await tester.pumpAndSettle();
    expect(find.text('Лента вебтуна'), findsOneWidget);
    await tester.tap(find.text('Нарезать заново'));
    await tester.pumpAndSettle();
    final field = find.widgetWithText(TextField, 'Высота части, px');
    expect(field, findsOneWidget);
    await tester.enterText(field, '2000');
    await tester.tap(find.text('Экспортировать…'));
    await tester.pumpAndSettle();
    expect(choice!.settings.strip, StripExport.slices);
    expect(choice!.settings.sliceHeight, 2000);

    // Not a webtoon: no such choice.
    showExportDialog(
      context,
      initial: const ExportSettings(),
      pageCount: 3,
      chapters: 1,
      currentAvailable: true,
      hasSevenZip: false,
    );
    await tester.pumpAndSettle();
    expect(find.text('Лента вебтуна'), findsNothing);
  });

  testWidgets('the export window: PSD files go page by page, not into comic readers', (tester) async {
    await start(tester, fakeSettings());
    final context = tester.element(find.byType(Scaffold).first);
    ExportChoice? choice;
    showExportDialog(
      context,
      // A saved PSD choice with a joined strip: back to page by page.
      initial: const ExportSettings(imageFormat: 'psd', strip: StripExport.single),
      pageCount: 3,
      chapters: 1,
      currentAvailable: true,
      hasSevenZip: false,
      webtoon: true,
    ).then((c) => choice = c);
    await tester.pumpAndSettle();
    expect(find.text('PSD (слои для Photoshop)'), findsOneWidget);
    expect(find.textContaining('редактируемыми текстовыми слоями'), findsOneWidget);
    expect(find.text('PSD сохраняются по страницам.'), findsOneWidget);
    // A comic reader format: the pictures are written as they are again.
    await tester.tap(find.text('CBZ'));
    await tester.pumpAndSettle();
    expect(find.text('PSD (слои для Photoshop)'), findsNothing);
    await tester.tap(find.text('Папка'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Экспортировать…'));
    await tester.pumpAndSettle();
    expect(choice!.settings.imageFormat, 'source');
    expect(choice!.settings.strip, StripExport.pages);
  });

  for (final width in [1024.0, 1280.0]) {
    testWidgets('different page languages: "for all pages" fits the toolbar at $width px', (tester) async {
      final container = await start(tester, fakeSettings());
      tester.view.physicalSize = Size(width, 720);
      await tester.runAsync(() async {
        final images = [
          for (final n in ['a.png', 'b.png']) p.join(dir.path, n),
        ];
        for (final i in images) {
          await ImageCodec.writeFile(i, RgbImage.filled(20, 20, 255, 255, 255));
        }
        await container.read(workspaceProvider.notifier).addInputs(images);
      });
      await tester.pumpAndSettle();
      expect(find.byTooltip('Языки этой страницы — для всех страниц'), findsNothing, reason: 'same languages');
      container.read(workspaceProvider.notifier).setLanguages(target: 'German');
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byTooltip('Языки этой страницы — для всех страниц'));
      await tester.pumpAndSettle();
      expect(container.read(workspaceProvider).pages.map((x) => x.targetLanguage), ['German', 'German']);
      expect(find.byTooltip('Языки этой страницы — для всех страниц'), findsNothing);
    });
  }
}

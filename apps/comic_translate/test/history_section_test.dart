// Settings → History (the owner's idea of 2026-12-09): the requests to
// models in their own section, reached from Translator; the pictures switch
// and the clearing live there.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/ui/app.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_plugins.dart';

void main() {
  late Directory dir;
  late AppServices services;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cts_history_section_test_');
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

  testWidgets('Translator leads to History; it counts, keeps pictures, clears', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      for (var i = 0; i < 2; i++) {
        await services.history.record(
          HistoryEntry(time: DateTime(2026, 12, 9, 12, i), plugin: 'openai_compatible', host: 'example', model: 'm'),
        );
      }
    });
    final container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(fakeSettings()),
        workerRegistryProvider.overrideWithValue(fakeRegistry),
      ],
    );
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const ComicTranslateApp()));
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Переводчик'));
    await tester.pumpAndSettle();

    // Translator keeps only the way there.
    expect(find.text('Сохранять картинки, отправленные моделям'), findsNothing);
    final link = find.byKey(const ValueKey('history-link'));
    await tester.scrollUntilVisible(link, 300, scrollable: find.byType(Scrollable).last);
    await tester.tap(link);
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();

    expect(find.text('Запросы к переводчикам и моделям'), findsOneWidget);
    expect(find.text('Запросов в истории: 2'), findsOneWidget);
    await tester.tap(find.text('Сохранять картинки, отправленные моделям'));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).keepSentPictures, isTrue);

    await tester.tap(find.byKey(const ValueKey('history-clear')));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Очистить историю'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pumpAndSettle();
    expect(find.text('Запросов в истории: 0'), findsOneWidget);
    expect(await tester.runAsync(() => services.history.read()), isEmpty);
    // The container's timers stop with it.
    await tester.pumpWidget(const SizedBox());
    container.dispose();
  });
}

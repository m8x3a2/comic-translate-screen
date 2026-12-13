// The models screen: groups, explanations, several models at once.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/ui/app.dart';
import 'package:comic_translate/ui/common/info_hint.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart' show retiredLlmModels;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_plugins.dart';

void main() {
  late Directory dir;
  late AppServices services;
  setUp(() {
    dir = Directory.systemTemp.createTempSync('cts_models_ui_test_');
    services = AppServices.create(
      dataDirOverride: dir.path,
      secretStore: MemorySecretStore(),
      registry: fakeRegistry(),
    );
    // The log file starts writing here, outside the test clock: the models
    // screen logs why models are missing, and a file opened under the test
    // clock would never finish closing.
    services.appLog.info('test_start');
  });
  tearDown(() async {
    await services.dispose();
    dir.deleteSync(recursive: true);
  });

  Future<void> openSettings(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          servicesProvider.overrideWithValue(services),
          initialSettingsProvider.overrideWithValue(fakeSettings()),
          workerRegistryProvider.overrideWithValue(fakeRegistry),
        ],
        child: const ComicTranslateApp(),
      ),
    );
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
  }

  testWidgets('an "i" explains a setting on click, without changing it', (tester) async {
    await openSettings(tester);
    final testMode = find.widgetWithText(SwitchListTile, 'Режим тестирования');
    final hint = find.descendant(of: testMode, matching: find.byType(InfoHint));
    // With the mouse, as on a computer (a touch tap also works).
    await tester.tap(hint, kind: PointerDeviceKind.mouse);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Повторите то же действие'), findsOneWidget);
    expect(tester.widget<SwitchListTile>(testMode).value, isFalse, reason: 'the switch stays as it was');
    await tester.pump(const Duration(seconds: 20));

    await tester.tap(find.widgetWithText(ListTile, 'Распознавание'));
    await tester.pumpAndSettle();
    expect(find.text('Как очищать большие страницы'), findsNothing);
    expect(find.byType(InfoHint), findsAtLeastNWidgets(2), reason: 'confidence and small text');
    await tester.tap(find.widgetWithText(ListTile, 'Очистка'));
    await tester.pumpAndSettle();
    expect(find.text('Как очищать большие страницы'), findsOneWidget);
    expect(find.byType(InfoHint), findsAtLeastNWidgets(2), reason: 'large pages and size');
  });

  testWidgets('models are grouped, explained, and can be downloaded together', (tester) async {
    tester.view.physicalSize = const Size(1280, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          servicesProvider.overrideWithValue(services),
          initialSettingsProvider.overrideWithValue(fakeSettings()),
          workerRegistryProvider.overrideWithValue(fakeRegistry),
        ],
        child: const ComicTranslateApp(),
      ),
    );
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Модели'));
    await tester.pumpAndSettle();
    // The status of each model is read from the disk.
    final visibleModels = ModelCatalog.all.length - retiredLlmModels.length - 1; // Also hides PaddleOCR-VL 1.6.
    final summary = find.text('Скачано 0 из $visibleModels · 0 B на диске');
    for (var i = 0; i < 50 && summary.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.pumpAndSettle();

    for (final group in [
      'Основные (нужны всегда)',
      'Распознавание текста по языкам',
      'Подготовка текста',
      'Дополнительно',
    ]) {
      expect(find.text(group), findsOneWidget);
    }
    expect(find.text('Японский (manga-ocr)'), findsOneWidget);
    expect(find.text('Определение языка'), findsOneWidget, reason: 'for the source language "Auto"');
    expect(find.text('Медленное распознавание (PaddleOCR-VL 1.8)'), findsOneWidget);
    expect(find.text('PaddleOCR-VL 1.6'), findsNothing);
    // One per model, one for "Download for a level", one for the memory line, one for "Unload models",
    // one for "Unload models before the next step", one for the idle time and one for the graphics card
    // (here since 2026-12-09). The models no longer offered are not listed while they are not on the device.
    expect(find.byType(InfoHint), findsNWidgets(visibleModels + 6));
    expect(find.text('Скачать для уровня'), findsOneWidget);
    expect(summary, findsOneWidget);

    // "Download all" shows what comes from where first; nothing starts on Cancel.
    await tester.tap(find.text('Скачать все'));
    await tester.pumpAndSettle();
    expect(find.text('Скачать модели?'), findsOneWidget);
    expect(find.text('Очистка текста, качественнее (LaMa)'), findsNWidgets(2));
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('"Links": every address of each file, mirrors marked, import from the same window', (tester) async {
    tester.view.physicalSize = const Size(1280, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          servicesProvider.overrideWithValue(services),
          initialSettingsProvider.overrideWithValue(fakeSettings()),
          workerRegistryProvider.overrideWithValue(fakeRegistry),
        ],
        child: const ComicTranslateApp(),
      ),
    );
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Модели'));
    await tester.pumpAndSettle();
    const spec = ModelCatalog.indexTranslate2b;
    final links = find.byKey(ValueKey('model-links-${spec.id}'));
    for (var i = 0; i < 50 && links.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump();
    }
    await tester.ensureVisible(links);
    await tester.pumpAndSettle();
    await tester.tap(links);
    await tester.pumpAndSettle();
    final file = spec.files.single;
    expect(find.text(file.url), findsOneWidget);
    expect(find.textContaining('hf-mirror.com'), findsOneWidget);
    expect(find.textContaining('(зеркало)'), findsOneWidget);
    expect(find.text('Импорт с диска…'), findsWidgets);
    await tester.tap(find.text('Закрыть'));
    await tester.pumpAndSettle();
  });
}

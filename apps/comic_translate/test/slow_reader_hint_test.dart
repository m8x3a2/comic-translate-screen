// "High" without PaddleOCR-VL reads as "Medium" (Pepper&Carrot E06P05 on the
// owner's phone, 2026-12-09: a heap of "Clap" read as "ClaP clar Casa"):
// Recognition says so, and says nothing at "Medium".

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
    dir = Directory.systemTemp.createTempSync('cts_slow_reader_hint_test_');
    // The default OCR, whose levels add readers (never started here).
    final registry = fakeRegistry()
      ..register(
        PluginFactory<OcrEngine>(
          fakeInfo('default', PluginKind.ocr),
          (c, e) async => throw UnimplementedError('not read in this test'),
        ),
      );
    services = AppServices.create(dataDirOverride: dir.path, secretStore: MemorySecretStore(), registry: registry);
  });

  tearDown(() async {
    await services.dispose();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // still open; the folder is in temp
    }
  });

  for (final (level, shown) in [(ReadLevel.high, true), (ReadLevel.medium, false)]) {
    testWidgets('${level.name}: the missing slow reader is ${shown ? '' : 'not '}told', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            servicesProvider.overrideWithValue(services),
            initialSettingsProvider.overrideWithValue(
              fakeSettings()
                ..ocr = 'default'
                ..readLevel = level
                ..levelAuto = false,
            ),
            workerRegistryProvider.overrideWithValue(fakeRegistry),
          ],
          child: const ComicTranslateApp(),
        ),
      );
      await tester.tap(find.byIcon(Icons.settings_outlined));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Распознавание'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('slow-reader-missing')), shown ? findsOneWidget : findsNothing);
    });
  }
}

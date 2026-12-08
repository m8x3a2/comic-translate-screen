// "Read on the whole screen": the pages turned by the keys, the original or
// the translation, Esc back.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/state/workspace.dart';
import 'package:comic_translate/ui/shell_full/reader_screen.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/fake_plugins.dart';

/// Frames for a while (the reader draws pages in the background: a spinner
/// would never let pumpAndSettle end).
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets('the reader: arrows turn pages, the original on a switch, Esc closes', (tester) async {
    final dir = Directory.systemTemp.createTempSync('cts_reader_');
    final services = AppServices.create(
      dataDirOverride: dir.path,
      secretStore: MemorySecretStore(),
      registry: fakeRegistry(),
    );
    final container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(fakeSettings()),
        workerRegistryProvider.overrideWithValue(fakeRegistry),
      ],
    );
    // The log file opens outside the test clock (closing it under the test
    // clock would never end).
    services.appLog.info('test_start');
    await tester.runAsync(() async {
      final files = [for (final n in ['a.png', 'b.png', 'c.png']) p.join(dir.path, n)];
      for (final f in files) {
        await ImageCodec.writeFile(f, RgbImage.filled(60, 80, 255, 255, 255));
      }
      await container.read(workspaceProvider.notifier).addInputs(files);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(onPressed: () => openReader(context, 0), child: const Text('open')),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await _settle(tester);
    expect(find.text('Страница 1 из 3'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await _settle(tester);
    expect(find.text('Страница 2 из 3'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await _settle(tester);
    expect(find.text('Страница 1 из 3'), findsOneWidget);
    // A tap hides the bar and shows it again.
    await tester.tapAt(const Offset(400, 400));
    await _settle(tester);
    expect(find.text('Страница 1 из 3'), findsNothing);
    await tester.tapAt(const Offset(400, 400));
    await _settle(tester);
    await tester.tap(find.text('Оригинал'));
    await _settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _settle(tester);
    expect(find.text('open'), findsOneWidget, reason: 'back to editing');
    await tester.runAsync(() async {
      container.dispose();
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // still open; in temp
      }
    });
  });

  // The owner: the reader "flickers, as if loading" on a page turn
  // (2026-12-08). The next page was decoded only once it came into view, so
  // its first frames were black.

  testWidgets('turning a page shows the next page at once, already decoded', (tester) async {
    final dir = Directory.systemTemp.createTempSync('cts_reader_');
    final services = AppServices.create(
      dataDirOverride: dir.path,
      secretStore: MemorySecretStore(),
      registry: fakeRegistry(),
    );
    final container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(fakeSettings()),
        workerRegistryProvider.overrideWithValue(fakeRegistry),
      ],
    );
    services.appLog.info('test_start');
    await tester.runAsync(() async {
      final files = [for (final n in ['a.png', 'b.png', 'c.png']) p.join(dir.path, n)];
      for (final f in files) {
        await ImageCodec.writeFile(f, RgbImage.filled(60, 80, 200, 100, 50));
      }
      await container.read(workspaceProvider.notifier).addInputs(files);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(onPressed: () => openReader(context, 0), child: const Text('open')),
            ),
          ),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await _settle(tester);
    // Widget tests do not decode files, so what is checked is the cause: the
    // page after the open one is built, and so being decoded, before any
    // turn. Before, only the open page was.
    expect(find.byType(RawImage, skipOffstage: false), findsNWidgets(2), reason: 'the next page is built ahead');
    await tester.runAsync(() async {
      container.dispose();
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // still open; in temp
      }
    });
  });
}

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
      final files = [
        for (final n in ['a.png', 'b.png', 'c.png']) p.join(dir.path, n),
      ];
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
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await _settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await _settle(tester);
    expect(find.text('open'), findsOneWidget, reason: 'back to editing');
    expect(container.read(workspaceProvider).current, 1, reason: 'the editor shows where reading stopped');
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
      final files = [
        for (final n in ['a.png', 'b.png', 'c.png']) p.join(dir.path, n),
      ];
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

  // The owner, 2026-12-09: a double tap zooms; a page zoomed in turned by
  // accident when moved; the pages as small pictures and a slider, as Mihon
  // has them; a strip for manhwa.

  Future<ProviderContainer> openReaderOn(WidgetTester tester, Directory dir, {int pages = 3}) async {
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
      final files = [for (var i = 0; i < pages; i++) p.join(dir.path, 'p$i.png')];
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
    return container;
  }

  Future<void> closeReader(WidgetTester tester, ProviderContainer container, Directory dir) async {
    await tester.runAsync(() async {
      container.dispose();
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // still open; in temp
      }
    });
  }

  double zoomShown(WidgetTester tester) {
    final viewers = tester.widgetList<InteractiveViewer>(find.byType(InteractiveViewer));
    return viewers.map((v) => v.transformationController!.value.getMaxScaleOnAxis()).reduce((a, b) => a > b ? a : b);
  }

  Future<void> doubleTap(WidgetTester tester, Offset at) async {
    await tester.tapAt(at);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(at);
    await _settle(tester);
  }

  testWidgets('a double tap zooms in and back; a page zoomed in is moved, not turned', (tester) async {
    final dir = Directory.systemTemp.createTempSync('cts_reader_');
    final container = await openReaderOn(tester, dir);
    await doubleTap(tester, const Offset(400, 300));
    expect(zoomShown(tester), closeTo(2.5, 0.01));
    await tester.dragFrom(const Offset(600, 300), const Offset(-500, 0));
    await _settle(tester);
    expect(find.text('Страница 1 из 3'), findsOneWidget, reason: 'zoomed in: the swipe moved the page');
    await doubleTap(tester, const Offset(400, 300));
    expect(zoomShown(tester), closeTo(1, 0.01));
    await tester.dragFrom(const Offset(600, 300), const Offset(-500, 0));
    await _settle(tester);
    expect(find.text('Страница 2 из 3'), findsOneWidget, reason: 'the whole page: the swipe turns it');
    await closeReader(tester, container, dir);
  });

  testWidgets('a tap at the right edge turns on; the slider and the small pictures go to a page', (tester) async {
    final dir = Directory.systemTemp.createTempSync('cts_reader_');
    final container = await openReaderOn(tester, dir, pages: 5);
    await tester.tapAt(const Offset(780, 300));
    await _settle(tester);
    expect(find.text('Страница 2 из 5'), findsOneWidget);
    final slider = find.byKey(const ValueKey('reader-slider'));
    await tester.tapAt(tester.getCenter(slider));
    await _settle(tester);
    expect(find.text('Страница 3 из 5'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reader-thumbnails')));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('reader-thumb-4')));
    await _settle(tester);
    expect(find.text('Страница 5 из 5'), findsOneWidget);
    await closeReader(tester, container, dir);
  });

  testWidgets('right to left and the strip are picked in the reader and remembered', (tester) async {
    final dir = Directory.systemTemp.createTempSync('cts_reader_');
    final container = await openReaderOn(tester, dir);
    await tester.tap(find.byKey(const ValueKey('reader-mode')));
    await _settle(tester);
    await tester.tap(find.widgetWithText(CheckedPopupMenuItem<ReaderMode>, 'Справа налево (манга)'));
    await _settle(tester);
    expect(container.read(settingsProvider).readerMode, 'rtl');
    // Right to left: the left edge goes on.
    await tester.tapAt(const Offset(20, 300));
    await _settle(tester);
    expect(find.text('Страница 2 из 3'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('reader-mode')));
    await _settle(tester);
    await tester.tap(find.widgetWithText(CheckedPopupMenuItem<ReaderMode>, 'Лентой сверху вниз (манхва)'));
    await _settle(tester);
    expect(find.byKey(const ValueKey('reader-strip')), findsOneWidget);
    expect(container.read(settingsProvider).readerMode, 'strip');
    await closeReader(tester, container, dir);
  });
}

// A phone (the Android port): held upright the window shows one panel at a
// time and the top bar takes two rows; on its side the desktop layout fits.
// Nothing overflows, the settings included.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/state/workspace.dart';
import 'package:comic_translate/ui/app.dart';
import 'package:comic_translate/ui/shell_full/page_list.dart';
import 'package:comic_translate/ui/shell_full/page_viewer.dart';
import 'package:comic_translate/ui/shell_full/text_panel.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/fake_plugins.dart';

final _l = lookupAppLocalizations(const Locale('ru'));

void main() {
  late Directory dir;
  late AppServices services;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cts_phone_');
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
      // A picture shown may still be open; the folder is in temp.
    }
  });

  Widget app({String phoneUi = 'phone'}) => ProviderScope(
    overrides: [
      servicesProvider.overrideWithValue(services),
      initialSettingsProvider.overrideWithValue(fakeSettings()..phoneUi = phoneUi),
      workerRegistryProvider.overrideWithValue(fakeRegistry),
    ],
    child: const ComicTranslateApp(),
  );

  for (final (name, size) in [('upright', const Size(412, 915)), ('on its side', const Size(915, 412))]) {
    testWidgets('a phone $name: the start, a page and the settings fit', (tester) async {
      tester.view.physicalSize = size * 2.625;
      tester.view.devicePixelRatio = 2.625;
      addTearDown(tester.view.reset);
      final overflows = <String>[];
      final old = FlutterError.onError;
      FlutterError.onError = (d) => overflows.add(d.exceptionAsString().split('\n').first);
      addTearDown(() => FlutterError.onError = old);

      await tester.pumpWidget(app());
      await tester.pump();
      final page = File(p.join(dir.path, 'page.png'));
      await tester.runAsync(() => ImageCodec.writeFile(page.path, RgbImage.filled(60, 90, 255, 255, 255)));
      final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
      await tester.runAsync(() => container.read(workspaceProvider.notifier).addInputs([page.path]));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      final upright = size.width < size.height;
      expect(find.byType(NavigationBar), upright ? findsOneWidget : findsNothing);
      if (upright) {
        // One panel at a time: the page first, then the list and the text.
        expect(find.byType(PageViewer), findsOneWidget);
        expect(find.byType(PageList), findsNothing);
        await tester.tap(find.text(_l.panelPages).last);
        await tester.pump();
        expect(find.byType(PageList), findsOneWidget);
        await tester.tap(find.text(_l.textPanel).last);
        await tester.pump();
        expect(find.byType(TextPanel), findsOneWidget);
        await tester.tap(find.text(_l.phonePage).last);
        await tester.pump();
      }
      await tester.tap(find.byTooltip(_l.settings).first);
      await tester.pumpAndSettle();
      expect(find.text(_l.settings), findsWidgets);
      expect(overflows, isEmpty);
    });
  }

  testWidgets('"as on the computer": a phone held upright shows the computer’s window, smaller', (tester) async {
    tester.view.physicalSize = const Size(412, 915) * 2.625;
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final overflows = <String>[];
    final old = FlutterError.onError;
    FlutterError.onError = (d) => overflows.add(d.exceptionAsString().split('\n').first);
    addTearDown(() => FlutterError.onError = old);
    await tester.pumpWidget(app(phoneUi: 'desktop'));
    await tester.pump();
    final page = File(p.join(dir.path, 'page.png'));
    await tester.runAsync(() => ImageCodec.writeFile(page.path, RgbImage.filled(60, 90, 255, 255, 255)));
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    await tester.runAsync(() => container.read(workspaceProvider.notifier).addInputs([page.path]));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(NavigationBar), findsNothing);
    // The three panels side by side, as on a computer 1024 wide.
    expect(find.byType(PageList), findsOneWidget);
    expect(find.byType(PageViewer), findsOneWidget);
    expect(find.byType(TextPanel), findsOneWidget);
    expect(MediaQuery.sizeOf(tester.element(find.byType(PageViewer))).width, closeTo(1024, 0.5));
    // Taps land where the smaller buttons are drawn.
    await tester.tap(find.byTooltip(_l.settings).first);
    await tester.pumpAndSettle();
    expect(find.text(_l.settings), findsWidgets);
    expect(overflows, isEmpty);
  });
}

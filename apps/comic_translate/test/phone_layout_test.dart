// A phone (the Android port): held upright the window shows one panel at a
// time and the top bar takes two rows; on its side the desktop layout fits.
// Nothing overflows, the settings included.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/state/workspace.dart';
import 'package:comic_translate/ui/app.dart';
import 'package:comic_translate/ui/common/phone_layout.dart';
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

  Widget app({String phoneUi = 'phone', double scale = 1.0}) => ProviderScope(
    overrides: [
      servicesProvider.overrideWithValue(services),
      initialSettingsProvider.overrideWithValue(
        fakeSettings()
          ..phoneUi = phoneUi
          ..uiScale = scale,
      ),
      workerRegistryProvider.overrideWithValue(fakeRegistry),
    ],
    child: const ComicTranslateApp(),
  );

  for (final (name, size) in [
    ('upright', const Size(412, 915)),
    ('upright and narrow', const Size(360, 780)),
    ('on its side', const Size(915, 412)),
  ]) {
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
      // The Screen Translator at hand in the bar, upright too (the owner's wish).
      expect(find.byTooltip('${_l.screenTool}\n${_l.screenToolHelp}'), findsOneWidget);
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

  // An overflow or another error drawn fails the test by itself (flutter_test).
  Future<ProviderContainer> withPage(WidgetTester tester) async {
    await tester.pump();
    final page = File(p.join(dir.path, 'page.png'));
    await tester.runAsync(() => ImageCodec.writeFile(page.path, RgbImage.filled(60, 90, 255, 255, 255)));
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    await tester.runAsync(() => container.read(workspaceProvider.notifier).addInputs([page.path]));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    return container;
  }

  /// A phone of [size] logical pixels, its status bar, navigation and cutout
  /// in [padding] (logical too).
  void phone(WidgetTester tester, Size size, {EdgeInsets padding = EdgeInsets.zero}) {
    const dpr = 2.625;
    tester.view.physicalSize = size * dpr;
    tester.view.devicePixelRatio = dpr;
    tester.view.padding = FakeViewPadding(
      left: padding.left * dpr,
      top: padding.top * dpr,
      right: padding.right * dpr,
      bottom: padding.bottom * dpr,
    );
    tester.view.viewPadding = tester.view.padding;
    addTearDown(tester.view.reset);
  }

  for (final (name, size, padding) in [
    ('upright', const Size(412, 915), const EdgeInsets.only(top: 32, bottom: 24)),
    // On its side the navigation is at a side, the cutout at the other.
    ('on its side', const Size(915, 412), const EdgeInsets.only(left: 36, top: 24, right: 48)),
  ]) {
    for (final phoneUi in ['phone', 'desktop']) {
      testWidgets('$name, "$phoneUi", interface at 80 %: nothing under the system bars or the cutout', (tester) async {
        phone(tester, size, padding: padding);
        await tester.pumpWidget(app(phoneUi: phoneUi, scale: 0.8));
        await withPage(tester);
        final settings = tester.getRect(find.byTooltip(_l.settings).first);
        expect(settings.top, greaterThanOrEqualTo(padding.top), reason: 'below the status bar');
        expect(settings.right, lessThanOrEqualTo(size.width - padding.right));
        for (final e in find.byType(IconButton).evaluate()) {
          final r = tester.getRect(find.byWidget(e.widget).first);
          if (r.isEmpty) continue;
          expect(r.left, greaterThanOrEqualTo(padding.left - 0.5), reason: 'clear of the cutout and the side bar');
          expect(r.bottom, lessThanOrEqualTo(size.height - padding.bottom + 0.5));
        }
        await tester.tap(find.byTooltip(_l.settings).first);
        await tester.pumpAndSettle();
        expect(find.text(_l.settings), findsWidgets);
      });
    }
  }

  testWidgets('interface at 70 % on its side: more room; turned upright, taps on buttons, a menu and its item land', (
    tester,
  ) async {
    phone(tester, const Size(915, 412), padding: const EdgeInsets.only(left: 36, top: 24));
    await tester.pumpWidget(app(scale: 0.7));
    final container = await withPage(tester);
    // Laid out larger, drawn smaller: the window is wider than the screen.
    expect(MediaQuery.sizeOf(tester.element(find.byType(PageViewer))).width, closeTo((915 - 36) / 0.7, 1));
    expect(find.byType(TextPanel), findsOneWidget);
    // The panel title stays on one line.
    final title = tester.getSize(find.descendant(of: find.byType(TextPanel), matching: find.text(_l.textPanel)).first);
    expect(title.height, lessThan(30));
    // Turned upright.
    phone(tester, const Size(412, 915), padding: const EdgeInsets.only(top: 32, bottom: 24));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(_l.settings).first);
    await tester.pumpAndSettle();
    // A menu of the settings: it opens where it is drawn, its item is taken.
    final theme = find.widgetWithText(DropdownButtonFormField<String>, _l.theme);
    await tester.ensureVisible(theme);
    await tester.pumpAndSettle();
    await tester.tap(theme);
    await tester.pumpAndSettle();
    await tester.tap(find.text(_l.themeDark).last);
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).theme, 'dark');
  });

  testWidgets('the size is kept in the settings and goes back to 100 %; the keyboard breaks nothing', (tester) async {
    phone(tester, const Size(412, 915), padding: const EdgeInsets.only(top: 32, bottom: 24));
    await tester.pumpWidget(app());
    final container = await withPage(tester);
    final width = MediaQuery.sizeOf(tester.element(find.byType(PageViewer))).width;
    await tester.runAsync(() => container.read(settingsProvider.notifier).change((s) => s.uiScale = 0.6));
    await tester.pumpAndSettle();
    // 412 / 0.6 would be 686, too narrow for the computer's toolbars: laid
    // out as wide as the phone's layout goes instead.
    expect(MediaQuery.sizeOf(tester.element(find.byType(Scaffold).first)).width, closeTo(phoneLayoutWidth - 1, 1));
    expect(find.byType(NavigationBar), findsOneWidget);
    final saved = AppSettings.fromJson(container.read(settingsProvider).toJson());
    expect(saved.uiScale, 0.6);
    await tester.runAsync(() => container.read(settingsProvider.notifier).change((s) => s.uiScale = 1.0));
    await tester.pumpAndSettle();
    expect(MediaQuery.sizeOf(tester.element(find.byType(Scaffold).first)).width, closeTo(width, 0.5));
    expect(container.read(settingsProvider).toJson().toString(), isNot(contains('ui_scale')));
    // The keyboard comes up (over the bottom of the screen).
    tester.view.viewInsets = const FakeViewPadding(bottom: 300 * 2.625);
    await tester.pumpAndSettle();
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
  });

  test('the window is never laid out too narrow for the computer’s toolbars', () {
    for (final width in [300.0, 412.0, 599.0, 640.0, 831.0, 915.0, 1280.0]) {
      for (final scale in AppSettings.uiScales) {
        for (final desktop in [false, true]) {
          final laid = width / AppScale.factorFor(width, scale: scale, desktopOnPhone: desktop);
          expect(laid < phoneLayoutWidth || laid >= desktopMinWidth - 0.01, isTrue, reason: '$width × $scale');
        }
      }
    }
    // A phone on its side, the cutout and the side bar taken: drawn a little smaller.
    expect(AppScale.factorFor(831, scale: 1, desktopOnPhone: false), closeTo(831 / desktopMinWidth, 1e-9));
    expect(AppScale.factorFor(1280, scale: 1, desktopOnPhone: false), 1.0);
  });
}

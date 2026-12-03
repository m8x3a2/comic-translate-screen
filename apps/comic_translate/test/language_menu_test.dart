// Language menus (Settings → Screen, "Language of the text on the screen";
// the editor's source and target pickers): each language by its own name
// and, in a calmer colour, by its English name — beside it in a wide menu,
// under it in a narrow one or with large text; English named once; the
// closed field keeps its short label and height; a choice saves the same
// value as before (the English name).

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/state/workspace.dart';
import 'package:comic_translate/ui/app.dart';
import 'package:comic_translate/ui/settings/settings_screen.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/fake_plugins.dart';

/// The open menu's list, found by a row it shows now ([shown]: the menu's
/// copy of that text comes after the closed field's); it stays the same list
/// while rows scroll out.
Finder _menuOf(String shown) {
  final list = find.ancestor(of: find.text(shown).last, matching: find.byType(Scrollable)).evaluate().first;
  return find.byElementPredicate((e) => identical(e, list), description: 'the open menu');
}

/// The open [menu]'s rows for [labels] (a [Language.name], or the "Auto"
/// entry's own label), scrolled to one by one: in order, each below the one
/// before, every word of a row inside it, English named once, the English
/// name in the theme's calmer colour and readable on the menu.
Future<void> _expectRows(WidgetTester tester, Finder menu, List<String> labels) async {
  // From the top of the list (it opens at the chosen language).
  await tester.drag(menu, const Offset(0, 3000));
  await tester.pumpAndSettle();
  Finder? previous; // the row above, while it is still built
  for (final label in labels) {
    final language = Languages.byName(label);
    final shown = find.descendant(of: menu, matching: find.text(language?.nativeLabel ?? label));
    await tester.scrollUntilVisible(shown, 40, scrollable: menu);
    await tester.pumpAndSettle();
    final row = find.ancestor(of: shown, matching: find.byType(InkWell)).first;
    final rect = tester.getRect(row);
    if (previous != null && previous.evaluate().isNotEmpty) {
      expect(rect.top, greaterThanOrEqualTo(tester.getRect(previous.first).bottom - 0.01), reason: '$label overlaps');
    }
    previous = find.ancestor(of: shown, matching: find.byType(InkWell));
    final words = find.descendant(of: row, matching: find.byType(Text));
    if (language == null || label == 'English') {
      expect(words, findsOneWidget, reason: '$label is named once');
      continue;
    }
    expect(words, findsNWidgets(2), reason: label);
    final english = find.descendant(of: row, matching: find.text(label));
    final box = tester.getRect(english);
    expect(
      rect.contains(box.topLeft) && rect.contains(box.bottomRight - const Offset(0.01, 0.01)),
      isTrue,
      reason: '$label inside its row',
    );
    final theme = Theme.of(tester.element(row));
    expect(tester.widget<Text>(english).style?.color, theme.colorScheme.onSurfaceVariant, reason: '$label calmer');
    expect(
      _contrast(theme.colorScheme.onSurfaceVariant, theme.canvasColor),
      greaterThanOrEqualTo(4.5),
      reason: '$label readable (${theme.brightness.name})',
    );
  }
}

double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

bool _beside(WidgetTester tester, String native, String english) {
  final n = tester.getRect(find.text(native).last), e = tester.getRect(find.text(english).last);
  return e.left >= n.right && e.top < n.bottom;
}

bool _under(WidgetTester tester, String native, String english) =>
    tester.getRect(find.text(english).last).top >= tester.getRect(find.text(native).last).bottom - 0.5;

void main() {
  late Directory dir;
  late AppServices services;
  final l = lookupAppLocalizations(const Locale('ru'));

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cts_language_menu_test_');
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

  void window(WidgetTester tester, Size size, {double textScale = 1}) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

  Future<ProviderContainer> openScreenSettings(
    WidgetTester tester,
    AppSettings settings, {
    Brightness brightness = Brightness.light,
  }) async {
    final container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(settings),
        workerRegistryProvider.overrideWithValue(fakeRegistry),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('ru'),
          theme: ThemeData(colorSchemeSeed: Colors.indigo, brightness: brightness),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const SettingsScreen(initial: SettingsSection.screen),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return container;
  }

  // Japanese chosen: "Auto", the recent (Japanese), then the popular ones.
  const sources = ['Japanese', 'English', 'Korean', 'Chinese', 'Spanish', 'French', 'German'];

  for (final (textScale, brightness) in [(1.0, Brightness.light), (1.5, Brightness.dark)]) {
    testWidgets('screen settings at ${textScale}x, ${brightness.name}: Japanese stays chosen; the menu names each '
        'language twice, English once; a choice saves the same value', (tester) async {
      window(tester, const Size(1280, 900), textScale: textScale);
      final container = await openScreenSettings(
        tester,
        fakeSettings()..screenTool = const ScreenToolSettings(profile: ScreenProfile.own, sourceLanguage: 'Japanese'),
        brightness: brightness,
      );
      final field = find.ancestor(of: find.text('日本語'), matching: find.byType(DropdownButton<String>));
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      // Closed: the short label alone, as tall as the other menus of the page.
      expect(find.text('日本語'), findsOneWidget);
      expect(find.text('Japanese'), findsNothing);
      expect(
        tester.getSize(field).height,
        tester.getSize(find.byType(DropdownButton<ScreenContent>)).height,
        reason: 'the closed field does not grow',
      );

      await tester.tap(field);
      await tester.pumpAndSettle();
      final menu = _menuOf('日本語');
      await _expectRows(tester, menu, [l.screenSourceAuto, ...sources]);
      // Back up the list (the rows were checked down to its end).
      await tester.scrollUntilVisible(
        find.descendant(of: menu, matching: find.text('Japanese')),
        -40,
        scrollable: menu,
      );
      await tester.pumpAndSettle();
      // The settings menu is wide: the English name stands beside.
      expect(_beside(tester, '日本語', 'Japanese'), isTrue);
      expect(_beside(tester, '中文', 'Chinese'), isTrue);
      expect(tester.takeException(), isNull);

      await tester.ensureVisible(find.text('Korean'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Korean'));
      await tester.pumpAndSettle();
      final settings = container.read(settingsProvider);
      expect(settings.screenTool.sourceLanguage, 'Korean');
      expect(settings.recentSources, ['Korean'], reason: 'on top of the menu next time');
      expect(AppSettings.fromJson(settings.toJson()).screenTool.sourceLanguage, 'Korean', reason: 'saved as before');
      expect(find.text('한국어'), findsOneWidget);
      expect(find.text('Korean'), findsNothing);
    });
  }

  for (final textScale in [1.0, 1.5]) {
    testWidgets('editor pickers at ${textScale}x: a wider menu than the field, a long English name under; the bar '
        'keeps its height; the saved values are the English names', (tester) async {
      window(tester, const Size(1280, 720));
      final page = File(p.join(dir.path, 'page.png'));
      await tester.runAsync(() => ImageCodec.writeFile(page.path, RgbImage.filled(60, 90, 255, 255, 255)));
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            servicesProvider.overrideWithValue(services),
            initialSettingsProvider.overrideWithValue(
              fakeSettings()
                ..sourceLanguage = 'Japanese'
                // The menu opens scrolled to the chosen language: with the
                // first one chosen, the rows checked below are all built.
                ..targetLanguage = 'English',
            ),
            workerRegistryProvider.overrideWithValue(fakeRegistry),
          ],
          child: const ComicTranslateApp(),
        ),
      );
      final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
      await tester.runAsync(() => container.read(workspaceProvider.notifier).addInputs([page.path]));
      await tester.pump();
      // The larger text only once the page is open: the start screen's
      // cards are another matter.
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      await tester.pumpAndSettle();

      // Both closed fields hold every short label of their list; the
      // tooltips tell them apart.
      final source = find.descendant(
        of: find.byTooltip(l.sourceLanguage),
        matching: find.byType(DropdownButton<String>),
      );
      final target = find.descendant(
        of: find.byTooltip(l.targetLanguage),
        matching: find.byType(DropdownButton<String>),
      );
      expect(find.text('Japanese'), findsNothing);
      expect(tester.getSize(source).height, kMinInteractiveDimension, reason: 'as tall as before');
      expect(tester.getSize(target).height, kMinInteractiveDimension, reason: 'as tall as before');

      await tester.tap(source);
      await tester.pumpAndSettle();
      final sourceMenu = _menuOf('日本語');
      await _expectRows(tester, sourceMenu, [l.languageAuto, ...sources]);
      // Back up the list (the rows were checked down to its end).
      await tester.scrollUntilVisible(
        find.descendant(of: sourceMenu, matching: find.text('Japanese')),
        -40,
        scrollable: sourceMenu,
      );
      await tester.pumpAndSettle();
      // The open menu is wider than the field: a short pair shares a line
      // (with large text it goes under).
      expect(textScale == 1.0 ? _beside(tester, '日本語', 'Japanese') : _under(tester, '日本語', 'Japanese'), isTrue);
      expect(tester.getSize(sourceMenu).width, greaterThan(200), reason: 'wider than the 136 of the field');
      expect(tester.takeException(), isNull);
      final korean = find.descendant(of: sourceMenu, matching: find.text('한국어'));
      await tester.scrollUntilVisible(korean, -40, scrollable: sourceMenu);
      await tester.pumpAndSettle();
      await tester.tap(korean);
      await tester.pumpAndSettle();
      expect(container.read(settingsProvider).sourceLanguage, 'Korean');
      expect(container.read(workspaceProvider).currentPage!.sourceOf(container.read(settingsProvider)), 'Korean');

      await tester.tap(target);
      await tester.pumpAndSettle();
      final targetMenu = _menuOf('English');
      await _expectRows(tester, targetMenu, [
        'English',
        'Russian',
        'Ukrainian',
        'Spanish',
        'Brazilian Portuguese',
        'Simplified Chinese',
        'Traditional Chinese',
      ]);
      expect(
        find.descendant(of: targetMenu, matching: find.text('Chinese')),
        findsNothing,
        reason: 'targets only',
      );
      final simplified = find.descendant(of: targetMenu, matching: find.text('简体中文'));
      await tester.scrollUntilVisible(simplified, -40, scrollable: targetMenu);
      await tester.pumpAndSettle();
      expect(_under(tester, '简体中文', 'Simplified Chinese'), isTrue);
      expect(tester.takeException(), isNull);
      await tester.tap(simplified);
      await tester.pumpAndSettle();
      expect(container.read(settingsProvider).targetLanguage, 'Simplified Chinese');
      expect(find.text('简体中文'), findsOneWidget);
    });
  }
}

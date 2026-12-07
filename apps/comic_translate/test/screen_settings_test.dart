// Settings → Screen: "Simple / Advanced" sets the frame controls and
// highlighting together; "Recognition" has the
// screen's own engine, model and way of translating, a way out of a deleted
// connection, and a link to the language of the text.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/ui/settings/settings_screen.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_plugins.dart';

void main() {
  late Directory dir;
  late AppServices services;
  late ProviderContainer container;
  final l = lookupAppLocalizations(const Locale('ru'));

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cts_screen_settings_test_');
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

  Future<void> open(WidgetTester tester, AppSettings settings, SettingsSection section) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    container = ProviderContainer(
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
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: SettingsScreen(initial: section),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  ScreenToolSettings tool() => container.read(settingsProvider).screenTool;

  testWidgets('simple and advanced change the two frame options; the settings sit in their own tabs', (tester) async {
    final s = fakeSettings()..screenTool = const ScreenToolSettings(plateOpacity: 0.6, alignLeft: true);
    await open(tester, s, SettingsSection.screen);
    // The main tab: the way to see it and the translation, not the plate.
    expect(find.text(l.screenViewHelp), findsOneWidget);
    expect(find.text(l.screenOpacity('60')), findsNothing);
    expect(find.text(l.screenFrameButtons), findsNothing);
    final simple = find.text(l.screenViewSimple);
    await tester.ensureVisible(simple);
    await tester.tap(simple);
    await tester.pumpAndSettle();
    expect(tool().frameButtons, isFalse);
    expect(tool().highlight, isFalse);
    await tester.tap(find.text(l.screenViewFull));
    await tester.pumpAndSettle();
    expect(tool().frameButtons && tool().highlight, isTrue);
    // The plate: how it looks.
    await tester.tap(find.text(l.screenPartPlate).first);
    await tester.pumpAndSettle();
    expect(find.text(l.screenOpacity('60')), findsOneWidget);
    expect(find.text(l.screenMinFont(tool().minFont)), findsOneWidget);
    expect(find.text(l.screenFrameButtons), findsNothing);
    // The display and touches: where the translation is and what a press does.
    await tester.tap(find.text(l.screenPartDisplay).first);
    await tester.pumpAndSettle();
    expect(find.text(l.screenDisplayOverSteps), findsOneWidget);
    expect(find.text(l.screenWindowOriginal), findsOneWidget);
    await tester.ensureVisible(find.text(l.screenFrameButtons));
    await tester.tap(find.text(l.screenFrameButtons));
    await tester.pumpAndSettle();
    expect(tool().frameButtons, isFalse);
    expect(tool().highlight, isTrue);
    // The frames: whole or by lines, watching.
    await tester.tap(find.text(l.screenPartFrames).first);
    await tester.pumpAndSettle();
    expect(find.text(l.screenWholeFrame), findsOneWidget);
    expect(find.text(l.screenWatchMode), findsOneWidget);
    // Back on the main tab: "own choice" told; the rest kept.
    await tester.tap(find.text(l.screenPartMain).first);
    await tester.pumpAndSettle();
    expect(find.text(l.screenViewCustom), findsOneWidget);
    expect(tool().plateOpacity, 0.6);
    expect(tool().alignLeft, isTrue);
  });

  testWidgets('the square palette saves a plate colour, and HEX validates and saves a text colour', (tester) async {
    await open(tester, fakeSettings(), SettingsSection.screenPlate);
    final buttons = find.text(l.screenChooseColour);
    expect(buttons, findsNWidgets(2));

    await tester.ensureVisible(buttons.first);
    await tester.tap(buttons.first);
    await tester.pumpAndSettle();
    final palette = tester.getRect(find.byKey(const ValueKey('screen-colour-palette')));
    expect(palette.width, palette.height);
    await tester.tapAt(palette.topLeft + Offset(palette.width * .75, palette.height * .25));
    await tester.pump();
    final expected = const HSVColor.fromAHSV(1, 0, .75, .75).toColor().toARGB32();
    expect(tool().plateColour, isNot(expected));
    await tester.tap(find.text(l.save));
    await tester.pumpAndSettle();
    expect(tool().plateColour, expected);
    final originalText = tool().textColour;

    await tester.ensureVisible(buttons.last);
    await tester.tap(buttons.last);
    await tester.pumpAndSettle();
    final hex = find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextFormField));
    await tester.enterText(hex, '#123');
    await tester.tap(find.text(l.save));
    await tester.pumpAndSettle();
    expect(find.text(l.screenColourInvalid), findsOneWidget);
    await tester.enterText(hex, '#336699');
    await tester.tap(find.text(l.cancel));
    await tester.pumpAndSettle();
    expect(tool().textColour, originalText);

    await tester.tap(buttons.last);
    await tester.pumpAndSettle();
    await tester.enterText(hex, '#336699');
    await tester.tap(find.text(l.save));
    await tester.pumpAndSettle();
    expect(tool().textColour, 0xFF336699);
    expect(tool().plateColour, expected);
  });

  testWidgets('the window display tells the steps; the language has one value, not "as in the program"', (
    tester,
  ) async {
    final s = fakeSettings()..screenTool = const ScreenToolSettings(sourceLanguage: 'Japanese');
    await open(tester, s, SettingsSection.screenDisplay);
    await tester.ensureVisible(find.text(l.screenDisplayWindow));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.screenDisplayWindow));
    await tester.pumpAndSettle();
    expect(tool().display, ScreenDisplay.window);
    expect(find.text(l.screenDisplayWindowSteps), findsOneWidget);
    await tester.tap(find.text(l.screenPartMain).first);
    await tester.pumpAndSettle();
    expect(find.text(l.screenSourceSame('English')), findsNothing);
    expect(tool().sourceLanguage, 'Japanese');
  });

  testWidgets('recognition: a reader on this computer tells what to open for "From picture"', (tester) async {
    final s = fakeSettings()
      ..screenTool = const ScreenToolSettings(
        profile: ScreenProfile.own,
        ocr: ScreenOcrSettings(engine: 'fake_ocr'),
      );
    await open(tester, s, SettingsSection.screenRead);
    // The comics' own recognition tab, for the screen (a wish of 2026-12-05).
    expect(find.text(l.screenOwnTabsHelp), findsOneWidget);
    expect(find.text(l.screenModeLocalHint('fake_ocr')), findsOneWidget);
    expect(find.text(l.screenOnlyTranslation), findsNothing);
  });

  testWidgets('recognition: a model by key — its way and "translation only", apart from the comics', (tester) async {
    final s = fakeSettings()
      ..ocr = 'openrouter_ocr'
      ..plugins['openrouter_ocr'] = {'model': 'comics/model', 'together': false}
      ..screenTool = const ScreenToolSettings(
        profile: ScreenProfile.own,
        sourceLanguage: 'Japanese',
        ocr: ScreenOcrSettings(
          engine: 'openrouter_ocr',
          values: {
            'openrouter_ocr': {'model': 'google/gemini-2.5-flash'},
          },
          fromImage: true,
        ),
      );
    await open(tester, s, SettingsSection.screenRead);
    expect(find.text('google/gemini-2.5-flash'), findsWidgets, reason: "the screen's model");
    expect(find.text('comics/model'), findsNothing);
    expect(find.text(l.screenModeImageHelp), findsOneWidget);
    expect(find.text(l.screenOnlyTranslation), findsOneWidget);
    await tester.ensureVisible(find.text(l.screenModeOcr));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l.screenModeOcr));
    await tester.pumpAndSettle();
    final now = container.read(settingsProvider);
    expect(now.screenOcr.fromImage, isFalse);
    expect(now.plugins['openrouter_ocr'], {'model': 'comics/model', 'together': false}, reason: 'the comics untouched');
    expect(find.text(l.screenModeOcrHelp), findsOneWidget);
    // The language: shown here, changed in "Main".
    final link = find.text(l.screenSourceLink('日本語'));
    expect(link, findsOneWidget);
    await tester.ensureVisible(find.text(l.screenSourceChange));
    await tester.tap(find.text(l.screenSourceChange));
    await tester.pumpAndSettle();
    expect(find.text(l.screenSourceLabel), findsOneWidget, reason: 'Screen → Main, at the language');
  });

  testWidgets('the profile: as in the editor shows what the screen uses; own settings change the screen alone', (
    tester,
  ) async {
    final s = fakeSettings()
      ..translator = 'mock'
      ..sourceLanguage = 'Japanese'
      ..screenTool = const ScreenToolSettings();
    await open(tester, s, SettingsSection.screenRead);
    // As in the editor: what it works with, no fields of the screen's own.
    expect(find.text(l.screenSummaryTitle), findsOneWidget);
    expect(find.text(l.screenProfileEditorDiffs), findsOneWidget);
    expect(find.text(l.screenOcrEngine), findsNothing);
    expect(find.textContaining('fake_ocr'), findsWidgets);
    // Copied to own settings: the editor's values, now the screen's.
    await tester.tap(find.text(l.screenProfileCopyToOwn));
    await tester.pumpAndSettle();
    expect(tool().profile, ScreenProfile.own);
    expect(tool().ocr!.engine, 'fake_ocr');
    expect(tool().detector, 'fake_det');
    expect(tool().sourceLanguage, 'Japanese');
    expect(tool().translator, 'mock');
    expect(find.text(l.screenOwnTabsHelp), findsOneWidget);
    expect(find.text(l.detector), findsWidgets);
    // Back to following the editor.
    await tester.ensureVisible(find.text(l.screenProfileBack));
    await tester.tap(find.text(l.screenProfileBack));
    await tester.pumpAndSettle();
    expect(tool().profile, ScreenProfile.editor);
    expect(container.read(settingsProvider).detector, 'fake_det', reason: 'the editor untouched');
  });

  testWidgets('recognition: a deleted connection — nothing is sent, and two ways out', (tester) async {
    final s = fakeSettings()
      ..screenTool = const ScreenToolSettings(
        profile: ScreenProfile.own,
        ocr: ScreenOcrSettings(engine: 'openai_compatible_ocr', profile: 'gone', fromImage: true),
      );
    expect(s.screenOcrConnectionMissing, isTrue);
    await open(tester, s, SettingsSection.screenRead);
    expect(find.text(l.screenOcrMissingTitle), findsOneWidget);
    await tester.ensureVisible(find.text(l.screenOcrUseLocal));
    await tester.tap(find.text(l.screenOcrUseLocal));
    await tester.pumpAndSettle();
    final now = container.read(settingsProvider);
    expect(now.screenOcr.engine, 'default');
    expect(now.screenOcrConnectionMissing, isFalse);
    expect(find.text(l.screenOcrMissingTitle), findsNothing);
  });
}

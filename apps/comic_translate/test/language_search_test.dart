// Language menus with many languages: "Auto" first, the recent ones, the
// popular ones and "All languages…" (a list with a search, also by the
// Russian name); a source language the chosen OCR cannot read is marked
// "needs another OCR", with the program's OCRs that read it.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/ui/common/language_menu.dart';
import 'package:comic_translate/ui/settings/settings_screen.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_plugins.dart';

final _l = lookupAppLocalizations(const Locale('ru'));

/// The open menu's list, found by a row it shows now; it stays the same
/// list while rows scroll out.
Finder _menuOf(String shown) {
  final list = find.ancestor(of: find.text(shown).last, matching: find.byType(Scrollable)).evaluate().first;
  return find.byElementPredicate((e) => identical(e, list), description: 'the open menu');
}

Widget _app(Widget home) => MaterialApp(
  locale: const Locale('ru'),
  supportedLocales: AppLocalizations.supportedLocales,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  home: Scaffold(body: home),
);

/// A source picker as in the editor, with PaddleOCR chosen.
class _Picker extends StatefulWidget {
  const _Picker({this.ocr = 'ppocr'});

  /// The OCR chosen.
  final String ocr;

  @override
  State<_Picker> createState() => _PickerState();
}

class _PickerState extends State<_Picker> {
  var value = 'Japanese';
  var recent = <String>['Korean'];

  @override
  Widget build(BuildContext context) {
    final registry = builtInRegistry();
    final menu = LanguageMenu(
      value: value,
      languages: Languages.sources.toList(),
      recent: recent,
      popular: Languages.popularSources,
      autoLabel: _l.languageAuto,
      reads: registry.info(widget.ocr).reads,
      readers: ocrReaders(context, registry, widget.ocr),
    );
    return Align(
      alignment: Alignment.topLeft,
      child: SizedBox(
        width: 136,
        child: DropdownButton<String>(
          key: const ValueKey('picker'),
          value: value,
          isExpanded: true,
          menuWidth: 260,
          itemHeight: null,
          items: menu.items(context),
          selectedItemBuilder: menu.selectedItems,
          onChanged: (v) async {
            final chosen = v == languageMenuAll ? await menu.showAll(context) : v;
            if (chosen != null) setState(() => value = chosen);
          },
        ),
      ),
    );
  }
}

void main() {
  late Directory dir;
  late AppServices services;

  // Real file IO stays out of testWidgets' fake time.
  setUp(() {
    dir = Directory.systemTemp.createTempSync('cts_language_search_');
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

  test('the languages: unique, the popular ones offered where they are listed', () {
    final names = {for (final l in Languages.all) l.name};
    final codes = {for (final l in Languages.all) l.code.toLowerCase()};
    expect(names, hasLength(Languages.all.length));
    expect(codes, hasLength(Languages.all.length));
    expect(Languages.all.length, greaterThanOrEqualTo(40));
    for (final n in Languages.popularSources) {
      expect(Languages.byName(n)?.source, isTrue, reason: n);
    }
    for (final n in Languages.popularTargets) {
      expect(Languages.byName(n)?.target, isTrue, reason: n);
    }
    // The search finds a language by any of its names or its code.
    final uk = Languages.byName('Ukrainian')!;
    for (final q in ['укр', 'УКРАИН', 'Україн', 'ukrain', 'uk']) {
      expect(languageMatches(uk, q), isTrue, reason: q);
    }
    expect(languageMatches(Languages.byName('German')!, 'немец'), isTrue);
    expect(languageMatches(uk, 'немец'), isFalse);
  });

  testWidgets('the menu: Auto, recent, popular, all; what PaddleOCR cannot read is marked', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const _Picker()));
    await tester.tap(find.byKey(const ValueKey('picker')));
    await tester.pumpAndSettle();
    final menu = _menuOf('Japanese');
    Finder inMenu(Finder f) => find.descendant(of: menu, matching: f);
    double top(String text) => tester.getRect(inMenu(find.text(text)).first).top;
    expect(top(_l.languageAuto), lessThan(top(_l.languageRecent)));
    expect(top(_l.languageRecent), lessThan(top('Japanese')), reason: 'the chosen one is recent');
    expect(top('Japanese'), lessThan(top('Korean')), reason: 'then the ones chosen before');
    expect(top('Korean'), lessThan(top(_l.languagePopular)));
    expect(top(_l.languagePopular), lessThan(top('English')));
    expect(inMenu(find.text('Korean')), findsOneWidget, reason: 'a recent one is not repeated among the popular');
    Finder row(String english) => find.ancestor(of: inMenu(find.text(english)), matching: find.byType(Wrap)).first;
    Finder mark(String english) => find.descendant(of: row(english), matching: find.text(_l.languageNeedsOtherOcr));
    await tester.scrollUntilVisible(inMenu(find.text('Arabic')), 60, scrollable: menu);
    expect(mark('Arabic'), findsOneWidget, reason: 'no local model reads Arabic');
    expect(mark('Spanish'), findsNothing);
    expect(mark('Ukrainian'), findsNothing, reason: 'the East Slavic model reads it');
    await tester.scrollUntilVisible(inMenu(find.text(_l.languageAll)), 60, scrollable: menu);
    expect(tester.takeException(), isNull);

    // "All languages…": the list with a search.
    await tester.tap(inMenu(find.text(_l.languageAll)));
    await tester.pumpAndSettle();
    expect(find.text(_l.languageNeedsOtherOcrHelp), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'каз');
    await tester.pumpAndSettle();
    expect(find.text('Қазақ тілі'), findsOneWidget);
    expect(find.text(_l.languageNeedsOtherOcr), findsNothing, reason: 'the Cyrillic model reads Kazakh');
    await tester.enterText(find.byType(TextField), 'рум');
    await tester.pumpAndSettle();
    expect(find.text('Română'), findsOneWidget);
    expect(find.text(_l.languageNeedsOtherOcr), findsOneWidget, reason: 'the Latin model lacks ă, ș, ț');
    expect(find.textContaining('Читает'), findsNothing, reason: 'no other OCR of the program reads it');
    await tester.enterText(find.byType(TextField), 'qqq');
    await tester.pumpAndSettle();
    expect(find.text(_l.languageNoMatch), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'укр');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Українська'));
    await tester.pumpAndSettle();
    expect(find.text('Українська'), findsOneWidget, reason: 'the closed field shows it');
    expect(tester.takeException(), isNull);
  });

  testWidgets('manga-ocr chosen: Korean needs another OCR, and the menu names PaddleOCR', (tester) async {
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_app(const _Picker(ocr: 'manga_ocr')));
    await tester.tap(find.byKey(const ValueKey('picker')));
    await tester.pumpAndSettle();
    final menu = _menuOf('Japanese');
    Finder inMenu(Finder f) => find.descendant(of: menu, matching: f);
    final korean = find.ancestor(of: inMenu(find.text('Korean')), matching: find.byType(Wrap)).first;
    expect(find.descendant(of: korean, matching: find.text(_l.languageNeedsOtherOcr)), findsOneWidget);
    final tip = tester.widget<Tooltip>(find.ancestor(of: korean, matching: find.byType(Tooltip)).first);
    expect(tip.message, allOf(startsWith('Читают: '), contains('PaddleOCR')));
    final japanese = find.ancestor(of: inMenu(find.text('Japanese')), matching: find.byType(Wrap)).first;
    expect(find.descendant(of: japanese, matching: find.text(_l.languageNeedsOtherOcr)), findsNothing);
    // In "All languages…" the OCRs that read it are under the language.
    await tester.scrollUntilVisible(inMenu(find.text(_l.languageAll)), 60, scrollable: menu);
    await tester.tap(inMenu(find.text(_l.languageAll)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'корей');
    await tester.pumpAndSettle();
    expect(find.textContaining(RegExp(r'^Читают: .*PaddleOCR')), findsOneWidget);
    expect(find.text(_l.languageNeedsOtherOcrHelp), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the screen language from "All languages…" is saved as its English name and becomes recent', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(
          fakeSettings()..screenTool = const ScreenToolSettings(profile: ScreenProfile.own, sourceLanguage: 'Japanese'),
        ),
        workerRegistryProvider.overrideWithValue(fakeRegistry),
      ],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: _app(const SettingsScreen(initial: SettingsSection.screen)),
      ),
    );
    await tester.pumpAndSettle();
    final field = find.ancestor(of: find.text('日本語'), matching: find.byType(DropdownButton<String>));
    await tester.ensureVisible(field);
    await tester.pumpAndSettle();
    await tester.tap(field);
    await tester.pumpAndSettle();
    final menu = _menuOf('Japanese');
    final all = find.descendant(of: menu, matching: find.text(_l.languageAll));
    await tester.scrollUntilVisible(all, 60, scrollable: menu);
    await tester.ensureVisible(all);
    await tester.pumpAndSettle();
    await tester.tap(all);
    await tester.pumpAndSettle();
    await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'венг');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Magyar'));
    await tester.pumpAndSettle();
    final settings = container.read(settingsProvider);
    expect(settings.screenTool.sourceLanguage, 'Hungarian');
    expect(settings.recentSources.first, 'Hungarian');
    expect(AppSettings.fromJson(settings.toJson()).recentSources.first, 'Hungarian', reason: 'kept in the file');
    expect(find.text('Magyar'), findsOneWidget, reason: 'the closed field shows it');
    expect(tester.takeException(), isNull);
  });
}

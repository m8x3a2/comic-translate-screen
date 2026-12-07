// "Profiles and templates": the current translator and reader saved as a
// profile, another translator chosen, the profile applied again; the sets
// and templates are here too.

import 'dart:async';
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
  final l = lookupAppLocalizations(const Locale('ru'));

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cts_profiles_');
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

  testWidgets('a narrow phone: long names and the buttons fit', (tester) async {
    tester.view.physicalSize = const Size(360, 780) * 2.625;
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final settings = fakeSettings()
      ..translationProfiles = [
        const TranslationProfile(
          name: 'Мой ключ OpenRouter с очень длинным названием профиля',
          translator: 'mock',
          ocr: 'fake_ocr',
        ),
        const TranslationProfile(name: 'DeepSeek', translator: 'fake_fail', ocr: 'fake_ocr'),
      ];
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
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const SettingsScreen(initial: SettingsSection.profiles, panel: true),
        ),
      ),
    );
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    expect(find.text('DeepSeek'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'nothing overflows');
  });

  testWidgets('saved as a profile, another translator chosen, applied again; the sets are here', (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(fakeSettings()),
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
          home: const SettingsScreen(initial: SettingsSection.profiles),
        ),
      ),
    );
    // The templates are read from their folder (real files) first.
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    final first = container.read(settingsProvider).translator;
    expect(find.text(l.profilesNone), findsOneWidget);
    expect(find.byKey(const ValueKey('preset/weak')), findsOneWidget, reason: 'the sets moved here');

    await tester.tap(find.text(l.profilesSave));
    await tester.pumpAndSettle();
    await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'Мой ключ');
    await tester.pump();
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(FilledButton)));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).translationProfiles.single.name, 'Мой ключ');
    expect(tester.takeException(), isNull);

    // Another translator: the profile is no longer the one in use.
    // (Not awaited: the settings are saved to a real file meanwhile.)
    unawaited(container.read(settingsProvider.notifier).change((s) => s.translator = 'fake_fail'));
    await tester.pumpAndSettle();
    final apply = find.descendant(
      of: find.byKey(const ValueKey('profile/Мой ключ')),
      matching: find.text(l.profilesApply),
    );
    expect(tester.widget<TextButton>(find.ancestor(of: apply, matching: find.byType(TextButton))).onPressed, isNotNull);
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).translator, first);
    expect(
      tester.widget<TextButton>(find.ancestor(of: apply, matching: find.byType(TextButton))).onPressed,
      isNull,
      reason: 'in use now',
    );
    // The same name again is refused.
    await tester.tap(find.text(l.profilesSave));
    await tester.pumpAndSettle();
    await tester.enterText(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextField)), 'Мой ключ');
    await tester.pump();
    expect(find.text(l.profilesNameTaken), findsOneWidget);
    await tester.tap(find.text(l.cancel));
    await tester.pumpAndSettle();
  });
}

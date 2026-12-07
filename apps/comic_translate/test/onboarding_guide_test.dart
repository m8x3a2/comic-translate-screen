// The mini guide at the first start: its steps one after another, "Skip" at
// any time, and "Don't show again" deciding whether it comes back.

import 'dart:async';
import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/ui/common/onboarding_guide.dart';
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
    dir = Directory.systemTemp.createTempSync('cts_guide_');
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

  Future<ProviderContainer> open(WidgetTester tester, {required bool seen, Size size = const Size(800, 700)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(fakeSettings()..guideSeen = seen),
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
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: TextButton(
                onPressed: () => unawaited(maybeShowOnboardingGuide(context, ref)),
                child: const Text('start'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('start'));
    await tester.pumpAndSettle();
    return container;
  }

  testWidgets('a new install: the steps one after another; "Done" without the box shows it next time', (tester) async {
    final container = await open(tester, seen: false);
    final steps = guideSteps(l);
    expect(find.text(steps.first.title), findsOneWidget);
    for (var i = 1; i < steps.length; i++) {
      await tester.tap(find.byKey(const ValueKey('guide/next')));
      await tester.pumpAndSettle();
      expect(find.text(steps[i].title), findsOneWidget);
    }
    expect(find.text(l.guideDone), findsOneWidget, reason: 'the last step');
    await tester.tap(find.text(l.guideBack));
    await tester.pumpAndSettle();
    expect(find.text(steps[steps.length - 2].title), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('guide/next')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('guide/next')));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingGuide), findsNothing);
    expect(container.read(settingsProvider).guideSeen, isFalse, reason: '"Don\'t show again" not ticked');
    expect(tester.takeException(), isNull);
  });

  testWidgets('"Skip" with "Don\'t show again" ticked: never again', (tester) async {
    final container = await open(tester, seen: false);
    await tester.tap(find.byKey(const ValueKey('guide/never')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('guide/skip')));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingGuide), findsNothing);
    expect(container.read(settingsProvider).guideSeen, isTrue);
  });

  testWidgets('"Skip" without the tick: not shown again either (2026-12-06)', (tester) async {
    final container = await open(tester, seen: false);
    await tester.tap(find.byKey(const ValueKey('guide/skip')));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).guideSeen, isTrue);
  });

  testWidgets('seen: not shown', (tester) async {
    await open(tester, seen: true);
    expect(find.byType(OnboardingGuide), findsNothing);
  });

  testWidgets('a narrow phone: the guide fits', (tester) async {
    await open(tester, seen: false, size: const Size(320, 560));
    expect(find.byType(OnboardingGuide), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'nothing overflows');
  });
}

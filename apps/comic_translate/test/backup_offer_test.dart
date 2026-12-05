// Before data is deleted: the warning, and a copy of the settings offered
// (the keys only under a password, never the sign-ins); a save given up
// deletes nothing.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/state/transfer.dart';
import 'package:comic_translate/ui/settings/backup_offer.dart';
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
    dir = Directory.systemTemp.createTempSync('cts_backup_offer_');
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

  /// Opens the offer; what it answers comes into the returned completer.
  Future<Completer<bool>> open(WidgetTester tester, BackupSaver save) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final answer = Completer<bool>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          servicesProvider.overrideWithValue(services),
          initialSettingsProvider.overrideWithValue(fakeSettings()..translator = 'mock'),
          workerRegistryProvider.overrideWithValue(fakeRegistry),
        ],
        child: MaterialApp(
          locale: const Locale('ru'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: Scaffold(
            body: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => offerBackup(context, ref, uninstall: true, save: save).then(answer.complete),
                child: const Text('delete'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('delete'));
    await tester.pumpAndSettle();
    expect(find.text(l.backupOfferTitle), findsOneWidget);
    return answer;
  }

  Future<String?> never(String name, List<int> bytes) async => fail('nothing saved');

  testWidgets('"Without a copy" goes on, "Cancel" does not', (tester) async {
    var answer = await open(tester, never);
    await tester.tap(find.byKey(const ValueKey('backup/without')));
    await tester.pumpAndSettle();
    expect(await answer.future, isTrue);
    answer = await open(tester, never);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(await answer.future, isFalse);
  });

  testWidgets('the copy: the settings parts without the keys; with a password the keys too', (tester) async {
    await services.secrets.write('openrouter.api_key', 'fictional-key');
    final saved = <String>[];
    final answer = await open(tester, (name, bytes) async {
      saved.add(utf8.decode(bytes));
      return '/copies/$name';
    });
    // A short password is told and nothing is saved.
    await tester.enterText(find.byKey(const ValueKey('backup/password')), '12345');
    await tester.tap(find.byKey(const ValueKey('backup/save')));
    await tester.pumpAndSettle();
    expect(find.text(l.backupPasswordShort), findsOneWidget);
    expect(saved, isEmpty);
    // Without a password: no keys.
    await tester.enterText(find.byKey(const ValueKey('backup/password')), '');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('backup/save')));
      for (var i = 0; i < 100 && saved.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(await answer.future, isTrue, reason: 'saved: on to the deleting');
    final package = decodeTransfer(saved.single);
    expect(package.parts, backupParts);
    expect(saved.single, isNot(contains('fictional-key')));
    // With a password: the keys, locked.
    saved.clear();
    final again = await open(tester, (name, bytes) async {
      saved.add(utf8.decode(bytes));
      return '/copies/$name';
    });
    await tester.enterText(find.byKey(const ValueKey('backup/password')), 'secret-6');
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('backup/save')));
      for (var i = 0; i < 200 && saved.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(await again.future, isTrue);
    expect(decodeTransfer(saved.single).parts, {...backupParts, TransferPart.keys});
    expect(saved.single, isNot(contains('fictional-key')), reason: 'locked, not in the clear');
    expect(saved.single, isNot(contains('signIns')), reason: 'never the sign-ins');
  });

  testWidgets('a save given up: the offer stays, nothing goes on', (tester) async {
    var asked = 0;
    final answer = await open(tester, (name, bytes) async {
      asked++;
      return null;
    });
    await tester.runAsync(() async {
      await tester.tap(find.byKey(const ValueKey('backup/save')));
      for (var i = 0; i < 100 && asked == 0; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    await tester.pumpAndSettle();
    expect(asked, 1);
    expect(find.text(l.backupOfferTitle), findsOneWidget, reason: 'still asking');
    expect(answer.isCompleted, isFalse);
    await tester.tap(find.text('Отмена'));
    await tester.pumpAndSettle();
    expect(await answer.future, isFalse);
  });
}

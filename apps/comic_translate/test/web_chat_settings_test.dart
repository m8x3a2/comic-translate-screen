// Settings with "Chat site in a browser" chosen: the explanation and the
// risk, the browser window's buttons (open, wipe the clean profile) and the
// recipes folder; with "My Chrome or Edge" the extension's folder and its
// code instead.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/ui/settings/settings_screen.dart';
import 'package:comic_translate/web_chat/extension_bridge.dart';
import 'package:comic_translate/web_chat/web_chat_host.dart';
import 'package:comic_translate/web_chat/web_chat_provider.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_plugins.dart';

/// The host without listening: the bridge to the extension stays off (it
/// is tested with a real browser in web_chat_runner_test.dart).
class _QuietHost extends WebChatHost {
  _QuietHost(Directory dir)
    : super(
        dataDir: dir,
        loadAsset: (key) async => '',
        words: () => throw UnimplementedError(),
        windowTitle: (p) => '',
        approved: (_) => false,
      );

  @override
  Future<ExtensionBridge> extension() async => ExtensionBridge(codeFile: File('${dataDir.path}/extension.json'));
}

PluginRegistry _registry() => fakeRegistry()
  ..register(webChatTranslatorFactory)
  ..register(webChatOcrFactory);

void main() {
  late Directory dir;
  late AppServices services;
  final l = lookupAppLocalizations(const Locale('ru'));

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cts_web_settings_');
    services = AppServices.create(dataDirOverride: dir.path, secretStore: MemorySecretStore(), registry: _registry());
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
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(settings),
        workerRegistryProvider.overrideWithValue(_registry),
        webChatHostProvider.overrideWithValue(_QuietHost(dir)),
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
    expect(container.read(webChatHostProvider).recipesDir.path, contains('web_chat'));
  }

  testWidgets('the translator through a chat site: what it does, the risk, the window and the recipes', (tester) async {
    await open(tester, fakeSettings()..translator = webChatTranslatorId, SettingsSection.translator);
    expect(find.text(l.webChatHow), findsOneWidget);
    expect(find.text(l.webChatRisk), findsOneWidget);
    expect(find.text(l.webChatOpenWindow), findsOneWidget);
    expect(find.text(l.webChatResetClean), findsOneWidget);
    expect(find.text(l.webChatRecipesFolder), findsOneWidget);
    // The Russian words of the plugin's settings.
    expect(find.text('Браузер'), findsWidgets);
    expect(find.text('Окно браузера программы'), findsOneWidget);
    // Wiping asks first; "Cancel" keeps everything.
    await tester.ensureVisible(find.text(l.webChatResetClean));
    await tester.tap(find.text(l.webChatResetClean));
    await tester.pumpAndSettle();
    expect(find.text(l.webChatResetAsk), findsOneWidget);
    await tester.tap(find.text(l.cancel));
    await tester.pumpAndSettle();
    expect(find.text(l.webChatResetAsk), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reading through a chat site in my own browser: the extension instead of the window', (tester) async {
    final s = fakeSettings()
      ..ocr = webChatOcrId
      ..plugins[webChatOcrId] = {'browser': 'own'};
    await open(tester, s, SettingsSection.ocr);
    expect(find.text(l.webChatExtensionTitle), findsOneWidget);
    expect(find.text(l.webChatExtensionFolder), findsOneWidget);
    expect(find.text(l.webChatOpenWindow), findsNothing);
    // Not connected: the box says so (the code shows once it listens).
    await tester.pumpAndSettle();
    expect(find.text(l.webChatNotConnected), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// The chat sites' host for the program window (see `web_chat_host.dart`),
/// with the words of the interface language.
library;

import 'dart:async';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../state/app_state.dart';
import '../state/batch.dart' show networkApproved;
import 'android_browser.dart' show AndroidBrowserLabels;
import 'recipe_repos.dart';
import 'web_chat_host.dart';
import 'web_chat_runner.dart';

/// What the main window tells about the chat sites (a site waits for the
/// user in the browser window).
final webChatNotices = StreamController<String>.broadcast();

final webChatHostProvider = Provider<WebChatHost>((ref) {
  final services = ref.read(servicesProvider);
  AppLocalizations l() => lookupAppLocalizations(Locale(ref.read(settingsProvider).uiLanguage == 'en' ? 'en' : 'ru'));
  final host = WebChatHost(
    dataDir: services.paths.root,
    loadAsset: rootBundle.loadString,
    words: () {
      final w = l();
      return WebChatWords(
        title: w.webChatBannerTitle,
        problem: (kind) => switch (kind) {
          WebProblemKind.check => w.webChatProblemCheck,
          WebProblemKind.consent => w.webChatProblemConsent,
          WebProblemKind.login => w.webChatProblemLogin,
          WebProblemKind.limit => w.webChatProblemLimit,
          WebProblemKind.error => w.webChatProblemError,
        },
        continueLabel: w.webChatContinue,
        cancelLabel: w.cancel,
        sentAsk: w.webChatSentAsk,
        waitLabel: w.webChatWaitAnswer,
        resendLabel: w.webChatResend,
        sendUnknown: w.webChatSendUnknown,
      );
    },
    androidLabels: () {
      final w = l();
      return AndroidBrowserLabels(
        back: w.webChatBarBack,
        reload: w.webChatBarReload,
        hide: w.webChatBarHide,
        close: w.webChatBarClose,
      );
    },
    windowTitle: (profile) =>
        l().webChatWindowTitle(profile == WebProfile.main ? l().webChatProfileMain : l().webChatProfileClean),
    approved: (key) => networkApproved(ref, key),
    onProblem: (kind, recipe) => webChatNotices.add(l().webChatNotice(recipe.name)),
    log: services.appLog.child(stage: 'web_chat'),
  );
  ref.onDispose(host.dispose);
  return host;
});

/// The links of recipes of the library (Settings → Chat sites).
final recipeReposProvider = Provider<RecipeRepos>((ref) => RecipeRepos(ref.read(webChatHostProvider).library));

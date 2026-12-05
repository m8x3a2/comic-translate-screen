/// What the Screen Translator asks of the program around it ([ScreenHost]):
/// its settings, names, the reading and translating, and the windows.
library;

import 'dart:async';

import 'package:ct_core/ct_core.dart';

import '../l10n/app_localizations.dart';
import 'ocr_label.dart';
import 'screen_session.dart';

/// The pages of the Screen Translator's settings the menu opens.
enum ScreenSettingsPage { main, recognition, history }

/// What the controller needs from the program.
abstract interface class ScreenHost {
  AppLocalizations get l;
  ScreenToolSettings get settings;
  Future<void> change(ScreenToolSettings Function(ScreenToolSettings s) change);

  /// The name of translator [id] as the user knows it (a connection of
  /// "Own server": its name).
  String translatorName(String id);

  /// The translator of the program (for "as in the program").
  String get programTranslator;

  /// How the screen reads now ([AppSettings.screenOcr]).
  ScreenOcrSettings get ocr;

  /// What reads the screen, as the menu tells it.
  ScreenOcrLabel get ocrLabel;

  /// Whether the screen's translator may send text now (allowed "always").
  Future<bool> translatorApproved();

  /// The screen's reading and translating start again (another translator).
  void resetPipeline();

  ScreenSession newSession(void Function(ScreenSessionState state) onChange);

  /// The program window in front ([settings]: at the Screen Translator's
  /// settings).
  void openProgram({required bool settings});

  /// The program window in front at [page] of the Screen Translator's
  /// settings.
  void openSettings(ScreenSettingsPage page);

  /// The user turned the Screen Translator off.
  void turnOff();

  /// [text] to the clipboard.
  void copyText(String text);

  /// A bug report with what the Screen Translator did (its log), shown in
  /// its folder.
  Future<void> bugReport();

  /// The keys Windows refused (taken by another program): the settings say
  /// so.
  void keysRefused(List<ScreenKeyAction> actions);

  /// The program's browser window of a chat site is open (the chat site
  /// translates or reads), maybe hidden.
  bool get webChatOpen;

  /// That window shown as it is: what the site shows now.
  Future<void> showWebChat();

  /// The translation profiles saved (Settings → Profiles and templates).
  List<TranslationProfile> get profiles;

  /// The profile the screen translates and reads with now, if one is.
  TranslationProfile? get activeProfile;

  /// Profile [p] put in place for the screen: its own settings, or the
  /// editor's when it works "as in the editor".
  Future<void> useProfile(TranslationProfile p);
}

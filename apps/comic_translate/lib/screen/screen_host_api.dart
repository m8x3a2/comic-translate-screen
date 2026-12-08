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

  /// The spend of this session as the menu tells it (requests, tokens,
  /// thinking); null while nothing is spent.
  String? get spendLine;

  /// The service of the screen's model by key can tell about its key, and
  /// the menu's button is on ([ScreenToolSettings.keyButton]).
  bool get hasKeyStatus;

  /// Asks the service about the key (balance, limit) and tells it in a line
  /// (or why it could not); never throws.
  Future<({String text, bool error})> keyStatusLine();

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

  /// That window shown as it is: what the site shows now.

  /// The translation profiles saved (Settings → Profiles and templates).
  List<TranslationProfile> get profiles;

  /// The profile the screen translates and reads with now, if one is.
  TranslationProfile? get activeProfile;

  /// Profile [p] put in place for the screen: its own settings, or the
  /// editor's when it works "as in the editor".
  Future<void> useProfile(TranslationProfile p);
}

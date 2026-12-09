/// The sections of the settings and which side (comics or screen) shows
/// each.
library;

import 'package:flutter/material.dart';

enum SettingsSection {
  general,
  translator,
  exchange,
  ocr,
  cleaning,
  text,
  upscale,
  export,
  keys,
  models,
  profiles,
  history,
  transfer,
  storage,
  about,
  screen,
  screenPlate,
  screenDisplay,
  screenFrames,
  screenRead,
  screenTranslator,
  screenKeys,
  screenSets,
  screenHistory,
}

/// A section to go to from inside another: the open settings switch to it.
final settingsGoTo = ValueNotifier<SettingsSection?>(null);

/// The sections on both sides, comics' and screen's: one for both, shown
/// where the user is ("Profiles and templates").
const bothSides = {SettingsSection.profiles, SettingsSection.storage};

/// The sections of the Screen Translator (the owner's wish of 2026-11-20:
/// its settings apart from the comics', switched at the top).
const screenSections = {
  SettingsSection.screen,
  SettingsSection.screenPlate,
  SettingsSection.screenDisplay,
  SettingsSection.screenFrames,
  SettingsSection.screenRead,
  SettingsSection.screenTranslator,
  SettingsSection.screenKeys,
  SettingsSection.screenSets,
  SettingsSection.screenHistory,
};

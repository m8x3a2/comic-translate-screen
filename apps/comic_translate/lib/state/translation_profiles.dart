/// Translation profiles in use (the owner's idea of 2026-12-05): what the
/// editor or the screen translates and reads with now, as a profile; a
/// profile put in place there. The list is one for both.
library;

import 'package:ct_core/ct_core.dart';

import '../screen/screen_pipeline.dart' show screenSettings;

/// The screen keeps a translator and a reader of its own ("Own settings"):
/// a profile chosen for the screen changes those, not the editor's.
bool screenHasOwn(AppSettings s) => s.screenTool.profile == ScreenProfile.own;

/// What [s] translates and reads with now: the screen's ([screen]: as it
/// works, its own settings or the editor's) or the editor's.
TranslationProfile profileNow(AppSettings s, {required bool screen, String name = ''}) =>
    TranslationProfile.of(screen ? screenSettings(s) : s, name: name);

/// [p] put in place: the screen's own settings when [screen] and the
/// screen has them, else the editor's (the screen "as in the editor"
/// follows).
void applyProfile(AppSettings s, TranslationProfile p, {required bool screen}) {
  if (screen && screenHasOwn(s)) {
    s.screenTool = p.applyToScreen(s.screenTool, s);
  } else {
    p.applyTo(s);
  }
}

/// The saved profile the editor or the screen ([screen]) is on now, if any.
TranslationProfile? activeProfile(AppSettings s, {required bool screen}) {
  final now = profileNow(s, screen: screen);
  return s.translationProfiles.where((p) => p.sameAs(now)).firstOrNull;
}

/// [s] with profile [p] saved (one of the same name replaced, in its place).
void saveProfile(AppSettings s, TranslationProfile p) {
  final at = s.translationProfiles.indexWhere((x) => x.name == p.name);
  if (at < 0) {
    s.translationProfiles = [...s.translationProfiles, p];
  } else {
    s.translationProfiles = [...s.translationProfiles]..[at] = p;
  }
}

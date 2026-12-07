/// The Screen Translator's own recognition and translator shown with the
/// very tabs of the comics (the owner's wish of 2026-12-05: "the same as in
/// Comic Translator, as if the tabs were published there"): under
/// [ScreenOwnScope] those tabs show the settings as the screen reads with
/// them ([screenSettings]) and a change goes into the screen's own settings
/// ([screenOwnFromEditor]); the editor's recognition stays as it is. What
/// both share anyway (connections of "Own server", keys, request templates,
/// a translator's model, the fixes of text) is changed for both, as before.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../screen/screen_pipeline.dart' show screenOwnFromEditor, screenSettings;
import '../../../../state/app_state.dart';
import '../../../common/settings_target.dart';

/// [main] after the tabs changed the screen's view of it into [shown]: the
/// screen's own settings from [shown], what the editor has of its own from
/// [main], everything else (shared) from [shown].
AppSettings screenOwnChanged(PluginRegistry registry, AppSettings main, AppSettings shown) {
  final next = AppSettings.fromJson(shown.toJson());
  // The editor's own: as they were.
  next
    ..contentKind = main.contentKind
    ..detector = main.detector
    ..screenDetector = main.screenDetector
    ..readLevel = main.readLevel
    ..screenReadLevel = main.screenReadLevel
    ..textPrep = main.textPrep
    ..screenTextPrep = main.screenTextPrep
    ..checkLines = main.checkLines
    ..ocr = main.ocr
    ..translator = main.translator
    ..sourceLanguage = main.sourceLanguage
    ..ownServerOcrProfile = main.ownServerOcrProfile
    ..ownServerProfile = main.ownServerProfile
    ..sendPageImage = main.sendPageImage;
  // The recognition's values are the screen's (kept in its OCR settings);
  // the editor's values of that engine stay.
  for (final id in {shown.ocr, screenSettings(main).ocr}) {
    final before = main.plugins[id];
    before == null ? next.plugins.remove(id) : next.plugins[id] = {...before};
  }
  final own = screenOwnFromEditor(registry, shown);
  next.screenTool = own.copyWith(
    // Whatever the screen's own had besides (its look, keys, frames…) stays.
    profile: ScreenProfile.own,
  );
  return next;
}

/// Shows [child] (the comics' recognition and translator tabs) with the
/// screen's own settings and saves their changes there.
class ScreenOwnScope extends ConsumerWidget {
  const ScreenOwnScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final main = ref.watch(settingsProvider);
    final registry = ref.watch(servicesProvider).registry;
    return SettingsTarget(
      settings: screenSettings(main),
      change: (change) async {
        final now = ref.read(settingsProvider);
        final shown = screenSettings(now);
        change(shown);
        await ref.read(settingsProvider.notifier).replace(screenOwnChanged(registry, now, shown));
      },
      child: child,
    );
  }
}

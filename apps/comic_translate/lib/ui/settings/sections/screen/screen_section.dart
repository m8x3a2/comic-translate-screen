/// The Screen Translator's settings: its tabs and which widget shows each.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../state/app_state.dart';
import '../../settings_controls.dart';
import 'screen_keys_section.dart';
import 'screen_main_section.dart';
import 'screen_read_section.dart';
import 'screen_translator_section.dart';
import 'screen_sets_section.dart';

/// The parts of the Screen Translator's settings, a tab each (the owner's
/// wish of 2026-12-05: the plate, the display and touches, and the frames
/// apart from the main ones).
enum ScreenSettingsTab { main, plate, display, frames, read, translator, keys, sets }

/// The Screen Translator's settings (the owner's wish of 2026-11-20), a tab
/// of [ScreenSettingsTab] each. "Simple" shows what most people change;
/// "Full" all of it (2026-11-26).
class ScreenSection extends ConsumerWidget {
  const ScreenSection(this.part, {super.key});

  final ScreenSettingsTab part;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final t = s.screenTool;
    final registry = ref.watch(servicesProvider).registry;
    void tool(ScreenToolSettings Function(ScreenToolSettings t) change) =>
        changeSettings(ref, (s) => s.screenTool = change(s.screenTool));
    return switch (part) {
      ScreenSettingsTab.main ||
      ScreenSettingsTab.plate ||
      ScreenSettingsTab.display ||
      ScreenSettingsTab.frames => ScreenMainSection(part: part, s: s, t: t, registry: registry, tool: tool),
      ScreenSettingsTab.read => const ScreenReadSection(),
      ScreenSettingsTab.translator => const ScreenTranslatorSection(),
      ScreenSettingsTab.keys => const ScreenKeysSection(),
      ScreenSettingsTab.sets => const ScreenSetsSection(),
    };
  }
}

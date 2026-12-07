/// "As in the editor" or "Own settings for the screen", and what the
/// screen works with.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../screen/screen_mode.dart';
import '../../../../screen/screen_pipeline.dart' show screenOwnFromEditor, screenSettings;
import '../../../../state/app_state.dart';
import '../../../common/phone_layout.dart';
import '../../../common/labels.dart';
import '../../../common/plugin_strings.dart';
import '../../settings_controls.dart';
import '../../settings_section.dart';

/// "As in the editor" or "Own settings for the screen" (2026-11-28): the
/// choice, what the screen works with now (what finds the text, the OCR and
/// its way, the level, the preparation, the language, the translator with
/// its level), what "as in the editor" cannot be the same, and the ways from
/// one to the other.
class ScreenProfilePanel extends ConsumerWidget {
  const ScreenProfilePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final s = ref.watch(settingsProvider);
    final registry = ref.watch(servicesProvider).registry;
    final tool = s.screenTool;
    final editor = tool.profile == ScreenProfile.editor;
    String name(String id) => registry.contains(id) ? pluginName(context, registry.info(id)) : id;
    final label = screenOcrLabel(
      s,
      registry,
      l,
      name,
      option: (id, key, value) {
        final info = registry.contains(id) ? registry.info(id) : null;
        final field = info?.field(key);
        return info == null || field == null ? value : optionLabel(context, info, field, value, value);
      },
    );
    final screen = screenSettings(s);
    void set(ScreenToolSettings Function(AppSettings s) change) => changeSettings(ref, (s) => s.screenTool = change(s));
    final ocr = [
      label.engine,
      if (label.connection.isNotEmpty) label.connection,
      if (label.model.isNotEmpty) label.model,
    ].join(' · ');
    final rows = <(String, String)>[
      (l.screenContentLabel, screen.contentKind == ContentKind.comics ? l.screenContentComics : l.screenContentScreens),
      if (!label.together || !tool.whole) (l.screenSummaryFind, label.detector),
      (l.screenSummaryOcr, '$ocr — ${label.together ? l.screenModeImage : l.screenModeOcr}'),
      if (label.level.isNotEmpty) (l.screenSummaryLevel, label.level),
      if (label.textPrep.isNotEmpty) (l.screenSummaryPrep, label.textPrep),
      if (screen.contentKind == ContentKind.comics && label.textPrep.isNotEmpty)
        (l.screenSummaryCheckLines, screen.checksLines ? l.screenOn : l.screenOff),
      (l.screenSourceLabel, label.source),
      (l.screenTranslatorLabel, label.together ? l.screenSummaryByModel : label.translator),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<ScreenProfile>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: ScreenProfile.editor,
                    label: Text(l.screenProfileEditor),
                    icon: isPhoneLayout(context) ? null : const Icon(Icons.sync_alt),
                    tooltip: l.screenProfileEditorHelp,
                  ),
                  ButtonSegment(
                    value: ScreenProfile.own,
                    label: Text(l.screenProfileOwn),
                    icon: isPhoneLayout(context) ? null : const Icon(Icons.tune),
                    tooltip: l.screenProfileOwnHelp,
                  ),
                ],
                selected: {tool.profile},
                onSelectionChanged: (v) => set((s) => s.screenTool.copyWith(profile: v.first)),
              ),
            ),
            const SizedBox(height: 6),
            Text(editor ? l.screenProfileEditorHelp : l.screenProfileOwnHelp, style: theme.textTheme.bodySmall),
            const SizedBox(height: 10),
            Text(l.screenSummaryTitle, style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            for (final (what, value) in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: '$what: ',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor),
                      ),
                      TextSpan(text: value, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
              ),
            if (label.problem case final problem?)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(problem, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
              ),
            if (editor) ...[
              const SizedBox(height: 6),
              Text(l.screenProfileEditorDiffs, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => set((s) => screenOwnFromEditor(registry, s)),
                  icon: const Icon(Icons.copy_all_outlined),
                  label: Text(editor ? l.screenProfileCopyToOwn : l.screenProfileCopyEditor),
                ),
                if (!editor)
                  TextButton.icon(
                    onPressed: () => set((s) => s.screenTool.copyWith(profile: ScreenProfile.editor)),
                    icon: const Icon(Icons.sync_alt),
                    label: Text(l.screenProfileBack),
                  ),
                if (editor)
                  TextButton.icon(
                    onPressed: () => SettingsJump.to(context, SettingsSection.ocr, l.screenProfileEditor),
                    icon: const Icon(Icons.open_in_new),
                    label: Text(l.screenProfileOpenEditor),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

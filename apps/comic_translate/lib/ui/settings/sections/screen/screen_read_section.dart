/// Settings → Screen → Recognition.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../screen/screen_mode.dart';
import '../../../../screen/screen_pipeline.dart' show screenSettings;
import '../../../../state/app_state.dart';
import '../../../common/labels.dart';
import '../../../common/plugin_strings.dart';
import '../../../common/translator_history_dialog.dart';
import '../../settings_controls.dart';
import '../../settings_section.dart';
import '../ocr_section.dart';
import 'screen_own_scope.dart';
import 'screen_profile_panel.dart';

/// "Screen → Recognition": see [_read].
class ScreenReadSection extends ConsumerWidget {
  const ScreenReadSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(settingsProvider);
    final registry = ref.watch(servicesProvider).registry;
    return _read(context, ref, context.l10n, Theme.of(context), s, registry);
  }

  /// "Screen → Recognition" (2026-11-27): the screen's own engine, model,
  /// connection and way of translating, apart from the comics'; then how
  /// text is found, and where to look when nothing is shown.
  Widget _read(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations l,
    ThemeData theme,
    AppSettings s,
    PluginRegistry registry,
  ) {
    final o = s.screenOcr;
    void ocr(ScreenOcrSettings Function(AppSettings s, ScreenOcrSettings o) change) =>
        changeSettings(ref, (s) => s.screenTool = s.screenTool.copyWith(ocr: change(s, s.screenOcr)));
    final info = registry.contains(o.engine) ? registry.info(o.engine) : null;
    // The mode switch: a model by key (one switch for the
    // settings, the ball's menu and the request).
    final byModel = o.canTogether && info != null;
    final missing = s.screenOcrConnectionMissing;
    final screen = screenSettings(s);
    final sourceName = screen.sourceLanguage == Languages.auto
        ? l.screenSourceAuto
        : Languages.byName(screen.sourceLanguage)?.nativeLabel ?? screen.sourceLanguage;
    final engineName = screenOcrName(
      o.engine,
      screen.sourceLanguage,
      l,
      (id) => registry.contains(id) ? pluginName(context, registry.info(id)) : id,
    );
    final tool = s.screenTool;
    final editor = tool.profile == ScreenProfile.editor;
    final diagnostics = SettingsGroup(
      title: l.screenDiagnostics,
      children: [
        Text(l.screenDiagnosticsHelp, style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => showTranslatorHistory(context),
              icon: const Icon(Icons.history),
              label: Text(l.historyOpen),
            ),
            OutlinedButton.icon(
              onPressed: () => SettingsJump.to(context, SettingsSection.screenHistory, l.screenLastEmpty),
              icon: const Icon(Icons.image_search_outlined),
              label: Text(l.screenHistory),
            ),
          ],
        ),
        // The same switch as in Translator (one history for both): here
        // where a wrong reading of the screen is looked into.
        settingsSwitch(
          l.keepSentPictures,
          s.keepSentPictures,
          (v) => changeSettings(ref, (s) => s.keepSentPictures = v),
          help: l.keepSentPicturesHelp,
          info: l.keepSentPicturesInfo,
        ),
      ],
    );
    if (editor) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.screenReadIntro, style: theme.textTheme.bodySmall),
          const SizedBox(height: 12),
          const ScreenProfilePanel(),
          diagnostics,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.screenReadIntro, style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        const ScreenProfilePanel(),
        if (missing)
          Card(
            color: theme.colorScheme.errorContainer,
            margin: const EdgeInsets.only(bottom: 16),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.link_off, color: theme.colorScheme.onErrorContainer),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l.screenOcrMissingTitle,
                          style: theme.textTheme.titleSmall?.copyWith(color: theme.colorScheme.onErrorContainer),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    l.screenOcrMissingHelp,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onErrorContainer),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.tonal(
                        onPressed: () => ocr((s, o) => o.copyWith(profile: '')),
                        child: Text(l.screenOcrUseFirst(ownServerConnectionTitle(s, '', l))),
                      ),
                      OutlinedButton(
                        onPressed: () => ocr((s, o) => o.copyWith(engine: 'default', fromImage: false)),
                        child: Text(l.screenOcrUseLocal),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        SettingsGroup(
          title: l.screenOcrGroup,
          children: [
            Text(l.screenModeLabel, style: theme.textTheme.labelLarge),
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerLeft,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: true,
                    enabled: byModel,
                    label: Text(l.screenModeImage),
                    icon: const Icon(Icons.image_outlined),
                    tooltip: byModel ? l.screenModeImageHelp : l.screenModeNeedsModel,
                  ),
                  ButtonSegment(
                    value: false,
                    label: Text(l.screenModeOcr),
                    icon: const Icon(Icons.text_fields),
                    tooltip: l.screenModeOcrHelp,
                  ),
                ],
                selected: {byModel && o.fromImage},
                onSelectionChanged: (v) => ocr((s, o) => o.copyWith(fromImage: v.first)),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              !byModel
                  ? l.screenModeLocalHint(engineName)
                  : o.fromImage
                  ? l.screenModeImageHelp
                  : l.screenModeOcrHelp,
              style: theme.textTheme.bodySmall,
            ),
            if (byModel)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.screenOnlyTranslation),
                subtitle: Text(o.fromImage ? l.screenOnlyTranslationHelp : l.screenOnlyTranslationOff),
                value: o.onlyTranslation,
                onChanged: o.fromImage ? (v) => ocr((s, o) => o.copyWith(onlyTranslation: v)) : null,
              ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.translate),
              title: Text(l.screenSourceLink(sourceName)),
              subtitle: Text(l.screenSourceLinkHelp),
              trailing: TextButton(
                onPressed: () => SettingsJump.to(context, SettingsSection.screen, l.screenSourceLabel),
                child: Text(l.screenSourceChange),
              ),
            ),
          ],
        ),
        // The comics' own recognition tab with the screen's settings (the
        // owner's wish of 2026-12-05); the translator has a tab of its own
        // (2026-12-07: here its settings looked like the recognition's).
        Text(l.screenOwnTabsHelp, style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        const ScreenOwnScope(child: OcrSection(forScreen: true)),
        diagnostics,
      ],
    );
  }
}

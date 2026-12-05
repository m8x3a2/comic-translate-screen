/// Settings → Screen → Recognition.
library;

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart' show llmPromptSetting, webChatOcrId;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../../screen/screen_mode.dart';
import '../../../../screen/screen_pipeline.dart' show screenSettings;
import '../../../../state/app_state.dart';
import '../../../common/info_hint.dart';
import '../../../common/labels.dart';
import '../../../common/plugin_form.dart';
import '../../../common/plugin_strings.dart';
import '../../../common/translator_history_dialog.dart';
import '../../settings_controls.dart';
import '../../settings_section.dart';
import '../../usage_section.dart';
import '../../web_chat_panel.dart';
import '../ocr_section.dart';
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
    // The mode switch: a model by key or a chat site (one switch for the
    // settings, the ball's menu and the request).
    final byModel = o.canTogether && info != null;
    final ownOcr = o.engine == ScreenOcrSettings.ownServerOcrId;
    final connection = registry.contains('openai_compatible') ? registry.info('openai_compatible') : null;
    final missing = s.screenOcrConnectionMissing;
    final profile = o.profile;
    final screen = screenSettings(s);
    final model = '${screen.pluginValues(o.engine)['model'] ?? ''}'.trim();
    final sourceName = screen.sourceLanguage == Languages.auto
        ? l.screenSourceAuto
        : Languages.byName(screen.sourceLanguage)?.nativeLabel ?? screen.sourceLanguage;
    final engineName = screenOcrName(
      o.engine,
      screen.sourceLanguage,
      l,
      (id) => registry.contains(id) ? pluginName(context, registry.info(id)) : id,
    );
    const ownAddress = '\u0000own';
    final tool = s.screenTool;
    final editor = tool.profile == ScreenProfile.editor;
    void own(ScreenToolSettings Function(ScreenToolSettings t) change) =>
        changeSettings(ref, (s) => s.screenTool = change(s.screenTool));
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
            PluginPicker(
              label: l.screenOcrEngine,
              kind: PluginKind.ocr,
              value: o.engine,
              exclude: ScreenOcrSettings.unfit,
              settingsOf: screenSettings,
              onChanged: (v) => ocr((s, o) => screenOcrWithEngine(s, o, v)),
            ),
            if (ownOcr && connection != null) ...[
              SettingsDropdown<String>(
                label: l.screenOcrConnectionLabel,
                value: profile ?? ownAddress,
                options: {
                  for (final c in ['', ...s.ownServerNames.keys]) c: ownServerConnectionTitle(s, c, l),
                  if (profile == null) ownAddress: l.screenOcrOwnAddress,
                  if (missing) profile!: l.screenOcrConnectionGone,
                },
                onChanged: (v) =>
                    ocr((s, o) => v == ownAddress ? o.copyWith(clearProfile: true) : o.copyWith(profile: v)),
                help: l.screenOcrConnectionHelp,
              ),
              if (profile != null && !missing) SharedOcrConnection(connection, AppSettings.ownServerStorageId(profile)),
            ],
            const SizedBox(height: 8),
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
            if (info != null && info.settings.isNotEmpty)
              PluginSettingsForm(
                info,
                key: ValueKey(('screen', info.id, profile)),
                settingsOf: screenSettings,
                write: (s, key, value) =>
                    s.screenTool = s.screenTool.copyWith(ocr: s.screenOcr.withValue(info.id, key, value)),
                hiddenFields: {
                  RequestTemplate.httpSettingKey,
                  llmPromptSetting.key,
                  ...ScreenOcrSettings.ownKeys,
                  if (ownOcr && profile != null) ...{'api_url', 'api_key', 'chat_path', 'models_path'},
                },
              ),
            if (info != null && info.id == webChatOcrId)
              WebChatPanel(
                info,
                screen.pluginValues(info.id),
                settingsOf: screenSettings,
                write: (s, key, value) =>
                    s.screenTool = s.screenTool.copyWith(ocr: s.screenOcr.withValue(info.id, key, value)),
              ),
            if (info != null && info.privacy.sendsData && info.field('model') != null) PriceHint(info.id, model),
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
        SettingsGroup(
          title: l.screenFindGroup,
          children: [
            if (o.together && s.screenTool.whole)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(l.screenFindNotUsed, style: theme.textTheme.bodySmall),
              ),
            // The screen's own: the editor's settings stay as they are.
            Text(l.screenOwnFindHelp, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            PluginPicker(
              label: l.screenOwnDetector,
              kind: PluginKind.detector,
              value: screen.activeDetector,
              onChanged: (v) => own((t) => t.copyWith(detector: v)),
            ),
            if (leveledOcrIds.contains(o.engine))
              SettingsDropdown<ReadLevel>(
                label: l.screenOwnLevel,
                value: screen.activeReadLevel,
                options: {
                  ReadLevel.simple: l.readLevelSimple,
                  ReadLevel.medium: l.readLevelMedium,
                  for (final level in const [ReadLevel.high, ReadLevel.ultra])
                    if (screen.activeReadLevel == level || registry.contains(vlmReaderId))
                      level: level == ReadLevel.high ? l.readLevelHigh : l.readLevelUltra,
                },
                onChanged: (v) => own((t) => t.copyWith(readLevel: v.name)),
                help: screen.sourceLanguage == 'English' ? null : l.screenLevelOnlyEnglishHelp,
                info: l.readLevelInfo,
              ),
            if (!o.byModel)
              withInfo(
                PluginPicker(
                  label: l.screenOwnTextPrep,
                  kind: PluginKind.textPrep,
                  value: screen.activeTextPrep,
                  onChanged: (v) => own((t) => t.copyWith(textPrep: v)),
                ),
                l.textPrepInfo,
              ),
            if (!o.byModel && tool.content == ScreenContent.comics)
              settingsSwitch(
                l.screenOwnCheckLines,
                screen.checkLines,
                (v) => own((t) => t.copyWith(checkLines: v)),
                help: l.screenOwnCheckLinesHelp,
              ),
          ],
        ),
        diagnostics,
      ],
    );
  }
}

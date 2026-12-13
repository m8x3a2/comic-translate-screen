/// Settings → Recognition (the comics').
library;

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart' show llmPromptSetting;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../../../state/app_state.dart';
import '../../../state/memory_need.dart';
import '../../common/content_kind_switch.dart';
import '../../common/info_hint.dart';
import '../../common/labels.dart';
import '../../common/plugin_form.dart';
import '../model_prompt.dart';
import '../ocr_languages.dart';
import '../own_server_profiles.dart';
import '../request_templates.dart';
import '../history_section.dart';
import '../settings_controls.dart';
import '../settings_section.dart';
import '../usage_section.dart';
import '../../common/settings_target.dart';

/// "Now: Medium, needs ≈ 3.9 GB of 4.8 GB the networks may take here."
String _levelAutoHelp(AppLocalizations l, PluginRegistry registry, AppSettings s) {
  final budget = deviceMemoryBudgetMb();
  final level = s.activeReadLevel;
  final name = readLevelLabel(l, level);
  final need = formatMb(levelMemoryMb(registry, s, level));
  return budget == null ? l.levelAutoHelpUnknown(name, need) : l.levelAutoHelp(name, need, formatMb(budget));
}

class OcrSection extends ConsumerWidget {
  const OcrSection({super.key, this.forScreen = false});

  /// Shown for the Screen Translator's own settings: its way of translating
  /// ("From picture", "translation only") is the screen's switch above, not
  /// the comics' fields.
  final bool forScreen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final s = watchAppSettings(ref);
    final services = ref.watch(servicesProvider);
    Widget pluginWithForm(String label, PluginKind kind, String value, void Function(AppSettings s, String v) apply) {
      final info = services.registry.contains(value) ? services.registry.info(value) : null;
      final ownOcr = info?.id == 'openai_compatible_ocr';
      final profile = s.ownServerOcrProfile;
      final connection = services.registry.contains('openai_compatible')
          ? services.registry.info('openai_compatible')
          : null;
      return SettingsGroup(
        children: [
          PluginPicker(
            label: label,
            kind: kind,
            value: value,
            onChanged: (v) => changeSettings(ref, (s) => apply(s, v)),
          ),
          if (kind == PluginKind.ocr && info != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                icon: const Icon(Icons.language),
                label: Text(l.ocrLanguagesAndModels),
                onPressed: () => showOcrLanguages(context, info, s),
              ),
            ),
          if (ownOcr && connection != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OwnServerProfiles(connection, forOcr: true),
                  const SizedBox(height: 4),
                  Text(l.ownServerOcrConnectionHelp, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          if (ownOcr &&
              connection != null &&
              profile != null &&
              (profile.isEmpty || s.ownServerNames.containsKey(profile)))
            SharedOcrConnection(connection, AppSettings.ownServerStorageId(profile)),
          if (info != null && info.settings.isNotEmpty)
            PluginSettingsForm(
              info,
              key: ValueKey((info.id, ownOcr ? profile : null)),
              hiddenFields: {
                RequestTemplate.httpSettingKey,
                llmPromptSetting.key,
                if (ownOcr && profile != null) ...{'api_url', 'api_key', 'chat_path', 'models_path'},
                if (forScreen) ...ScreenOcrSettings.ownKeys,
              },
            ),
          if (info?.field(llmPromptSetting.key) != null)
            ModelPromptButton(pluginId: info!.id, storageId: info.id, reader: true),
          if (info != null && info.privacy.sendsData && info.field('model') != null)
            PriceHint(info.id, '${s.pluginValues(info.id)['model'] ?? ''}'),
          // A model over the network reads (and often translates): what it
          // got and answered is in History.
          if (kind == PluginKind.ocr && info != null && info.privacy.sendsData) RequestHistoryLink(screen: forScreen),
        ],
      );
    }

    final wholePage = services.registry.contains(s.ocr) && services.registry.readsWholePage(s.ocr);
    final indexReader = s.activeReadLevel.indexVisionReader;
    final useIndex = indexReader != null && s.indexVisionOcr && services.registry.contains(indexReader);
    final offerIndex = services.registry.contains(indexVisionHighId) || services.registry.contains(indexVisionUltraId);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: l.contentKind,
          children: [
            const Align(alignment: Alignment.centerLeft, child: ContentKindSwitch()),
            const SizedBox(height: 4),
            Text(l.contentKindInfo, style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
        pluginWithForm(l.ocr, PluginKind.ocr, s.ocr, (s, v) => s.ocr = v),
        if (s.contentKind == ContentKind.screens)
          pluginWithForm(l.detectorScreens, PluginKind.detector, s.screenDetector, (s, v) => s.screenDetector = v)
        else
          pluginWithForm(l.detector, PluginKind.detector, s.detector, (s, v) => s.detector = v),
        SettingsGroup(
          children: [
            if (leveledOcrIds.contains(s.ocr))
              SettingsDropdown<ReadLevel>(
                label: s.contentKind == ContentKind.screens ? l.readLevelScreens : l.readLevel,
                value: s.activeReadLevel,
                options: {
                  ReadLevel.simple: l.readLevelSimple,
                  ReadLevel.medium: l.readLevelMedium,
                  for (final level in const [ReadLevel.high, ReadLevel.ultra])
                    if (s.activeReadLevel == level || slowReaderHere(services.registry))
                      level: level == ReadLevel.high ? l.readLevelHigh : l.readLevelUltra,
                },
                onChanged: (v) => changeSettings(ref, (s) {
                  s.levelAuto = false;
                  s.contentKind == ContentKind.screens ? s.screenReadLevel = v : s.readLevel = v;
                }),
                info: useIndex ? l.indexVisionOcrHelp : l.readLevelInfo,
              ),
            if (leveledOcrIds.contains(s.ocr) && indexReader != null && (offerIndex || s.indexVisionOcr))
              settingsSwitch(
                l.indexVisionOcr,
                s.indexVisionOcr,
                (v) => settingsChanger(ref).change((s) => s.indexVisionOcr = v),
                help: s.indexVisionOcr && !useIndex ? l.indexVisionOcrUnavailable : l.indexVisionOcrHelp,
              ),
            // Explain what can run when the selected level lacks its slow reader.
            if (leveledOcrIds.contains(s.ocr) && indexReader != null && !useIndex) const _SlowReaderMissing(),
            if (leveledOcrIds.contains(s.ocr))
              settingsSwitch(
                l.levelAuto,
                s.levelAuto,
                (v) async {
                  await settingsChanger(ref).change((s) => s.levelAuto = v);
                  if (v) {
                    await applyAutoLevel(readAppSettings(ref), settingsChanger(ref).change, services.registry);
                  }
                },
                help: _levelAutoHelp(l, services.registry, s),
                info: l.levelAutoInfo,
              ),
            // A model that reads the whole page takes no prepared text and no
            // check of lines (PagePipeline skips both): not shown then (the
            // settings review of 2026-12-08).
            if (!wholePage)
              withInfo(
                PluginPicker(
                  label: s.contentKind == ContentKind.screens ? l.textPrepScreens : l.textPrep,
                  kind: PluginKind.textPrep,
                  value: s.activeTextPrep,
                  onChanged: (v) => changeSettings(
                    ref,
                    (s) => s.contentKind == ContentKind.screens ? s.screenTextPrep = v : s.textPrep = v,
                  ),
                ),
                l.textPrepInfo,
              ),
            if (!wholePage && !const {textPrepOffId, plainX15Id, plainX2Id}.contains(s.activeTextPrep))
              SettingsDropdown<int>(
                label: l.textPrepSeconds,
                value: s.textPrepSeconds,
                options: {
                  30: l.secondsShort('30'),
                  60: l.textPrepSecondsDefault,
                  120: l.minutesShort('2'),
                  300: l.minutesShort('5'),
                  600: l.minutesShort('10'),
                  0: l.noTimeLimit,
                },
                onChanged: (v) => changeSettings(ref, (s) => s.textPrepSeconds = v),
                info: l.textPrepSecondsInfo,
              ),
            // Only where they can change something (the settings review of
            // 2026-12-09): Cyrillic text, English text, or "Auto".
            if (_cyrillicSource(s.sourceLanguage))
              settingsSwitch(
                l.fixCyrillic,
                s.fixCyrillicLookalikes,
                (v) => changeSettings(ref, (s) => s.fixCyrillicLookalikes = v),
                help: l.fixCyrillicHelp,
              ),
            if (s.sourceLanguage == Languages.auto || s.sourceLanguage == 'English')
              settingsSwitch(
                l.splitGluedWords,
                s.splitGluedWords,
                (v) => changeSettings(ref, (s) => s.splitGluedWords = v),
                info: l.splitGluedWordsInfo,
              ),
            if (s.contentKind == ContentKind.comics && !wholePage)
              settingsSwitch(
                l.checkLines,
                s.checkLines,
                (v) => changeSettings(ref, (s) => s.checkLines = v),
                info: l.checkLinesInfo,
              ),
          ],
        ),
      ],
    );
  }
}

class SharedOcrConnection extends ConsumerWidget {
  const SharedOcrConnection(this.info, this.storageId, {super.key});

  final PluginInfo info;
  final String storageId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final s = watchAppSettings(ref);
    final template = s.requestTemplateFor(storageId);
    final visible = {
      'api_url',
      'api_key',
      if (template?.chatPath.isNotEmpty != true && template?.http[HttpOperation.chat] == null) 'chat_path',
      if (template?.modelsPath.isNotEmpty != true && template?.http[HttpOperation.models] == null) 'models_path',
    };
    return ExpansionTile(
      key: ValueKey(storageId),
      tilePadding: EdgeInsets.zero,
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      title: Text(l.ownServerOcrSharedSettings),
      subtitle: Text(l.ownServerOcrSharedSettingsHelp),
      children: [
        RequestTemplates(storageId: storageId, forOcr: true),
        PluginSettingsForm(
          info,
          ownServerStorageId: storageId,
          hiddenFields: {
            for (final field in info.settings)
              if (!visible.contains(field.key)) field.key,
          },
        ),
      ],
    );
  }
}

/// [source] may be in Cyrillic letters: the Latin look-alikes are fixed.
bool _cyrillicSource(String source) =>
    source == Languages.auto || cyrillicLanguageCodes.contains(Languages.byName(source)?.code.toLowerCase());

/// Explains unavailable PaddleOCR-VL and offers to open Models if needed.
class _SlowReaderMissing extends ConsumerStatefulWidget {
  const _SlowReaderMissing();

  @override
  ConsumerState<_SlowReaderMissing> createState() => _SlowReaderMissingState();
}

class _SlowReaderMissingState extends ConsumerState<_SlowReaderMissing> {
  // Asked once per showing (a new question on every build never settles).
  late final _status = ref.read(servicesProvider).models.status(ModelCatalog.paddleOcrVl);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.tertiary);
    // Nothing to download on platforms without this reader.
    if (!slowReaderHere(ref.read(servicesProvider).registry)) {
      return Padding(
        key: const ValueKey('slow-reader-missing'),
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(l.readLevelNoVlHere, style: style),
      );
    }
    return FutureBuilder<ModelStatus>(
      future: _status,
      builder: (context, snap) {
        if (snap.data == null || snap.data == ModelStatus.installed) return const SizedBox.shrink();
        return Padding(
          key: const ValueKey('slow-reader-missing'),
          padding: const EdgeInsets.only(bottom: 8),
          child: Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              Text(l.readLevelNoVl, style: style),
              TextButton.icon(
                onPressed: () => SettingsJump.to(context, SettingsSection.models, l.modelVlm),
                icon: const Icon(Icons.download, size: 18),
                label: Text(l.readLevelGetVl),
              ),
            ],
          ),
        );
      },
    );
  }
}

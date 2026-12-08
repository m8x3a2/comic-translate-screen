/// Settings → Translator.
library;

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart'
    show httpRequestSpec, llmPromptSetting, llmStreamSetting, resolveOfflineLevel;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/app_state.dart';
import '../../common/help_dialog.dart';
import '../../common/info_hint.dart';
import '../../common/labels.dart';
import '../../common/plugin_form.dart';
import '../../common/plugin_strings.dart';
import '../../common/translator_history_dialog.dart';
import '../model_prompt.dart';
import '../offline_translate_check.dart';
import '../own_server_profiles.dart';
import '../request_templates.dart';
import '../settings_controls.dart';
import '../translator_test_chat.dart';
import '../usage_section.dart';
import '../../common/settings_target.dart';

class TranslatorSection extends ConsumerWidget {
  const TranslatorSection({super.key, this.forScreen = false});

  /// The Screen Translator's own tab (Settings → Screen → Translator): what
  /// only pages have (pages in one message) is left out.
  final bool forScreen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final s = watchAppSettings(ref);
    final services = ref.watch(servicesProvider);
    final info = services.registry.contains(s.translator) ? services.registry.info(s.translator) : null;
    final storageId = s.pluginStorageId(s.translator);
    final template = s.requestTemplateFor(storageId);
    final config = info == null ? null : PluginConfig.resolve(info.settings, s.pluginValues(info.id));
    final hasCustomChat = config != null && httpRequestSpec(config, HttpOperation.chat) != null;
    final keyStatus = info?.keyStatus?.call(config!);
    final apiKeyField = info?.field('api_key');
    final keyScope = (
      storageId,
      apiKeyField is SecretSetting ? s.pluginSettingSecretKey(s.translator, apiKeyField) : null,
      ref.watch(credentialRevisionProvider),
      config?.values['api_url'],
      keyStatus?.host,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          children: [
            PluginPicker(
              label: l.translator,
              kind: PluginKind.translator,
              value: s.translator,
              onChanged: (v) => changeSettings(ref, (s) => s.translator = v),
            ),
            if (info?.id == 'openai_compatible') OwnServerProfiles(info!),
            if (info?.id == 'openai_compatible' || info?.id == 'openrouter') RequestTemplates(storageId: storageId),
            if (info != null)
              PluginSettingsForm(
                info,
                key: ValueKey(storageId),
                hiddenFields: {
                  RequestTemplate.keyStatusPathKey,
                  RequestTemplate.keyStatusFieldsKey,
                  RequestTemplate.httpSettingKey,
                  llmPromptSetting.key,
                  llmStreamSetting.key,
                  ...?template?.overrides.keys,
                  if (forScreen) 'pages_per_request',
                },
              ),
            if (info?.field(llmStreamSetting.key) != null)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l.translatorStream),
                subtitle: Text(hasCustomChat ? l.translatorStreamTemplateHelp : l.translatorStreamHelp),
                value: config!.value<bool>(llmStreamSetting.key),
                onChanged: hasCustomChat
                    ? null
                    : (value) => changeSettings(ref, (s) {
                        s.plugins[storageId] = {...?s.plugins[storageId], llmStreamSetting.key: value};
                      }),
              ),
            if (info != null && const {'openai_compatible', 'openrouter'}.contains(info.id))
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => showTranslatorTestChat(
                    context,
                    info,
                    info.endpoint?.call(config!).host ?? '',
                    config!.value<String>('model'),
                  ),
                  icon: const Icon(Icons.chat_bubble_outline),
                  label: Text(l.translatorTestChat),
                ),
              ),
            if (info?.id == 'opus_mt' && config!.value<String>('level') == 'auto')
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  l.offlineAutoNow(optionLabel(context, info!, info.field('level')!, resolveOfflineLevel('auto'), '')),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            if (info?.id == 'opus_mt')
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  onPressed: () => showOfflineTranslateCheck(context),
                  icon: const Icon(Icons.translate),
                  label: Text(l.offlineCheck),
                ),
              ),
            if (info?.field(llmPromptSetting.key) != null) ModelPromptButton(pluginId: info!.id, storageId: storageId),
            if (info != null && info.privacy.sendsData && info.field('model') != null)
              PriceHint(info.id, '${s.pluginValues(info.id)['model'] ?? ''}'),
            // A server the program does not know how to ask about the key: where
            // a request of one's own goes (the owner, 2026-12-08: "no key details").
            // Always: a service may change its requests (the owner, 2026-12-08).
            if (info?.id == 'openai_compatible') ...[
              if (keyStatus == null) Text(l.keyStatusHowTo, style: Theme.of(context).textTheme.bodySmall),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  key: const ValueKey('key-request-edit'),
                  onPressed: () => editRequestTemplate(context, ref, storageId),
                  icon: const Icon(Icons.edit_note, size: 18),
                  label: Text(l.keyRequestEdit),
                ),
              ),
            ],
            if (info != null && keyStatus != null)
              KeyStatusPanel(
                info,
                preview: keyStatus,
                scope: keyScope,
                key: ValueKey((
                  keyScope,
                  config?.values[RequestTemplate.keyStatusPathKey],
                  config?.values[RequestTemplate.keyStatusFieldsKey],
                  template?.http[HttpOperation.keyStatus]?.request,
                  template?.http[HttpOperation.keyStatus]?.response,
                )),
              ),
          ],
        ),
        SettingsGroup(
          children: [
            withInfo(
              DebouncedTextField(
                key: const ValueKey('extra_context'),
                value: s.extraContext,
                label: l.extraContext,
                help: l.extraContextHelp,
                multiline: true,
                onChanged: (v) => changeSettings(ref, (s) => s.extraContext = v),
              ),
              l.extraContextInfo,
            ),
            const SizedBox(height: 8),
            // Only the translators by key take the page's picture (the settings
            // review of 2026-12-08).
            // What only pages have is not shown for the screen (the settings
            // review of 2026-12-09): it never sends the picture to the
            // translator, has no chapter and no frames without text.
            if (!forScreen && const {'openai_compatible', 'openrouter'}.contains(s.translator))
              settingsSwitch(
                l.sendPageImage,
                s.sendPageImage,
                (v) => changeSettings(ref, (s) => s.sendPageImage = v),
                help: l.sendPageImageHelp,
                info: l.sendPageImageInfo,
              ),
            if (!forScreen)
              SettingsDropdown<int>(
                label: l.rememberPages,
                value: const {0, 1, 2, 3, 5}.contains(s.rememberPages) ? s.rememberPages : 0,
                options: {0: l.rememberPagesOff, 1: '1', 2: '2', 3: '3', 5: '5'},
                onChanged: (v) => changeSettings(ref, (s) => s.rememberPages = v),
                info: l.rememberPagesInfo,
              ),
            const SizedBox(height: 8),
            if (!forScreen)
              SettingsDropdown(
                // A choice remembered in the question shows here.
                key: ValueKey('empty_frames.${s.emptyFrames.name}'),
                label: l.emptyFrames,
                value: s.emptyFrames,
                options: {
                  EmptyFrames.ask: l.emptyFramesAsk,
                  EmptyFrames.read: l.emptyFramesAlwaysRead,
                  EmptyFrames.skip: l.emptyFramesAlwaysSkip,
                },
                help: l.emptyFramesHelp,
                onChanged: (v) => changeSettings(ref, (s) => s.emptyFrames = v),
              ),
          ],
        ),
        // The editor's dictionary; the servers allowed are the same list for
        // both (shown once, with the comics).
        if (!forScreen)
          SettingsGroup(
            title: l.dictTitle,
            children: [
              settingsSwitch(
                l.dictShowEnglish,
                s.dictShowEnglish,
                (v) => changeSettings(ref, (s) => s.dictShowEnglish = v),
                help: l.dictShowEnglishHelp,
                info: l.dictInfo,
              ),
            ],
          ),
        SettingsGroup(
          title: l.usageTitle,
          children: [
            const UsagePanel(),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => showTranslatorHistory(context),
                icon: const Icon(Icons.history),
                label: Text(l.historyOpen),
              ),
            ),
            // The owner's idea of 2026-12-09: which part of the picture the
            // model got, to see why a translation went wrong. Shared with the
            // screen (one history).
            if (!forScreen)
              settingsSwitch(
                l.keepSentPictures,
                s.keepSentPictures,
                (v) => changeSettings(ref, (s) => s.keepSentPictures = v),
                help: l.keepSentPicturesHelp,
                info: l.keepSentPicturesInfo,
              ),
          ],
        ),
        if (!forScreen)
          SettingsGroup(
            title: l.approvals,
            children: [
              if (s.approvedNetworkPlugins.isEmpty) Text(l.approvalsNone, style: Theme.of(context).textTheme.bodySmall),
              for (final key in s.approvedNetworkPlugins.toList()..sort())
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.cloud_done_outlined),
                  title: Text(key.split('@').last),
                  subtitle: Text(key.split('@').first),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InfoHint(l.revokeNetworkInfo),
                      TextButton(
                        onPressed: () => changeSettings(ref, (s) => s.approvedNetworkPlugins.remove(key)),
                        child: Text(l.revoke),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        if (info?.id == 'openai_compatible')
          SettingsGroup(
            children: [
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: EdgeInsets.zero,
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: Text(l.ownServerSetupGuideTitle),
                children: [
                  SelectableText(l.ownServerSetupGuide),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: l.ownServerSetupGuide));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.ownServerGuideCopied)));
                      }
                    },
                    icon: const Icon(Icons.copy_outlined),
                    label: Text(l.ownServerCopyGuide),
                  ),
                  TextButton.icon(
                    onPressed: () => showHelp(context, HelpTopic.ownServer),
                    icon: const Icon(Icons.description_outlined),
                    label: Text(l.ownServerAiGuide),
                  ),
                ],
              ),
            ],
          ),
      ],
    );
  }
}

/// Dialogs of "Translate all": permission to send text, model downloads,
/// the report.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import '../../state/batch.dart';
import '../../state/exchange.dart';
import '../../state/steps.dart' show ChatNoFramesException;
import '../../state/workspace.dart';
import '../common/labels.dart';
import '../common/plugin_strings.dart';
import '../settings/own_server_key_field.dart' show keySlotLabel;
import '../settings/settings_screen.dart';
import 'exchange_dialog.dart';
import 'main_screen.dart' show showInExplorer;
import 'translation_review.dart';

class DialogBatchUi implements BatchUi {
  DialogBatchUi(this.context, {this.testChat = false});

  final BuildContext context;
  final bool testChat;

  @override
  Future<bool> exchange(ExchangeRequest request) async {
    if (!context.mounted) return false;
    return showExchangeDialog(context, request);
  }

  @override
  Future<bool> confirmDownload(List<ModelSpec> models) async {
    if (!context.mounted) return false;
    final l = context.l10n;
    final total = models.fold<int>(0, (a, m) => a + m.files.fold(0, (b, f) => b + f.size));
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.download_outlined),
        title: Text(l.downloadTitle),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.downloadBody(formatBytes(total))),
              const SizedBox(height: 12),
              for (final m in models)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.memory),
                  title: Text(modelText(l, m).$1),
                  subtitle: Text(
                    l.downloadFrom(
                      formatBytes(m.files.fold(0, (a, f) => a + f.size)),
                      {for (final f in m.files) f.host}.join(', '),
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.download)),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Future<NetworkChoice> confirmNetwork(
    PluginInfo translator,
    PluginEndpoint endpoint, {
    required bool sendsImage,
  }) async {
    if (!context.mounted) return NetworkChoice.cancel;
    final l = context.l10n;
    final where = endpoint.privacy == Privacy.lan ? l.networkWhereLan : l.networkWhereCloud;
    final choice = await showDialog<NetworkChoice>(
      context: context,
      builder: (c) => AlertDialog(
        icon: Icon(privacyIcon(endpoint.privacy)),
        // Pictures go when the reader reads them (2026-12-06: the title spoke
        // of text while the body told of pictures).
        title: Text(sendsImage || translator.kind == PluginKind.ocr ? l.networkTitleImages : l.networkTitle),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                testChat
                    ? l.translatorTestNetwork(endpoint.host, where)
                    : translator.kind == PluginKind.ocr
                    ? l.networkBodyReading(pluginName(context, translator), endpoint.host, where)
                    : l.networkBody(pluginName(context, translator), endpoint.host, where),
              ),
              if (sendsImage && translator.kind != PluginKind.ocr) ...[
                const SizedBox(height: 8),
                Text(l.networkBodyImage),
              ],
              if (!testChat) ...[
                const SizedBox(height: 8),
                Text(l.networkOffline, style: Theme.of(c).textTheme.bodySmall),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, NetworkChoice.cancel), child: Text(l.cancel)),
          OutlinedButton(onPressed: () => Navigator.pop(c, NetworkChoice.always), child: Text(l.allowAlways)),
          FilledButton(onPressed: () => Navigator.pop(c, NetworkChoice.once), child: Text(l.allowOnce)),
        ],
      ),
    );
    return choice ?? NetworkChoice.cancel;
  }

  @override
  Future<void> explainMissingKey(PluginInfo translator, String host) async {
    if (!context.mounted) return;
    final l = context.l10n;
    final open = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.key_outlined),
        title: Text(host.isEmpty ? l.missingAddressTitle : l.missingKeyTitle),
        content: SizedBox(
          width: 460,
          child: Text(
            host.isEmpty
                ? l.missingAddressBody(pluginName(context, translator))
                : translator.kind == PluginKind.ocr
                ? l.missingKeyBodyReading(pluginName(context, translator), host)
                : l.missingKeyBody(pluginName(context, translator), host),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.openSettings)),
        ],
      ),
    );
    if ((open ?? false) && context.mounted) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => SettingsScreen(
            initial: translator.kind == PluginKind.ocr ? SettingsSection.ocr : SettingsSection.translator,
          ),
        ),
      );
    }
  }

  @override
  Future<HandEditedChoice> confirmHandEdited(int count) async {
    if (!context.mounted) return HandEditedChoice.cancel;
    final l = context.l10n;
    final choice = await showDialog<HandEditedChoice>(
      context: context,
      builder: (c) => AlertDialog(
        icon: const Icon(Icons.edit_note),
        title: Text(l.handEditedTitle),
        content: SizedBox(width: 460, child: Text(l.handEditedBody('$count'))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, HandEditedChoice.cancel), child: Text(l.cancel)),
          OutlinedButton(
            onPressed: () => Navigator.pop(c, HandEditedChoice.translate),
            child: Text(l.handEditedTranslate),
          ),
          FilledButton(onPressed: () => Navigator.pop(c, HandEditedChoice.skip), child: Text(l.handEditedSkip)),
        ],
      ),
    );
    return choice ?? HandEditedChoice.cancel;
  }

  @override
  Future<({EmptyFrames choice, bool remember})?> confirmEmptyFrames(int count) async {
    if (!context.mounted) return null;
    final l = context.l10n;
    var remember = false;
    final choice = await showDialog<EmptyFrames>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setState) => AlertDialog(
          icon: const Icon(Icons.crop_free),
          title: Text(l.emptyFramesTitle(count)),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.emptyFramesBody),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  value: remember,
                  onChanged: (v) => setState(() => remember = v ?? false),
                  title: Text(l.emptyFramesRemember),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
            OutlinedButton(onPressed: () => Navigator.pop(c, EmptyFrames.skip), child: Text(l.emptyFramesSkip)),
            FilledButton(onPressed: () => Navigator.pop(c, EmptyFrames.read), child: Text(l.emptyFramesRead)),
          ],
        ),
      ),
    );
    return choice == null ? null : (choice: choice, remember: remember);
  }

  @override
  void showError(Object error) {
    if (!context.mounted) return;
    final l = context.l10n;
    final text = switch (error) {
      ModelDownloadException(network: true) => l.downloadNetworkFailed,
      ModelDownloadException(:final message) => l.downloadFailed(message),
      ChatNoFramesException() => l.chatNoFrames,
      _ => l.runFailed(reasonLabel(l, skipReasonFor(error))),
    };
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text), showCloseIcon: true, duration: const Duration(seconds: 10)));
  }
}

/// The average time of each stage on [pages] pages, by the names of the step
/// buttons: «Найти текст 1,2 с · Распознать 15 с · … · всего 22 с».
String stageTimesLine(BuildContext context, Map<String, int> stageMs, int pages) {
  final l = context.l10n;
  final names = {
    '01_detect': l.stepDetect,
    '02_ocr': l.stepRecognize,
    '03_translate': l.stepTranslate,
    '04_mask': l.stepMask,
    '05_inpaint': l.stepClean,
    '06_render': l.stageRender,
  };
  final each = [
    for (final e in names.entries)
      if (stageMs[e.key] case final ms?) keepTogether('${e.value} ${formatStepTime(context, ms ~/ pages)}'),
  ];
  final total = stageMs.values.fold(0, (a, b) => a + b) ~/ pages;
  return '${each.join(' · ')} · ${keepTogether(l.reportTotalPerPage(formatStepTime(context, total)))}';
}

Future<void> showBatchReport(BuildContext context, BatchReport report) =>
    showDialog<void>(context: context, builder: (c) => _ReportDialog(report));

class _ReportDialog extends ConsumerWidget {
  const _ReportDialog(this.report);

  final BatchReport report;

  /// The other OpenRouter keys to go on with, when the run stopped on money
  /// or on the key and OpenRouter translates or reads.
  static List<String> _otherKeys(WidgetRef ref, SkipReason reason) {
    if (reason is! TranslationFailedReason ||
        !const {TranslationErrorKind.credits, TranslationErrorKind.auth}.contains(reason.kind)) {
      return const [];
    }
    final s = ref.read(settingsProvider);
    if (s.translator != 'openrouter' && s.ocr != 'openrouter_ocr') return const [];
    final keys = s.keysForOwnServer(AppSettings.openRouterKeysId);
    return [
      for (final slot in keys.slots)
        if (slot != keys.activeId) slot,
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    return AlertDialog(
      title: Text(l.reportTitle),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l.reportSummary('${report.done}', '${report.total}', formatDuration(report.duration))),
            if (report.done > 0 && report.stageMs.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(l.reportStepTimes, style: theme.textTheme.titleSmall),
              const SizedBox(height: 2),
              Text(stageTimesLine(context, report.stageMs, report.done)),
            ],
            if (report.stoppedBy case final reason?)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(l.reportStopped(reasonLabel(l, reason)), style: TextStyle(color: theme.colorScheme.error)),
                    // Money or the key of OpenRouter ran out: another of its keys, and on.
                    for (final slot in _otherKeys(ref, reason))
                      TextButton.icon(
                        key: ValueKey('switch-key/$slot'),
                        onPressed: () async {
                          final settings = ref.read(settingsProvider.notifier);
                          final batch = ref.read(batchProvider.notifier);
                          final navigator = Navigator.of(context);
                          navigator.pop();
                          await settings.change(
                            (s) => s.setOwnServerKeys(
                              AppSettings.openRouterKeysId,
                              s.keysForOwnServer(AppSettings.openRouterKeysId).select(slot),
                            ),
                          );
                          if (navigator.mounted) await batch.run(DialogBatchUi(navigator.context));
                        },
                        icon: const Icon(Icons.key_outlined),
                        label: Text(
                          l.switchKeyContinue(
                            keySlotLabel(
                              context,
                              ref.read(settingsProvider).keysForOwnServer(AppSettings.openRouterKeysId),
                              slot,
                            ),
                          ),
                        ),
                      ),
                    if (fixedInSettings(reason))
                      TextButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => const SettingsScreen(initial: SettingsSection.translator),
                            ),
                          );
                        },
                        icon: const Icon(Icons.settings_outlined),
                        label: Text(l.openSettings),
                      ),
                  ],
                ),
              )
            else if (report.cancelled)
              Text(l.reportCancelled, style: TextStyle(color: theme.colorScheme.error)),
            // The owner, 2026-12-09: the model's thinking, paid like the answer.
            if (report.thinkingTokens > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Icon(Icons.psychology_alt_outlined, color: theme.colorScheme.error),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l.reportThinking('${report.thinkingTokens}', '${report.answerTokens}'),
                        style: TextStyle(color: theme.colorScheme.error),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.pop(context);
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SettingsScreen(initial: SettingsSection.translator),
                          ),
                        );
                      },
                      child: Text(l.openSettings),
                    ),
                  ],
                ),
              ),
            for (final dir in report.exportDirs)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(child: Text(l.reportExported(dir))),
                    TextButton(onPressed: () => showInExplorer(dir), child: Text(l.showInFolder)),
                  ],
                ),
              ),
            for (final (title, pages, icon) in [
              (l.reportUntranslated, report.untranslated, Icons.translate),
              (l.reportUnread, report.unread, Icons.text_fields),
            ])
              if (pages.isNotEmpty) ...[
                const SizedBox(height: 12),
                Text(title, style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                for (final (id, name, count) in pages)
                  ListTile(
                    dense: true,
                    leading: Icon(icon, color: theme.colorScheme.tertiary),
                    title: Text(name),
                    subtitle: Text(l.reportUntranslatedCount(count)),
                    trailing: IconButton(
                      tooltip: l.goToPage,
                      icon: const Icon(Icons.arrow_forward),
                      onPressed: () {
                        final pages = ref.read(workspaceProvider).pages;
                        final i = pages.indexWhere((p) => p.id == id);
                        if (i >= 0) ref.read(workspaceProvider.notifier).select(i);
                        Navigator.pop(context);
                      },
                    ),
                  ),
              ],
            const SizedBox(height: 12),
            if (report.skipped.isEmpty)
              Text(l.reportNoSkipped)
            else ...[
              Text(l.reportSkipped, style: theme.textTheme.titleSmall),
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    for (final s in report.skipped)
                      ListTile(
                        dense: true,
                        leading: Icon(Icons.warning_amber, color: theme.colorScheme.error),
                        title: Text(s.name),
                        subtitle: Text(reasonLabel(l, s.reason)),
                        trailing: IconButton(
                          tooltip: l.goToPage,
                          icon: const Icon(Icons.arrow_forward),
                          onPressed: () {
                            final pages = ref.read(workspaceProvider).pages;
                            final i = pages.indexWhere((p) => p.id == s.pageId);
                            if (i >= 0) ref.read(workspaceProvider.notifier).select(i);
                            Navigator.pop(context);
                          },
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (report.untranslated.isNotEmpty)
          TextButton(
            onPressed: () {
              final ws = ref.read(workspaceProvider);
              final index = ws.pages.indexWhere((page) => page.id == report.untranslated.first.$1);
              if (index >= 0) ref.read(workspaceProvider.notifier).select(index);
              ref.read(translationReviewProvider.notifier).open();
              Navigator.pop(context);
            },
            child: Text(l.translationReview),
          ),
        FilledButton(onPressed: () => Navigator.pop(context), child: Text(l.close)),
      ],
    );
  }
}

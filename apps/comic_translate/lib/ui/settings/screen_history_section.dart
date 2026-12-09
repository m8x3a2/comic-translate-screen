/// Settings → Screen → History: what the Screen Translator read and
/// translated, newest first, with search, copy and clear (the owner's wish of
/// 2026-11-20).
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import '../../l10n/app_localizations.dart';
import '../../screen/screen_history.dart';
import '../../state/work_log.dart';
import '../common/work_log_view.dart';
import 'history_section.dart';
import '../../screen/screen_mode.dart' show screenDetailsText, screenPipelineProvider;
import '../common/plugin_strings.dart' show pluginName;
import '../../state/app_state.dart';
import '../shell_full/main_screen.dart' show showInExplorer;

class ScreenHistorySection extends ConsumerStatefulWidget {
  const ScreenHistorySection({super.key});

  @override
  ConsumerState<ScreenHistorySection> createState() => _ScreenHistorySectionState();
}

class _ScreenHistorySectionState extends ConsumerState<ScreenHistorySection> {
  late final _history = ScreenHistory(ref.read(servicesProvider).paths.screenHistoryFile);
  List<ScreenHistoryEntry>? _entries;
  var _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  File get _lastEmpty => File(p.join(ref.read(servicesProvider).paths.logs.path, 'screen_last_empty.png'));

  Future<void> _load() async {
    final all = await _history.read();
    if (mounted) setState(() => _entries = all.reversed.toList());
  }

  Future<void> _clear() async {
    final l = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(l.screenHistoryClearAsk),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
          ),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.screenHistoryClear)),
        ],
      ),
    );
    if (ok != true) return;
    // The picture of the last frame that showed nothing goes too.
    await _history.clear(
      alsoFiles: [File(p.join(ref.read(servicesProvider).paths.logs.path, 'screen_last_empty.png'))],
    );
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final keep = ref.watch(settingsProvider.select((s) => s.screenTool.history));
    final keepErrors = ref.watch(settingsProvider.select((s) => s.screenTool.historyErrors));
    final q = _query.trim().toLowerCase();
    final entries = [
      for (final e in _entries ?? const <ScreenHistoryEntry>[])
        if (q.isEmpty ||
            e.text.toLowerCase().contains(q) ||
            e.translation.toLowerCase().contains(q) ||
            e.error.toLowerCase().contains(q))
          e,
    ];
    final when = DateFormat('dd.MM HH:mm');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The requests to models: one history for the comics and the screen
        // (Settings → History on the comics' side shows the same).
        const RequestHistoryGroup(),
        Text(l.historyScreenTitle, style: theme.textTheme.titleMedium),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.screenHistoryKeep),
          subtitle: Text(l.screenHistoryKeepHelp),
          value: keep,
          onChanged: (v) =>
              ref.read(settingsProvider.notifier).change((s) => s.screenTool = s.screenTool.copyWith(history: v)),
        ),
        SwitchListTile(
          key: const ValueKey('screen-history-errors'),
          contentPadding: EdgeInsets.zero,
          title: Text(l.screenHistoryErrors),
          subtitle: Text(l.screenHistoryErrorsHelp),
          value: keepErrors,
          onChanged: keep
              ? (v) => ref
                    .read(settingsProvider.notifier)
                    .change((s) => s.screenTool = s.screenTool.copyWith(historyErrors: v))
              : null,
        ),
        Row(
          children: [
            Expanded(
              child: TextField(
                decoration: InputDecoration(prefixIcon: const Icon(Icons.search), hintText: l.screenHistorySearch),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              tooltip: MaterialLocalizations.of(context).refreshIndicatorSemanticLabel,
              onPressed: _load,
              icon: const Icon(Icons.refresh),
            ),
            TextButton.icon(
              onPressed: (_entries?.isEmpty ?? true) && !_lastEmpty.existsSync() ? null : _clear,
              icon: const Icon(Icons.delete_outline),
              label: Text(l.screenHistoryClear),
            ),
          ],
        ),
        const SizedBox(height: 8),
        // What the last reading used (names and counts, no text): with
        // "Auto" each block may be read by another model.
        if (ref.read(screenPipelineProvider).lastDetails case final d?)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.fact_check_outlined),
            title: Text(l.screenLastReading),
            subtitle: SelectableText(
              screenDetailsText(
                l,
                d,
                (id) => ref.read(servicesProvider).registry.contains(id)
                    ? pluginName(context, ref.read(servicesProvider).registry.info(id))
                    : id,
              ),
            ),
          ),
        // How the last reading went, step by step (requests, answers).
        Consumer(
          builder: (context, ref, _) {
            final lines = ref.watch(screenReadingLogProvider).value ?? const [];
            if (lines.isEmpty) return const SizedBox.shrink();
            return ExpansionTile(
              key: const ValueKey('work/screen'),
              tilePadding: EdgeInsets.zero,
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text(l.workScreenTitle),
              childrenPadding: const EdgeInsets.only(bottom: 8),
              children: [WorkLines(lines: lines, follow: false, shrinkWrap: true)],
            );
          },
        ),
        // What the Screen Translator saw when it could show nothing.
        Builder(
          builder: (context) {
            final file = File(p.join(ref.read(servicesProvider).paths.logs.path, 'screen_last_empty.png'));
            if (!file.existsSync()) return const SizedBox.shrink();
            return ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.image_search_outlined),
              title: Text(l.screenLastEmpty),
              subtitle: Text(l.screenLastEmptyHelp),
              trailing: TextButton(onPressed: () => showInExplorer(file.path), child: Text(l.showInFolder)),
            );
          },
        ),
        if (_entries != null && entries.isEmpty) Text(l.screenHistoryEmpty, style: theme.textTheme.bodySmall),
        for (final e in entries.take(300))
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(when.format(e.time), style: theme.textTheme.labelSmall),
                        if (e.text.isNotEmpty)
                          SelectableText(e.text, style: theme.textTheme.bodySmall?.copyWith(color: theme.hintColor)),
                        if (e.translation.isNotEmpty) SelectableText(e.translation),
                        if (e.error.isNotEmpty)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.error_outline, size: 16, color: theme.colorScheme.error),
                              const SizedBox(width: 4),
                              Expanded(
                                child: SelectableText(e.error, style: TextStyle(color: theme.colorScheme.error)),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: l.screenHistoryCopy,
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(
                          text: [
                            if (e.text.isNotEmpty) e.text,
                            if (e.translation.isNotEmpty) e.translation,
                            if (e.error.isNotEmpty) e.error,
                          ].join('\n'),
                        ),
                      );
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.screenHistoryCopied)));
                      }
                    },
                    icon: const Icon(Icons.copy, size: 18),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

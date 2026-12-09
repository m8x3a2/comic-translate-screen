/// Settings → History (the owner's idea of 2026-12-09): everything the
/// program keeps about what it did, in one place, to grow later. For now:
/// the requests to translators and models over the network (shared by the
/// comics and the Screen Translator) with the pictures sent, and the way to
/// what the Screen Translator read.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import '../common/labels.dart';
import '../common/translator_history_dialog.dart';
import 'settings_controls.dart';
import 'settings_section.dart';

/// The History section of the comics' side.
class HistorySection extends StatelessWidget {
  const HistorySection({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const RequestHistoryGroup(),
        SettingsGroup(
          title: l.historyScreenTitle,
          children: [
            Text(l.historyScreenHelp, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => SettingsJump.to(context, SettingsSection.screenHistory, l.screenHistoryKeep),
                icon: const Icon(Icons.screenshot_monitor_outlined),
                label: Text(l.historyScreenOpen),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// The requests to translators and models: how many, the pictures kept,
/// open, clear, and whether to keep the pictures. Shown on both sides (the
/// Screen Translator's history too: one history for both).
class RequestHistoryGroup extends ConsumerStatefulWidget {
  const RequestHistoryGroup({super.key});

  @override
  ConsumerState<RequestHistoryGroup> createState() => _RequestHistoryGroupState();
}

class _RequestHistoryGroupState extends ConsumerState<RequestHistoryGroup> {
  int? _count;
  (int, int)? _pictures;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final history = ref.read(servicesProvider).history;
    final entries = await history.read();
    var files = 0, bytes = 0;
    final dir = history.picturesDir;
    if (dir.existsSync()) {
      await for (final f in dir.list()) {
        if (f is! File) continue;
        files++;
        bytes += await f.length();
      }
    }
    if (mounted) {
      setState(() {
        _count = entries.length;
        _pictures = (files, bytes);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final keep = ref.watch(settingsProvider.select((s) => s.keepSentPictures));
    final count = _count;
    final pictures = _pictures;
    return SettingsGroup(
      title: l.historyRequestsTitle,
      children: [
        Text(l.historyHelp('${TranslatorHistory.keep}'), style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        if (count != null) Text(l.historyRequestsCount('$count'), style: theme.textTheme.bodyMedium),
        if (pictures != null && pictures.$1 > 0)
          Text(l.historyPicturesKept('${pictures.$1}', formatBytes(pictures.$2)), style: theme.textTheme.bodyMedium),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              key: const ValueKey('history-open'),
              onPressed: () async {
                await showTranslatorHistory(context);
                await _load();
              },
              icon: const Icon(Icons.history),
              label: Text(l.historyOpen),
            ),
            TextButton.icon(
              key: const ValueKey('history-clear'),
              onPressed: (count ?? 0) == 0 && (pictures?.$1 ?? 0) == 0
                  ? null
                  : () async {
                      if (await clearTranslatorHistory(context, ref)) await _load();
                    },
              icon: const Icon(Icons.delete_sweep_outlined),
              label: Text(l.historyClear),
            ),
          ],
        ),
        // The owner's idea of 2026-12-09: which part of the picture the
        // model got, to see why a translation went wrong.
        settingsSwitch(
          l.keepSentPictures,
          keep,
          (v) => changeSettings(ref, (s) => s.keepSentPictures = v),
          help: l.keepSentPicturesHelp,
          info: l.keepSentPicturesInfo,
        ),
      ],
    );
  }
}

/// The way from another section (Translator, Recognition, Screen) to the
/// requests in History.
class RequestHistoryLink extends StatelessWidget {
  const RequestHistoryLink({super.key, this.screen = false});

  /// From the Screen Translator's side: its History section.
  final bool screen;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Align(
      alignment: Alignment.centerLeft,
      child: Tooltip(
        message: l.historyLinkHelp,
        child: OutlinedButton.icon(
          key: const ValueKey('history-link'),
          onPressed: () =>
              SettingsJump.to(context, screen ? SettingsSection.screenHistory : SettingsSection.history, l.historyOpen),
          icon: const Icon(Icons.history),
          label: Text(l.historyOpen),
        ),
      ),
    );
  }
}

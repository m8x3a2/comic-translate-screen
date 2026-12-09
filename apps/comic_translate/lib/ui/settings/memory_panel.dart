// Memory in Settings → Models: what the current settings need against the
// device, with what may happen when it is short and the criteria; on demand
// the memory now (refreshed every 5 s, a cheap system call); "Unload models".

import 'dart:async';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import '../../state/memory_need.dart';
import '../../state/worker_pool.dart';
import '../common/info_hint.dart';
import '../common/labels.dart';
import '../common/memory_button.dart';
import '../../l10n/app_localizations.dart';
import 'memory_details.dart';
import 'settings_controls.dart';

/// The colour of [fit]: none when it fits, amber when tight, red when short.
Color? memoryFitColor(MemoryFit fit, ThemeData theme) => switch (fit) {
  MemoryFit.ok => null,
  MemoryFit.tight => Colors.amber.shade800,
  MemoryFit.short => theme.colorScheme.error,
};

String _idleLabel(AppLocalizations l, int minutes, bool isDefault) {
  final choice = minutes == 0 ? l.idleUnloadNever : l.idleUnloadMinutes(minutes);
  return isDefault ? l.idleUnloadDefault(choice) : choice;
}

class MemoryPanel extends ConsumerStatefulWidget {
  const MemoryPanel({super.key, this.live = false});

  /// In the memory window of the top bar: the memory now is shown above it
  /// already, so here only the need, "Unload models" and the criteria.
  final bool live;

  @override
  ConsumerState<MemoryPanel> createState() => _MemoryPanelState();
}

class _MemoryPanelState extends ConsumerState<MemoryPanel> {
  Timer? _live;
  SystemMemory? _have = SystemMemory.read();
  int _appMb = ProcessInfo.currentRss >> 20;

  @override
  void dispose() {
    _live?.cancel();
    super.dispose();
  }

  void _toggleLive() {
    if (_live != null) {
      _live!.cancel();
      setState(() => _live = null);
      return;
    }
    _read();
    _live = Timer.periodic(const Duration(seconds: 5), (_) => _read());
  }

  void _read() {
    if (!mounted) return;
    setState(() {
      _have = SystemMemory.read();
      _appMb = ProcessInfo.currentRss >> 20;
    });
  }

  Future<void> _unload() async {
    final l = context.l10n;
    final done = await ref.read(workerPoolProvider).unload();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(done ? l.memoryUnloaded : l.memoryUnloadBusy), showCloseIcon: true));
    // The memory goes back to the system a moment later.
    Timer(const Duration(seconds: 1), () {
      _read();
      if (mounted) ref.read(memoryWatchProvider.notifier).now();
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final settings = ref.watch(settingsProvider);
    final have = _have;
    final registry = ref.read(servicesProvider).registry;
    final estimate = settingsMemoryMb(registry, settings);
    // What the last run with these very models took, when there was one.
    final learned = learnedMemoryMb(registry, settings);
    final need = learned ?? estimate;
    final fit = have == null
        ? MemoryFit.ok
        : memoryFit(need, have.freeMb, have.totalMb, pageableMb: settingsPageableMb(registry, settings));
    final color = memoryFitColor(fit, theme);
    final loaded = ref.read(workerPoolProvider).isRunning;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (have != null) Text(l.memoryHave(formatMb(have.totalMb), formatMb(have.freeMb)), style: small),
        titleWithInfo(
          learned != null
              ? l.memoryNeedLearned(formatMb(learned), formatMb(estimate))
              : settings.unloadBetweenSteps
              ? l.memoryNeedStepwise(formatMb(need))
              : l.memoryNeed(formatMb(need)),
          l.memoryInfo,
          style: small?.copyWith(color: color, fontWeight: color == null ? null : FontWeight.w600),
        ),
        if (fit != MemoryFit.ok)
          Container(
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              border: Border.all(color: color!),
              borderRadius: BorderRadius.circular(6),
            ),
            // A phone's own words (it said "Windows" there, 2026-12-07).
            child: Text(
              Platform.isAndroid
                  ? (fit == MemoryFit.tight ? l.memoryTightPhone : l.memoryShortPhone)
                  : (fit == MemoryFit.tight ? l.memoryTight : l.memoryShort),
              style: small,
            ),
          ),
        if (_live != null && have != null && !widget.live)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              l.memoryNow(formatMb(_appMb), formatMb(have.totalMb - have.freeMb), formatMb(have.totalMb)) +
                  (loaded ? ' ${l.memoryModelsLoaded}' : ''),
              style: small?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (!widget.live)
              TextButton.icon(
                onPressed: _toggleLive,
                icon: Icon(_live == null ? Icons.memory : Icons.stop_circle_outlined, size: 18),
                label: Text(_live == null ? l.memoryShowNow : l.memoryHideNow),
              ),
            TextButton.icon(
              onPressed: _unload,
              icon: const Icon(Icons.eject_outlined, size: 18),
              label: Text(l.memoryUnload),
            ),
            InfoHint(l.memoryUnloadInfo),
            // The graph over a span one picks, with what happened (2026-12-08).
            TextButton.icon(
              key: const ValueKey('memory-details'),
              onPressed: () => openMemoryDetails(context),
              icon: const Icon(Icons.query_stats, size: 18),
              label: Text(l.memoryDetailsOpen),
            ),
          ],
        ),
        Text(l.memoryCriteria, style: small?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        // For devices with little memory (the owner, 2026-12-07); off by default.
        SwitchListTile(
          key: const ValueKey('unload-between-steps'),
          contentPadding: EdgeInsets.zero,
          title: titleWithInfo(l.unloadBetweenSteps, l.unloadBetweenStepsInfo),
          subtitle: Text(l.unloadBetweenStepsHelp, style: small),
          value: settings.unloadBetweenSteps,
          onChanged: (v) async {
            await ref.read(settingsProvider.notifier).change((s) => s.unloadBetweenSteps = v);
            // The worker running keeps its way of loading: it starts again.
            await ref.read(workerPoolProvider).unload();
          },
        ),
        // The owner, 2026-12-08: models released after a few minutes unused
        // (3 on a phone, 10 on a computer by default).
        const SizedBox(height: 8),
        SettingsDropdown<int>(
          key: const ValueKey('idle-unload'),
          label: l.idleUnload,
          value: settings.idleUnloadOn(phone: Platform.isAndroid),
          options: {
            for (final m in AppSettings.idleUnloadChoices)
              m: _idleLabel(l, m, m == AppSettings.defaultIdleUnloadMinutes(phone: Platform.isAndroid)),
          },
          help: l.idleUnloadHelp,
          info: l.idleUnloadInfo,
          onChanged: (v) async {
            await ref.read(settingsProvider.notifier).change((s) => s.idleUnloadMinutes = v);
            ref.read(workerPoolProvider).idleChanged();
          },
        ),
      ],
    );
  }
}

/// The memory (RAM) at hand on the top bar (the owner's wish of 2026-12-05):
/// the button shows how full the memory is now, its window the memory live
/// (the program's share, the whole device's, the last minutes as a line),
/// what the settings need and "Unload models", so one can stop in time
/// before the memory runs out or know which model is too big with the tabs
/// and programs that are open.
library;

import 'dart:async';
import 'dart:io';
import 'dart:math' as math;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';

import '../../state/memory_need.dart';
import '../settings/memory_panel.dart';
import 'labels.dart';

/// One reading of the memory: the device's used and total, the program's.
class MemorySample {
  MemorySample({required this.usedMb, required this.totalMb, required this.appMb, DateTime? at})
    : at = at ?? DateTime.now();

  final int usedMb;
  final int totalMb;
  final int appMb;

  /// When it was read.
  final DateTime at;

  double get used => totalMb <= 0 ? 0 : (usedMb / totalMb).clamp(0.0, 1.0);

  static MemorySample? read() {
    final have = SystemMemory.read();
    if (have == null) return null;
    return MemorySample(usedMb: have.totalMb - have.freeMb, totalMb: have.totalMb, appMb: ProcessInfo.currentRss >> 20);
  }
}

/// The readings of the last hours, shared by the button, its window and
/// "Memory in detail" (a cheap system call every 5 s while the program runs;
/// a day of readings is about a megabyte).
class MemoryWatch extends Notifier<List<MemorySample>> {
  static const every = Duration(seconds: 5);

  /// The small graph: the last 5 minutes.
  static const keep = 60;

  /// Kept for "Memory in detail": 24 hours.
  static const keepAll = 24 * 60 * 60 ~/ 5;

  Timer? _timer;

  @override
  List<MemorySample> build() {
    _timer = Timer.periodic(every, (_) => _take());
    ref.onDispose(() => _timer?.cancel());
    final first = MemorySample.read();
    return [?first];
  }

  void _take() {
    final s = MemorySample.read();
    if (s == null) return;
    final next = [...state, s];
    state = next.length > keepAll ? next.sublist(next.length - keepAll) : next;
  }

  /// A reading now (after unloading the models, say).
  void now() => _take();
}

final memoryWatchProvider = NotifierProvider<MemoryWatch, List<MemorySample>>(MemoryWatch.new);

/// What happened, for the marks on "Memory in detail": a model loaded or
/// unloaded, a run started or ended.
class MemoryMark {
  const MemoryMark(this.at, this.kind, [this.detail = '']);

  final DateTime at;

  /// `loaded`, `unloaded`, `pressure`, `run_start`, `run_end`.
  final String kind;

  /// The model or plugin, for `loaded`.
  final String detail;
}

/// The marks of the last day, from the app's live log.
class MemoryMarks extends Notifier<List<MemoryMark>> {
  static const keep = 2000;

  @override
  List<MemoryMark> build() {
    final live = ref.read(servicesProvider).live;
    var seen = live.events.lastOrNull;
    final sub = live.changes.listen((_) {
      final events = live.events;
      final from = seen == null ? 0 : events.lastIndexWhere((e) => identical(e, seen)) + 1;
      seen = events.lastOrNull;
      final add = [for (final e in events.skip(from)) ?_markOf(e)];
      if (add.isEmpty) return;
      final next = [...state, ...add];
      state = next.length > keep ? next.sublist(next.length - keep) : next;
    });
    ref.onDispose(sub.cancel);
    return const [];
  }

  static MemoryMark? _markOf(LogEvent e) {
    final at = e.ts.toLocal();
    return switch (e.event) {
      'plugin_loaded' => MemoryMark(at, 'loaded', '${e.data['plugin'] ?? ''}'),
      'models_unloaded_step' || 'models_unloaded' => MemoryMark(at, 'unloaded'),
      'memory_pressure' => MemoryMark(at, 'pressure'),
      'batch_start' => MemoryMark(at, 'run_start'),
      'batch_end' => MemoryMark(at, 'run_end'),
      _ => null,
    };
  }
}

final memoryMarksProvider = NotifierProvider<MemoryMarks, List<MemoryMark>>(MemoryMarks.new);

/// How full: [MemoryFit.short] above 90 %, [MemoryFit.tight] above 75 %.
MemoryFit memoryFullness(double used) => used > 0.9
    ? MemoryFit.short
    : used > 0.75
    ? MemoryFit.tight
    : MemoryFit.ok;

class MemoryButton extends ConsumerWidget {
  const MemoryButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final samples = ref.watch(memoryWatchProvider);
    final last = samples.isEmpty ? null : samples.last;
    final color = last == null ? null : memoryFitColor(memoryFullness(last.used), theme);
    return IconButton(
      tooltip: last == null
          ? l.memoryButton
          : '${l.memoryButton}\n${l.memoryNow(formatMb(last.appMb), formatMb(last.usedMb), formatMb(last.totalMb))}',
      onPressed: () => showMemoryWindow(context),
      icon: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          Icon(Icons.memory, color: color),
          if (last != null)
            Positioned(
              bottom: 0,
              left: 2,
              right: 2,
              child: LinearProgressIndicator(
                value: last.used,
                minHeight: 3,
                color: color ?? theme.colorScheme.primary,
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
        ],
      ),
    );
  }
}

Future<void> showMemoryWindow(BuildContext context) => showDialog<void>(
  context: context,
  builder: (context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.memoryButton),
      content: const SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [_MemoryLive(), SizedBox(height: 12), MemoryPanel(live: true)],
          ),
        ),
      ),
      actions: [TextButton(onPressed: () => Navigator.pop(context), child: Text(l.close))],
    );
  },
);

/// The memory now and the last minutes as a line.
class _MemoryLive extends ConsumerWidget {
  const _MemoryLive();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final samples = ref.watch(memoryWatchProvider);
    if (samples.isEmpty) return Text(l.memoryUnknown);
    final last = samples.last;
    final color = memoryFitColor(memoryFullness(last.used), theme) ?? theme.colorScheme.primary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.memoryNow(formatMb(last.appMb), formatMb(last.usedMb), formatMb(last.totalMb)),
          style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 14,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: theme.colorScheme.surfaceContainerHighest),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: last.used,
                  child: ColoredBox(color: color.withValues(alpha: 0.55)),
                ),
                // The program's own share at the start of the bar.
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: last.totalMb <= 0 ? 0 : (last.appMb / last.totalMb).clamp(0.0, 1.0),
                  child: ColoredBox(color: color),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 70,
          width: double.infinity,
          child: CustomPaint(
            painter: _MemoryLine(
              samples.length > MemoryWatch.keep ? samples.sublist(samples.length - MemoryWatch.keep) : samples,
              top: theme.colorScheme.error,
              used: color,
              app: theme.colorScheme.tertiary,
              grid: theme.colorScheme.outlineVariant,
            ),
          ),
        ),
        Text(
          l.memoryLineHelp('${(MemoryWatch.every * MemoryWatch.keep).inMinutes}'),
          style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}

class _MemoryLine extends CustomPainter {
  _MemoryLine(this.samples, {required this.used, required this.app, required this.grid, required this.top});

  final List<MemorySample> samples;

  /// The line of all the memory, at the top.
  final Color top;
  final Color used;
  final Color app;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final lines = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final f in const [0.5, 1.0]) {
      canvas.drawLine(Offset(0, size.height * f), Offset(size.width, size.height * f), lines);
    }
    // The top: all the memory of the device (the owner's wish, 2026-12-08).
    canvas.drawLine(
      Offset.zero,
      Offset(size.width, 0),
      Paint()
        ..color = top
        ..strokeWidth = 1.5,
    );
    if (samples.length < 2) return;
    final step = size.width / (MemoryWatch.keep - 1);
    final start = size.width - step * (samples.length - 1);
    Path path(double Function(MemorySample) of) {
      final p = Path();
      for (final (i, s) in samples.indexed) {
        final o = Offset(start + step * i, size.height * (1 - of(s).clamp(0.0, 1.0)));
        i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      return p;
    }

    canvas.drawPath(
      path((s) => s.used),
      Paint()
        ..color = used
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    canvas.drawPath(
      path((s) => s.totalMb <= 0 ? 0 : s.appMb / math.max(1, s.totalMb)),
      Paint()
        ..color = app
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  @override
  bool shouldRepaint(_MemoryLine old) => !identical(old.samples, samples) || old.used != used;
}

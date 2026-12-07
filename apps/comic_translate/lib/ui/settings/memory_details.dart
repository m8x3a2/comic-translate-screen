/// "Memory in detail" (the owner's wish, 2026-12-08): the memory over a span
/// the user picks (a minute to a day, or minutes typed in), with what happened
/// marked on it (a model loaded or unloaded, a run started or ended), the
/// values at a point under the finger or the mouse, the peak of the span,
/// what the memory is made of now, and a summary to copy into a report.
/// Reading the memory costs next to nothing (a system call every 5 s).
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../l10n/app_localizations.dart';
import '../../state/memory_need.dart';
import '../common/labels.dart';
import '../common/memory_button.dart';

Future<void> openMemoryDetails(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MemoryDetailsScreen()));

/// The spans offered (minutes).
const memorySpans = [1, 5, 15, 60, 360, 1440];

/// What the memory of this device is made of now (where the system tells):
/// files held in memory (models of llama.cpp among them) and the swap
/// (on a phone the compressed memory, zram).
class MemoryParts {
  const MemoryParts({this.cachedMb, this.swapUsedMb, this.swapTotalMb});

  final int? cachedMb;
  final int? swapUsedMb;
  final int? swapTotalMb;

  static MemoryParts read() {
    if (!(Platform.isAndroid || Platform.isLinux)) return const MemoryParts();
    try {
      final v = <String, int>{};
      for (final line in File('/proc/meminfo').readAsLinesSync()) {
        final m = RegExp(r'^(\w+):\s+(\d+) kB').firstMatch(line);
        if (m != null) v[m[1]!] = int.parse(m[2]!) >> 10;
      }
      final total = v['SwapTotal'], free = v['SwapFree'];
      return MemoryParts(
        cachedMb: v['Cached'],
        swapTotalMb: total,
        swapUsedMb: total == null || free == null ? null : total - free,
      );
    } on Object {
      return const MemoryParts();
    }
  }
}

/// The samples of the last [minutes].
List<MemorySample> memoryInSpan(List<MemorySample> all, int minutes, {DateTime? now}) {
  final from = (now ?? DateTime.now()).subtract(Duration(minutes: minutes));
  return [
    for (final s in all)
      if (!s.at.isBefore(from)) s,
  ];
}

/// The peak of [samples]: the most the device and the program took, and when.
({MemorySample device, MemorySample app})? memoryPeak(List<MemorySample> samples) {
  if (samples.isEmpty) return null;
  var device = samples.first, app = samples.first;
  for (final s in samples) {
    if (s.usedMb > device.usedMb) device = s;
    if (s.appMb > app.appMb) app = s;
  }
  return (device: device, app: app);
}

class MemoryDetailsScreen extends ConsumerStatefulWidget {
  const MemoryDetailsScreen({super.key});

  @override
  ConsumerState<MemoryDetailsScreen> createState() => _MemoryDetailsScreenState();
}

class _MemoryDetailsScreenState extends ConsumerState<MemoryDetailsScreen> {
  int _minutes = 15;
  final _own = TextEditingController();

  /// The point under the finger or the mouse (0..1 across the graph).
  double? _at;

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  String _markLabel(AppLocalizations l, MemoryMark m) => switch (m.kind) {
    'loaded' => l.memoryMarkLoaded(m.detail),
    'unloaded' => l.memoryMarkUnloaded,
    'pressure' => l.memoryMarkPressure,
    'run_start' => l.memoryMarkRunStart,
    _ => l.memoryMarkRunEnd,
  };

  String _summary(AppLocalizations l, List<MemorySample> span, List<MemoryMark> marks) {
    final time = DateFormat.Hms();
    final peak = memoryPeak(span);
    final last = span.lastOrNull;
    return [
      l.memorySummaryHead(_minutes),
      if (last != null) l.memoryNow(formatMb(last.appMb), formatMb(last.usedMb), formatMb(last.totalMb)),
      if (peak != null) ...[
        l.memoryPeakDevice(formatMb(peak.device.usedMb), time.format(peak.device.at)),
        l.memoryPeakApp(formatMb(peak.app.appMb), time.format(peak.app.at)),
      ],
      for (final m in marks) '${time.format(m.at)} ${_markLabel(l, m)}',
    ].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final all = ref.watch(memoryWatchProvider);
    final now = all.lastOrNull?.at ?? DateTime.now();
    final span = memoryInSpan(all, _minutes, now: now);
    final from = now.subtract(Duration(minutes: _minutes));
    final marks = [
      for (final m in ref.watch(memoryMarksProvider))
        if (!m.at.isBefore(from)) m,
    ];
    final peak = memoryPeak(span);
    final parts = MemoryParts.read();
    final time = _minutes > 60 ? DateFormat.Hm() : DateFormat.Hms();
    final small = theme.textTheme.bodySmall;
    final point = _at == null || span.isEmpty ? null : span[((span.length - 1) * _at!).round()];
    return Scaffold(
      appBar: AppBar(
        title: Text(l.memoryDetails),
        actions: [
          IconButton(
            tooltip: l.memoryCopySummary,
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _summary(l, span, marks)));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.memorySummaryCopied)));
              }
            },
            icon: const Icon(Icons.copy_all_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final m in memorySpans)
                ChoiceChip(
                  label: Text(m < 60 ? l.memorySpanMinutes(m) : l.memorySpanHours(m ~/ 60)),
                  selected: _minutes == m,
                  onSelected: (_) => setState(() {
                    _minutes = m;
                    _at = null;
                  }),
                ),
              SizedBox(
                width: 150,
                child: TextField(
                  key: const ValueKey('memory-span-own'),
                  controller: _own,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: l.memorySpanOwn, isDense: true),
                  onSubmitted: (v) {
                    final n = int.tryParse(v.trim());
                    if (n != null && n > 0) {
                      setState(() {
                        _minutes = n.clamp(1, 1440);
                        _at = null;
                      });
                    }
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(l.memoryDetailsHelp, style: small),
          const SizedBox(height: 12),
          SizedBox(
            height: 280,
            child: LayoutBuilder(
              builder: (context, c) {
                void pick(Offset p) => setState(() => _at = (p.dx / c.maxWidth).clamp(0.0, 1.0));
                return MouseRegion(
                  onHover: (e) => pick(e.localPosition),
                  onExit: (_) => setState(() => _at = null),
                  child: GestureDetector(
                    onPanDown: (d) => pick(d.localPosition),
                    onPanUpdate: (d) => pick(d.localPosition),
                    child: CustomPaint(
                      size: Size(c.maxWidth, 280),
                      painter: _DetailPainter(
                        span,
                        marks,
                        from: from,
                        to: now,
                        at: _at,
                        device: theme.colorScheme.primary,
                        app: theme.colorScheme.tertiary,
                        top: theme.colorScheme.error,
                        grid: theme.colorScheme.outlineVariant,
                        text: theme.colorScheme.onSurfaceVariant,
                        mark: theme.colorScheme.secondary,
                        style: small ?? const TextStyle(fontSize: 11),
                        timeFormat: time,
                        markLabel: (m) => _markLabel(l, m),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Text(
            point == null
                ? l.memoryPointHint
                : l.memoryPoint(DateFormat.Hms().format(point.at), formatMb(point.usedMb), formatMb(point.appMb)),
            style: theme.textTheme.bodyMedium,
          ),
          const SizedBox(height: 4),
          Text(l.memoryLineHelp('$_minutes'), style: small),
          const Divider(height: 32),
          if (peak != null) ...[
            Text(l.memoryPeakTitle, style: theme.textTheme.titleSmall),
            Text(l.memoryPeakDevice(formatMb(peak.device.usedMb), DateFormat.Hms().format(peak.device.at))),
            Text(l.memoryPeakApp(formatMb(peak.app.appMb), DateFormat.Hms().format(peak.app.at))),
            const SizedBox(height: 16),
          ],
          Text(l.memoryPartsTitle, style: theme.textTheme.titleSmall),
          if (all.lastOrNull case final last?) ...[
            Text(l.memoryPartTotal(formatMb(last.totalMb))),
            Text(l.memoryPartUsed(formatMb(last.usedMb))),
            Text(l.memoryPartApp(formatMb(last.appMb))),
          ],
          if (parts.cachedMb case final mb?) Text(l.memoryPartCached(formatMb(mb))),
          if (parts.swapTotalMb case final total? when total > 0)
            Text(l.memoryPartSwap(formatMb(parts.swapUsedMb ?? 0), formatMb(total))),
          const SizedBox(height: 4),
          Text(l.memoryPartsHelp, style: small),
          if (marks.isNotEmpty) ...[
            const Divider(height: 32),
            Text(l.memoryMarksTitle, style: theme.textTheme.titleSmall),
            for (final m in marks.reversed.take(50))
              Text('${DateFormat.Hms().format(m.at)}  ${_markLabel(l, m)}', style: small),
          ],
        ],
      ),
    );
  }
}

class _DetailPainter extends CustomPainter {
  _DetailPainter(
    this.samples,
    this.marks, {
    required this.from,
    required this.to,
    required this.at,
    required this.device,
    required this.app,
    required this.top,
    required this.grid,
    required this.text,
    required this.mark,
    required this.style,
    required this.timeFormat,
    required this.markLabel,
  });

  final List<MemorySample> samples;
  final List<MemoryMark> marks;
  final DateTime from;
  final DateTime to;
  final double? at;
  final Color device, app, top, grid, text, mark;
  final TextStyle style;
  final DateFormat timeFormat;
  final String Function(MemoryMark) markLabel;

  static const _left = 48.0, _bottom = 20.0, _topPad = 14.0;

  void _label(Canvas c, String s, Offset o, {Color? color, bool right = false}) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: style.copyWith(color: color ?? text),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, right ? o - Offset(tp.width, 0) : o);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width - _left, h = size.height - _bottom - _topPad;
    if (w <= 0 || h <= 0) return;
    final totalMb = samples.isEmpty ? 0 : samples.last.totalMb;
    final span = to.difference(from).inMilliseconds.toDouble();
    double x(DateTime t) => _left + w * (t.difference(from).inMilliseconds / math.max(1, span)).clamp(0.0, 1.0);
    double y(double share) => _topPad + h * (1 - share.clamp(0.0, 1.0));
    final gridPaint = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (final f in const [0.25, 0.5, 0.75]) {
      canvas.drawLine(Offset(_left, y(f)), Offset(size.width, y(f)), gridPaint);
      if (totalMb > 0) _label(canvas, formatMb((totalMb * f).round()), Offset(_left - 4, y(f) - 7), right: true);
    }
    // The top: all the memory.
    canvas.drawLine(
      Offset(_left, y(1)),
      Offset(size.width, y(1)),
      Paint()
        ..color = top
        ..strokeWidth = 1.5,
    );
    if (totalMb > 0) _label(canvas, formatMb(totalMb), Offset(_left - 4, y(1) - 7), color: top, right: true);
    _label(canvas, timeFormat.format(from), Offset(_left, size.height - _bottom + 4));
    _label(canvas, timeFormat.format(to), Offset(size.width, size.height - _bottom + 4), right: true);
    // The marks: thin lines with a short label.
    final markPaint = Paint()
      ..color = mark.withValues(alpha: 0.7)
      ..strokeWidth = 1;
    var lastLabelX = -1e9;
    for (final m in marks) {
      final mx = x(m.at);
      canvas.drawLine(Offset(mx, _topPad), Offset(mx, size.height - _bottom), markPaint);
      if (mx - lastLabelX > 70) {
        _label(canvas, markLabel(m), Offset(mx + 2, 0), color: mark);
        lastLabelX = mx;
      }
    }
    if (samples.length >= 2 && totalMb > 0) {
      Path path(double Function(MemorySample) share) {
        final p = Path();
        for (final (i, s) in samples.indexed) {
          final o = Offset(x(s.at), y(share(s)));
          i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
        }
        return p;
      }

      canvas.drawPath(
        path((s) => s.used),
        Paint()
          ..color = device
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
      canvas.drawPath(
        path((s) => s.appMb / math.max(1, s.totalMb)),
        Paint()
          ..color = app
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    if (at case final a?) {
      final ax = _left + w * a;
      canvas.drawLine(
        Offset(ax, _topPad),
        Offset(ax, size.height - _bottom),
        Paint()
          ..color = text
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(_DetailPainter old) =>
      !identical(old.samples, samples) || old.at != at || old.from != from || !identical(old.marks, marks);
}

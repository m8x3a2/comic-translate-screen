/// "Progress" on the screen: the lines of `state/work_log.dart` in plain
/// words, each with the time since the first.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../state/steps.dart' show ManualStep;
import '../../state/work_log.dart';
import '../shell_full/page_viewer.dart' show stepLabel;
import 'fonts.dart' show megabytes;
import 'labels.dart';

String _seconds(AppLocalizations l, Object? ms) {
  final v = ms is num ? ms : 0;
  if (v >= 60000) return formatDuration(Duration(milliseconds: v.round()));
  final s = v / 1000;
  return l.workSeconds(s < 10 ? s.toStringAsFixed(1) : '${s.round()}');
}

String _host(Object? host) {
  final h = '${host ?? ''}';
  return Uri.tryParse(h)?.host.isNotEmpty ?? false ? Uri.parse(h).host : h;
}

/// The line in the user's words; null for one not told.
String? workLineText(AppLocalizations l, WorkLine w) {
  final d = w.data;
  String v(String k) => '${d[k] ?? ''}';
  switch (w.key) {
    case 'run_start':
      return l.workRunStart(v('pages'));
    case 'step_start':
      final step = ManualStep.values.where((s) => s.name == d['step']).firstOrNull;
      return l.workStepStart(step == null ? v('step') : stepLabel(l, step), v('pages'));
    case 'page':
      return l.workPage(v('n'), v('of'), v('name'));
    case 'stage':
      final label = stageLabel(l, d['stage'] as String?);
      return label.isEmpty ? null : label;
    case 'run_end':
      if (d['cancelled'] == true) return l.workRunStopped(_seconds(l, d['ms']));
      return l.workRunEnd(v('done'), v('skipped'), _seconds(l, d['ms']));
    case 'step_end':
      return d['ok'] == true ? l.workStepEnd : l.workStepFailed;
    case 'model_download_start':
      return l.workDownload(v('model'), megabytes((d['bytes'] as num?)?.round() ?? 0));
    case 'model_download_end':
      return l.workDownloaded(v('model'));
    case 'translate_request' || 'web_chat_request' when d['stage'] != 'ocr':
      final pictures = (d['pictures'] ?? d['images'] ?? (d['image'] == true ? 1 : 0)) as num;
      return pictures > 0
          ? l.workSentPictures(_host(d['host']), v('blocks'), '$pictures')
          : l.workSent(_host(d['host']), v('blocks'));
    case 'web_chat_request' || 'model_ocr_request':
      return l.workReadSent(_host(d['host']), v('blocks'));
    case 'translate_response' || 'model_ocr_response' || 'web_chat_done':
      return l.workAnswer(_seconds(l, d['ms']));
    case 'translate_retry':
      return l.workRetry(v('attempt'));
    case 'translate_resend' || 'web_chat_resend':
      return l.workResend;
    case 'web_chat_step':
      return switch (d['done']) {
        'attach' => l.workChatAttached,
        'type' => l.workChatTyped,
        _ => l.workChatSent,
      };
    case 'web_chat_wait':
      return switch (d['why']) {
        'upload' => l.workChatUpload,
        'no answer yet' => l.workChatWaiting,
        'the answer grows' => l.workChatGrows,
        'the answer may grow' => l.workChatMayGrow,
        _ => l.workChatWait(v('why')),
      };
    case 'web_chat_instruction_again':
      return l.workChatAgain;
    case 'web_window_visibility':
      return l.workChatShown;
    case 'page_failed':
      return l.workFailed(v('page'), v('error'));
    case 'screen_area_read':
      return l.workScreenRead(v('blocks'), _seconds(l, d['ms']));
    case 'screen_area_empty':
      return l.workScreenEmpty;
    case 'screen_read_failed':
      return l.workScreenFailed(v('error'));
  }
  return null;
}

/// [lines] one under another, the newest last; [follow]: scrolled to the
/// newest as they come.
class WorkLines extends StatefulWidget {
  const WorkLines({super.key, required this.lines, this.follow = true, this.shrinkWrap = false});

  final List<WorkLine> lines;
  final bool follow;
  final bool shrinkWrap;

  @override
  State<WorkLines> createState() => _WorkLinesState();
}

class _WorkLinesState extends State<WorkLines> {
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(WorkLines old) {
    super.didUpdateWidget(old);
    if (widget.follow && widget.lines.length != old.lines.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final shown = [
      for (final w in widget.lines)
        if (workLineText(l, w) case final text?) (w, text),
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    final first = shown.first.$1.at;
    final small = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return ListView.builder(
      controller: _scroll,
      shrinkWrap: widget.shrinkWrap,
      physics: widget.shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      itemCount: shown.length,
      itemBuilder: (context, i) {
        final (w, text) = shown[i];
        final heading = w.key == 'page' || w.key == 'run_start' || w.key == 'step_start';
        final failed = w.key == 'page_failed';
        return Padding(
          padding: EdgeInsets.only(top: heading && i > 0 ? 10 : 2, bottom: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: 64, child: Text('+${_seconds(l, w.at.difference(first).inMilliseconds)}', style: small)),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: heading || w.key == 'stage' || w.key.startsWith('run_') ? 0 : 12),
                  child: Text(
                    text,
                    style: heading
                        ? theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)
                        : failed
                        ? theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.error)
                        : theme.textTheme.bodyMedium,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The editor's last run, live, in a window.
Future<void> showWorkLog(BuildContext context) =>
    showDialog<void>(context: context, builder: (c) => const _WorkLogDialog());

class _WorkLogDialog extends ConsumerWidget {
  const _WorkLogDialog();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final work = ref.watch(workLogProvider);
    return AlertDialog(
      key: const ValueKey('work/dialog'),
      title: Row(
        children: [
          Expanded(child: Text(l.workTitle)),
          if (work.running) const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
        ],
      ),
      content: SizedBox(
        width: 560,
        height: 420,
        child: work.lines.isEmpty ? Text(l.workEmpty) : WorkLines(lines: work.lines),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).closeButtonLabel),
        ),
      ],
    );
  }
}

/// The newest line of the run while it goes, for the status bar (null when
/// it says no more than the page and the stage).
String? workNow(AppLocalizations l, WorkLogState work) {
  if (!work.running || work.lines.isEmpty) return null;
  final last = work.lines.last;
  if (const {'run_start', 'step_start', 'page', 'stage'}.contains(last.key)) return null;
  return workLineText(l, last);
}

/// "Progress" (the owner's wish of 2026-12-05: see what the program does):
/// the steps of the last run in plain words, live. Pages and stages come
/// from the run's state, the rest (a request sent, a chat site's answer
/// being written, a model downloaded) from the program's log
/// (`services/live_log.dart`); the Screen Translator's last reading from the log alone.
library;

import 'dart:async';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_state.dart';
import 'batch.dart';
import 'steps.dart';
import 'workspace.dart';

/// One line: what ([key]: a log event's name or `run_start`, `page`,
/// `stage`, `run_end`, `step_start`, `step_end`), when and its details.
class WorkLine {
  const WorkLine(this.at, this.key, [this.data = const {}]);

  final DateTime at;
  final String key;
  final Map<String, Object?> data;

  /// The same thing said again (a chat site's waiting goes on).
  bool sameAs(WorkLine other) => key == other.key && mapEquals(data, other.data);
}

/// Log events told, by name.
const _told = {
  'model_download_start',
  'model_download_end',
  'translate_request',
  'translate_response',
  'translate_retry',
  'translate_resend',
  'model_ocr_request',
  'model_ocr_response',
  'web_chat_request',
  'web_chat_step',
  'web_chat_wait',
  'web_chat_done',
  'web_chat_instruction_again',
  'web_chat_resend',
  'web_window_visibility',
  'page_failed',
};

/// What of a chat site's steps is told (the others are its own business).
const _chatSteps = {'attach', 'type', 'send'};

/// The line of log event [e], null when it is not told.
WorkLine? workLineOf(LogEvent e) {
  if (!_told.contains(e.event)) return null;
  final d = e.data;
  switch (e.event) {
    case 'web_chat_step' when !_chatSteps.contains(d['done']):
      return null;
    // Shown by the program for a check or a sign-in (the user's own "show" is not news).
    case 'web_window_visibility' when d['shown'] != true || d['by'] == 'user':
      return null;
    case 'web_chat_wait':
      return WorkLine(e.ts, e.event, {'why': d['why']});
    case 'web_chat_step':
      return WorkLine(e.ts, e.event, {'done': d['done']});
  }
  return WorkLine(e.ts, e.event, {
    for (final k in const ['host', 'model', 'blocks', 'pictures', 'image', 'images', 'pages', 'ms', 'bytes', 'attempt'])
      if (d[k] != null) k: d[k],
    if (e.event == 'page_failed') ...{'page': d['page'], 'error': d['error']},
    if (e.stage != null) 'stage': e.stage,
  });
}

/// [lines] with [line] added, unless it says what the last line said.
List<WorkLine> withLine(List<WorkLine> lines, WorkLine line, {int keep = 400}) {
  if (lines.isNotEmpty && lines.last.sameAs(line)) return lines;
  final next = [...lines, line];
  return next.length > keep ? next.sublist(next.length - keep) : next;
}

/// The lines of the Screen Translator's last reading in [events] (empty:
/// none yet): its requests and answers up to `screen_area_read`,
/// `screen_area_empty` or `screen_read_failed`; what the editor's runs did is not its.
List<WorkLine> lastScreenReading(List<LogEvent> events) {
  var current = <WorkLine>[];
  var last = <WorkLine>[];
  var inRun = false;
  for (final e in events) {
    switch (e.event) {
      case 'batch_start' || 'step_start':
        inRun = true;
      case 'batch_end' || 'batch_failed' || 'step_done' || 'step_failed' || 'step_cancelled':
        inRun = false;
      case 'screen_area_read' || 'screen_area_empty':
        last = withLine(current, WorkLine(e.ts, e.event, {'blocks': e.data['blocks'], 'ms': e.data['ms']}));
        current = [];
      // A failed reading is the last one too, with its reason (Codex's
      // review of c85a87e: the success before it stayed shown).
      case 'screen_read_failed':
        last = withLine(current, WorkLine(e.ts, e.event, {'error': e.data['error']}));
        current = [];
      default:
        if (inRun) continue;
        if (workLineOf(e) case final line?) current = withLine(current, line);
    }
  }
  return last;
}

class WorkLogState {
  const WorkLogState({this.lines = const [], this.running = false});

  final List<WorkLine> lines;
  final bool running;
}

/// The editor's last run (Translate, a step): read once, it follows the
/// runs from then on.
final workLogProvider = NotifierProvider<WorkLog, WorkLogState>(WorkLog.new);

class WorkLog extends Notifier<WorkLogState> {
  @override
  WorkLogState build() {
    final live = ref.read(servicesProvider).live;
    var seen = live.events.lastOrNull;
    final sub = live.changes.listen((_) {
      final events = live.events;
      // The events after the last one seen (the oldest go as new ones come).
      final from = seen == null ? 0 : events.lastIndexWhere((e) => identical(e, seen)) + 1;
      seen = events.lastOrNull;
      if (!state.running) return;
      var lines = state.lines;
      for (final e in events.skip(from)) {
        if (workLineOf(e) case final line?) lines = withLine(lines, line);
      }
      if (!identical(lines, state.lines)) state = WorkLogState(lines: lines, running: true);
    });
    ref.onDispose(() => unawaited(sub.cancel()));
    ref.listen(batchProvider, _batch);
    ref.listen(stepsProvider, _steps);
    return const WorkLogState();
  }

  void _add(String key, [Map<String, Object?> data = const {}]) =>
      state = WorkLogState(lines: withLine(state.lines, WorkLine(DateTime.now(), key, data)), running: state.running);

  void _batch(BatchState? before, BatchState now) {
    if (now is BatchRunning) {
      if (before is! BatchRunning) {
        state = WorkLogState(
          lines: [
            WorkLine(DateTime.now(), 'run_start', {'pages': now.total}),
          ],
          running: true,
        );
      }
      final was = before is BatchRunning ? before : null;
      final name = now.pageName ?? '';
      if (name.isNotEmpty && (name != was?.pageName || now.done != was?.done)) {
        _add('page', {'n': now.done + 1, 'of': now.total, 'name': name});
      }
      if (now.stage != was?.stage && now.stage != null && now.stage != 'download') _add('stage', {'stage': now.stage});
    } else if (before is BatchRunning && now is BatchIdle) {
      final r = now.last;
      _add('run_end', {
        if (r != null) ...{
          'done': r.done,
          'skipped': r.skipped.length,
          'cancelled': r.cancelled,
          'ms': r.duration.inMilliseconds,
        },
      });
      state = WorkLogState(lines: state.lines);
    }
  }

  void _steps(StepState? before, StepState now) {
    if (now.running) {
      if (before == null || !before.running) {
        state = WorkLogState(
          lines: [
            WorkLine(DateTime.now(), 'step_start', {'step': now.step!.name, 'pages': now.pages}),
          ],
          running: true,
        );
      }
      final was = before != null && before.running ? before : null;
      if (now.pages > 1 && (now.page != was?.page || was == null)) {
        final name = ref.read(workspaceProvider).pages.where((p) => p.id == now.pageId).firstOrNull?.name ?? '';
        _add('page', {'n': now.page, 'of': now.pages, 'name': name});
      }
      if (now.stage != was?.stage && now.stage != null && now.stage != 'download') _add('stage', {'stage': now.stage});
    } else if (before != null && before.running) {
      _add('step_end', {'ok': now.last != null});
      state = WorkLogState(lines: state.lines);
    }
  }
}

/// The Screen Translator's last reading, as [lastScreenReading] finds it;
/// it follows the log.
final screenReadingLogProvider = StreamProvider<List<WorkLine>>((ref) async* {
  final live = ref.read(servicesProvider).live;
  yield lastScreenReading(live.events);
  await for (final _ in live.changes) {
    yield lastScreenReading(live.events);
  }
});

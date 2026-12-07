/// "The program closed last time" (the owner's wish of 2026-11-26): at the
/// start, the records the Windows runner left in `crashes`
/// (`windows/runner/crash_guard.cpp`) that were not shown yet.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../shell_full/main_screen.dart' show showInExplorer;
import 'labels.dart';

/// What went wrong, in words: "access to memory that is not there".
String crashWhat(AppLocalizations l, CrashRecord r) => switch (r.name) {
  'access_violation' => l.crashWhatAccess,
  'stack_overflow' => l.crashWhatStack,
  'heap_corruption' => l.crashWhatHeap,
  'abort' || 'fail_fast' => l.crashWhatAbort,
  _ => l.crashWhatOther(r.code ?? '?'),
};

/// Where: "in the window engine (Flutter)".
String crashPlace(AppLocalizations l, CrashRecord r) => switch (r.place) {
  CrashPlace.windowEngine => l.crashPlaceWindowEngine,
  CrashPlace.neuralEngine => l.crashPlaceNeuralEngine,
  CrashPlace.languageModels => l.crashPlaceLanguageModels,
  CrashPlace.pictures => l.crashPlacePictures,
  CrashPlace.program => l.crashPlaceProgram,
  CrashPlace.other => switch ((r.where ?? '?').split('+').first) {
    '?' || '' => l.crashPlaceUnknown,
    final module => l.crashPlaceOther(module),
  },
};

/// Shows the newest record not shown yet (and how many more there are);
/// all of them count as shown afterwards. Logs them. "Create a bug report"
/// builds one (the records go in it).
Future<void> showLastCrash(BuildContext context, WidgetRef ref) async {
  final services = ref.read(servicesProvider);
  final records = CrashRecords(services.paths);
  List<CrashRecord> unseen;
  try {
    records.prune();
    // cts.exe crashes are only for reports: the window shows its own.
    unseen = [...records.unseen().where((r) => r.gui)];
    records.markSeen(records.unseen());
  } on Object catch (e, st) {
    services.appLog.error('last_crash_read_failed', e, st);
    return;
  }
  if (unseen.isEmpty || !context.mounted) return;
  for (final r in unseen) {
    services.appLog.warn('last_crash', r.toLog());
  }
  // A recorded crash tells more than an unclean end: it goes first.
  final last = unseen.lastWhere((r) => r.crashed, orElse: () => unseen.last);
  final l = context.l10n;
  final locale = Localizations.localeOf(context).toString();
  final when = DateFormat.yMd(locale).add_Hm().format(last.time);
  final text = last.crashed
      ? l.lastCrashCrashed(when, crashWhat(l, last), crashPlace(l, last))
      : l.lastCrashUnclean(when);
  final details = [
    for (final e in last.fields.entries)
      if (e.key != 'pid' && e.key != 'thread' && e.key != 'start') '${e.key}: ${e.value}',
    ...last.frames.take(12),
    records.dir.path,
  ].join('\n');
  final report = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.report_problem_outlined),
      title: Text(l.lastCrashTitle),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(text),
              if (last.crashed && last.place == CrashPlace.windowEngine) ...[
                const SizedBox(height: 8),
                Text(l.lastCrashAccessibilityHint),
              ],
              if (unseen.length > 1) ...[const SizedBox(height: 8), Text(l.lastCrashMore('${unseen.length - 1}'))],
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                expandedAlignment: Alignment.centerLeft,
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                title: Text(l.lastCrashDetails),
                children: [SelectableText(details, style: const TextStyle(fontFamily: 'Consolas', fontSize: 12))],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(l.lastCrashReport)),
        FilledButton(onPressed: () => Navigator.pop(c, false), child: Text(l.lastCrashOk)),
      ],
    ),
  );
  if (report != true || !context.mounted) return;
  final zip = await services.buildBugReport();
  if (!context.mounted) return;
  // With the way to the file, as everywhere else a report is made (it was
  // missing here: the owner, 2026-12-07).
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(l.bugReportDone(zip.path)),
      duration: const Duration(seconds: 12),
      showCloseIcon: true,
      action: SnackBarAction(
        label: Platform.isAndroid ? l.saveCopy : l.showInFolder,
        onPressed: () => showInExplorer(zip.path),
      ),
    ),
  );
}

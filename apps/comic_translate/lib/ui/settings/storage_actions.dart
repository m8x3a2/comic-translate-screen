/// What Settings → Storage does with a group of the data: move it to a
/// folder (or back to the program's), clear it. See
/// `services/data_folder.dart` for how a move stays safe when the program
/// is stopped or the device goes off on the way.
library;

import 'dart:async';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../l10n/app_localizations.dart';
import '../../services/data_folder.dart';
import '../../services/disk_space.dart';
import '../../services/models_move.dart';
import '../../services/user_files.dart';
import '../../state/app_state.dart';
import '../../state/project.dart';
import '../../state/settings_reset.dart';
import '../../state/worker_pool.dart';
import '../common/labels.dart';
import 'backup_offer.dart';
import 'data_cleanup.dart' show showModelsCleanup;

/// Tests: the folder chosen instead of the folder picker, and what happens
/// instead of starting the program again.
@visibleForTesting
Future<String?> Function()? debugPickDataFolder;
@visibleForTesting
void Function()? debugRestart;

/// The name of [group] as the settings show it.
String dataGroupName(AppLocalizations l, DataGroup group) => switch (group) {
  DataGroup.projects => l.dataGroupProjects,
  DataGroup.models => l.dataGroupModels,
  DataGroup.userFiles => l.dataGroupUserFiles,
  DataGroup.history => l.dataGroupHistory,
  DataGroup.settings => l.dataGroupSettings,
  DataGroup.service => l.dataGroupService,
};

/// What is in [group], in a few words.
String dataGroupHelp(AppLocalizations l, DataGroup group) => switch (group) {
  DataGroup.projects => l.dataGroupProjectsHelp,
  DataGroup.models => l.dataGroupModelsHelp,
  DataGroup.userFiles => l.dataGroupUserFilesHelp,
  DataGroup.history => l.dataGroupHistoryHelp,
  DataGroup.settings => l.dataGroupSettingsHelp,
  DataGroup.service => l.dataGroupServiceHelp,
};

/// The models folder set apart (Settings → Models), which no move takes
/// along; empty: none.
List<String> keptModels(WidgetRef ref) {
  final dir = ref.read(settingsProvider).modelsDir;
  return [if (dir.isNotEmpty) ref.read(servicesProvider).models.root.path];
}

void _say(BuildContext context, String text) =>
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(text), showCloseIcon: true));

/// Android: the shared storage takes "All files access", to put data there
/// and to take them back. False when it is not given (the system's page
/// may have opened for it).
Future<bool> ensureFilesAccess(BuildContext context) async {
  if (!Platform.isAndroid || await hasAllFilesAccess()) return true;
  if (!context.mounted) return false;
  final l = context.l10n;
  final go = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(l.dataFolderNeedsAccess),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.dataFolderGiveAccess)),
      ],
    ),
  );
  if (go == true) await askAllFilesAccess();
  return false;
}

/// A folder the user picks (Android: the system's picker, its address made
/// a path); null when none, or not a plain folder (said).
Future<String?> pickDataFolder(BuildContext context, {String? from}) async {
  if (debugPickDataFolder != null) return debugPickDataFolder!();
  if (!Platform.isAndroid) return getDirectoryPath(initialDirectory: from);
  final picked = await pickUserFolder();
  if (picked == null) return null;
  final dir = treeUriToPath(picked.uri, shared: p.posix.dirname(await sharedDataDir()));
  if (dir == null && context.mounted) _say(context, context.l10n.dataFolderPlainOnly);
  return dir;
}

/// Where [groups] go: a folder already chosen for another group (offered
/// first: the data stay together unless the user wants otherwise), the
/// program's folder, or another one. '' is the program's folder; null:
/// not moved.
Future<String?> askGroupsTarget(BuildContext context, AppPaths paths, Set<DataGroup> groups) async {
  final l = context.l10n;
  final names = [
    for (final g in DataGroup.values)
      if (groups.contains(g)) dataGroupName(l, g),
  ].join(', ');
  final here = {for (final g in groups) paths.folderOfGroup(g)};
  final used = [
    for (final f in paths.folders)
      if (!(here.length == 1 && p.equals(here.single, f))) f,
  ];
  final home = groups.any(paths.moved.contains);
  final choice = await showDialog<String>(
    context: context,
    builder: (c) => SimpleDialog(
      title: Text(l.storageWhereTitle(names)),
      children: [
        if (used.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
            child: Text(l.storageUsedFolders, style: Theme.of(c).textTheme.labelLarge),
          ),
        for (final f in used)
          SimpleDialogOption(
            key: ValueKey('storage-target-$f'),
            onPressed: () => Navigator.pop(c, f),
            child: Row(
              children: [
                const Icon(Icons.folder_shared_outlined),
                const SizedBox(width: 12),
                Expanded(child: Text(f)),
              ],
            ),
          ),
        if (home)
          SimpleDialogOption(
            key: const ValueKey('storage-target-home'),
            onPressed: () => Navigator.pop(c, ''),
            child: Row(
              children: [
                const Icon(Icons.home_outlined),
                const SizedBox(width: 12),
                Expanded(child: Text(l.dataFolderProgram)),
              ],
            ),
          ),
        SimpleDialogOption(
          key: const ValueKey('storage-target-other'),
          onPressed: () => Navigator.pop(c, '\u0000'),
          child: Row(
            children: [
              const Icon(Icons.create_new_folder_outlined),
              const SizedBox(width: 12),
              Expanded(child: Text(l.storageOtherFolder)),
            ],
          ),
        ),
      ],
    ),
  );
  if (choice != '\u0000' || !context.mounted) return choice;
  return pickDataFolder(context, from: used.firstOrNull ?? p.dirname(paths.root.path));
}

/// Moves [groups] to [target] ('' the program's folder; null: asks), after
/// a look at the room and a yes; the program starts again from the new
/// places.
Future<void> moveGroups(BuildContext context, WidgetRef ref, Set<DataGroup> groups, {String? target}) async {
  final l = context.l10n;
  final services = ref.read(servicesProvider);
  final paths = services.paths;
  if (!await ensureFilesAccess(context) || !context.mounted) return;
  final to = target ?? await askGroupsTarget(context, paths, groups);
  if (to == null || !context.mounted) return;
  if (to.isNotEmpty) {
    final problem = checkDataFolder(paths, to);
    if (problem != null) {
      _say(context, switch (problem) {
        DataFolderProblem.same => l.dataFolderSame,
        DataFolderProblem.nested => l.dataFolderNested,
        DataFolderProblem.insideData => l.dataFolderInsideData,
        DataFolderProblem.notWritable => l.dataFolderNotWritable,
      });
      return;
    }
  }
  final keep = keptModels(ref);
  final plan = planDataMove(paths, {for (final g in groups) g: to.isEmpty ? null : to}, keep: keep);
  if (plan.moves.isEmpty) {
    _say(context, l.dataGroupsNothing);
    return;
  }
  // Room on each disk the data go to, with a little to spare.
  for (final MapEntry(key: folder, value: bytes) in plan.bytesTo.entries) {
    final free = await freeBytes(folder);
    if (free != null && free < bytes + (64 << 20)) {
      if (context.mounted) _say(context, l.storageNoRoom(formatBytes(bytes), formatBytes(free), folder));
      return;
    }
  }
  if (!context.mounted) return;
  final yes = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(l.dataFolderMoveTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final m in plan.moves) ...[
              Text('${dataGroupName(l, m.group)} · ${formatBytes(m.bytes)}', style: Theme.of(c).textTheme.titleSmall),
              Text(
                '${p.equals(m.from, paths.root.path) ? l.dataFolderProgram : m.from}  →  '
                '${p.equals(m.to, paths.root.path) ? l.dataFolderProgram : m.to}',
              ),
              if (m.existing) Text(l.dataGroupExisting, style: TextStyle(color: Theme.of(c).colorScheme.tertiary)),
              const SizedBox(height: 8),
            ],
            if (Platform.isAndroid &&
                plan.moves.any((m) => m.group == DataGroup.history && plan.places.containsKey(m.group)))
              Text(l.dataGroupsHistoryAndroid, style: TextStyle(color: Theme.of(c).colorScheme.error)),
            const SizedBox(height: 8),
            Text(l.storageConfirmSafe, style: Theme.of(c).textTheme.bodySmall),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('storage-move-confirm'),
          onPressed: () => Navigator.pop(c, true),
          child: Text(l.dataGroupsApply),
        ),
      ],
    ),
  );
  if (yes != true || !context.mounted) return;
  final log = services.appLog;
  // The open pages into the recovery file first, and the models let go.
  await ref.read(projectProvider.notifier).keepNow();
  if (plan.moves.any((m) => m.group == DataGroup.models)) await ref.read(workerPoolProvider).unload();
  if (!context.mounted) return;
  final progress = ValueNotifier(0);
  final navigator = Navigator.of(context, rootNavigator: true);
  final progressRoute = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        title: Text(l.dataFolderMoveTitle),
        content: ValueListenableBuilder(
          valueListenable: progress,
          builder: (_, done, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(value: plan.bytes == 0 ? null : done / plan.bytes),
              const SizedBox(height: 8),
              Text(l.dataFolderMoving(formatBytes(done), formatBytes(plan.bytes))),
            ],
          ),
        ),
      ),
    ),
  );
  unawaited(navigator.push(progressRoute));
  log.info('data_folder_move_start', {
    'bytes': plan.bytes,
    'groups': [for (final m in plan.moves) m.group.name],
  });
  try {
    await moveData(paths, plan, progress: (d) => progress.value = d);
    log.info('data_folder_move_end', {});
  } catch (e, st) {
    // The note still names the old places and the copies made: they go at
    // the next start ([finishDataMove]).
    log.error('data_folder_move_failed', e, st);
    if (context.mounted) _say(context, l.dataFolderMoveFailed('$e'.split('\n').first));
    return;
  } finally {
    if (progressRoute.isActive) navigator.removeRoute(progressRoute);
    await progressRoute.completed;
    progress.dispose();
  }
  (debugRestart ?? restartProgram)();
}

/// The program again with the new places, this one closed.
void restartProgram() {
  if (Platform.isAndroid) {
    unawaited(restartApp());
    return;
  }
  Process.start(Platform.resolvedExecutable, const [], mode: ProcessStartMode.detached);
  exit(0);
}

/// Clears [group] where it is now, after a yes (the projects: after the
/// word "delete" typed). The models go through "Clear the models", the
/// settings are reset (a copy offered first).
Future<void> clearGroup(BuildContext context, WidgetRef ref, DataGroup group) async {
  final l = context.l10n;
  final services = ref.read(servicesProvider);
  final paths = services.paths;
  final name = dataGroupName(l, group);
  switch (group) {
    case DataGroup.models:
      await showModelsCleanup(context, ref);
      return;
    case DataGroup.settings:
      if (!await offerBackup(context, ref, uninstall: false) || !context.mounted) return;
      final yes = await _confirm(context, title: l.storageClearTitle(name), body: l.settingsResetAllBody);
      if (!yes || !context.mounted) return;
      ref.read(settingsProvider.notifier).change((s) => resetSettings(s, services.registry));
      services.appLog.info('settings_reset', {'part': 'all', 'from': 'storage'});
      _say(context, l.settingsResetDone);
      return;
    case DataGroup.projects:
      final open = ref.read(projectProvider).path;
      if (open != null && p.isWithin(paths.projects.path, open)) {
        _say(context, l.folderHasOpenProject);
        return;
      }
    case DataGroup.userFiles:
      // The templates are worth a copy of the settings first.
      if (!await offerBackup(context, ref, uninstall: false) || !context.mounted) return;
    case DataGroup.history || DataGroup.service:
      break;
  }
  final entries = clearableEntries(paths, group, keepSession: (s) => s.endsWith('-$pid') || s.contains('-$pid-'));
  final bytes = entries.fold(0, (sum, e) => sum + sizeOfEntry(e));
  if (!context.mounted) return;
  if (entries.isEmpty || bytes == 0) {
    _say(context, l.storageNothing);
    return;
  }
  final recycle = group == DataGroup.projects && Platform.isWindows;
  final what = switch (group) {
    DataGroup.service => l.storageClearService,
    DataGroup.history => l.storageClearHistory,
    DataGroup.userFiles => l.storageClearUserFiles,
    _ => dataGroupHelp(l, group),
  };
  final yes = await _confirm(
    context,
    title: l.storageClearTitle(name),
    body: [
      what,
      l.storageClearSize(formatBytes(bytes)),
      if (group == DataGroup.projects) recycle ? l.projectDeleteBin : l.projectDeleteForever,
    ].join('\n\n'),
    word: group == DataGroup.projects ? 'delete' : null,
  );
  if (!yes || !context.mounted) return;
  final freed = await clearEntries(entries, recycle: recycle);
  if (group == DataGroup.projects) ref.read(projectProvider.notifier).folderDeleted(paths.projects.path);
  services.appLog.info('storage_cleared', {'group': group.name, 'bytes': freed});
  if (context.mounted) _say(context, l.storageCleared(formatBytes(freed)));
}

/// A yes before deleting; with [word], only once it is typed.
Future<bool> _confirm(BuildContext context, {required String title, required String body, String? word}) async =>
    await showDialog<bool>(
      context: context,
      builder: (_) => _ConfirmDialog(title: title, body: body, word: word),
    ) ??
    false;

class _ConfirmDialog extends StatefulWidget {
  const _ConfirmDialog({required this.title, required this.body, this.word});

  final String title;
  final String body;
  final String? word;

  @override
  State<_ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<_ConfirmDialog> {
  final _typed = TextEditingController();

  @override
  void dispose() {
    _typed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final word = widget.word;
    final ok = word == null || _typed.text.trim().toLowerCase() == word;
    return AlertDialog(
      icon: const Icon(Icons.delete_outline),
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.body),
            if (word != null) ...[
              const SizedBox(height: 12),
              Text(l.storageClearType(word)),
              TextField(
                key: const ValueKey('storage-clear-word'),
                controller: _typed,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(hintText: word),
                onChanged: (_) => setState(() {}),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('storage-clear-confirm'),
          style: FilledButton.styleFrom(backgroundColor: Theme.of(context).colorScheme.error),
          onPressed: ok ? () => Navigator.pop(context, true) : null,
          child: Text(l.delete),
        ),
      ],
    );
  }
}

/// Settings → About: the program's data folder and the folder of the
/// user's own for the groups chosen to be kept there (the owner's wishes of
/// 2026-12-09), see `services/data_folder.dart`. Android: that folder is the
/// program's folder of the shared storage (`ComicTranslateScreen`, "All
/// files access"), which a file manager shows and which stays after an
/// uninstall (the owner agreed to that, and to the history being visible to
/// other apps with that access when it goes there).
library;

import 'dart:async';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../services/data_folder.dart';
import '../../services/models_move.dart';
import '../../state/app_state.dart';
import '../../state/project.dart';
import '../common/labels.dart';
import '../shell_full/main_screen.dart' show showInExplorer;
import 'data_groups_dialog.dart';

class DataFolderTile extends ConsumerStatefulWidget {
  const DataFolderTile({super.key});

  @override
  ConsumerState<DataFolderTile> createState() => _DataFolderTileState();
}

/// Tests: what happens instead of starting the program again.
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

class _DataFolderTileState extends ConsumerState<DataFolderTile> {
  Future<void> _change() async {
    final l = context.l10n;
    final services = ref.read(servicesProvider);
    final paths = services.paths;
    // Android: the shared storage takes "All files access", to put data
    // there and to take them back.
    if (Platform.isAndroid && !await hasAllFilesAccess()) {
      if (!mounted) return;
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(l.dataFolderNeedsAccess),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
            ),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.dataFolderGiveAccess)),
          ],
        ),
      );
      if (go == true) await askAllFilesAccess();
      return;
    }
    // The models folder set apart stays where it is.
    final modelsDir = ref.read(settingsProvider).modelsDir;
    final keep = [if (modelsDir.isNotEmpty) services.models.root.path];
    final suggested = Platform.isAndroid ? await sharedDataDir() : null;
    if (!mounted) return;
    final plan = await showDataGroupsDialog(
      context,
      paths: paths,
      keep: keep,
      modelsApart: modelsDir.isEmpty ? null : modelsDir,
      suggested: suggested,
    );
    if (plan == null || !mounted) return;
    final log = services.appLog;
    // The open pages into the recovery file first: it is copied with the rest.
    await ref.read(projectProvider.notifier).keepNow();
    final progress = ValueNotifier(0);
    if (!mounted) return;
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (c) => PopScope(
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
      ),
    );
    log.info('data_folder_move_start', {
      'bytes': plan.bytes,
      'groups': [for (final m in plan.moves) m.group.name],
    });
    try {
      await moveData(paths, plan, progress: (d) => progress.value = d);
      log.info('data_folder_move_end', {});
      (debugRestart ?? _restart)();
    } catch (e, st) {
      log.error('data_folder_move_failed', e, st);
      // A copy cut off: what came goes again where nothing was before; the
      // note stays as it was.
      for (final move in plan.moves.where((m) => !m.existing)) {
        for (final entry in groupEntriesIn(move.to, move.group)) {
          try {
            await (FileSystemEntity.isDirectorySync(entry)
                ? Directory(entry).delete(recursive: true)
                : File(entry).delete());
          } on FileSystemException {
            // left for the user
          }
        }
      }
      if (mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        _snack(l.dataFolderMoveFailed('$e'.split('\n').first));
      }
    } finally {
      progress.dispose();
    }
  }

  /// The program again with the new places, this one closed.
  static void _restart() {
    if (Platform.isAndroid) {
      unawaited(restartApp());
      return;
    }
    Process.start(Platform.resolvedExecutable, const [], mode: ProcessStartMode.detached);
    exit(0);
  }

  void _snack(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final paths = ref.watch(servicesProvider).paths;
    final root = paths.root.path;
    final android = Platform.isAndroid;
    final desktop = !android && !Platform.isIOS;
    final unreachable = paths.unreachable;
    final error = Theme.of(context).colorScheme.error;
    final place = paths.place;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.dataFolder),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l.dataFolderHint),
              const SizedBox(height: 6),
              Text(l.dataFolderProgram, style: Theme.of(context).textTheme.labelLarge),
              SelectableText(root),
              if (place != null) ...[
                const SizedBox(height: 6),
                Text(l.dataFolderMine, style: Theme.of(context).textTheme.labelLarge),
                SelectableText(place),
              ],
              const SizedBox(height: 6),
              _WhereTable(paths: paths, modelsApart: ref.watch(settingsProvider.select((s) => s.modelsDir))),
              if (unreachable != null)
                Text(
                  android ? l.dataFolderUnreachable(unreachable) : l.dataFolderUnreachableDesktop(unreachable),
                  key: const ValueKey('data-folder-unreachable'),
                  style: TextStyle(color: error),
                ),
            ],
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            // Android has no folder window to open.
            if (desktop) OutlinedButton(onPressed: () => showInExplorer(root), child: Text(l.open)),
            if (desktop && place != null)
              OutlinedButton(onPressed: () => showInExplorer(place), child: Text(l.dataFolderMine)),
            if (android && unreachable != null) ...[
              OutlinedButton(onPressed: askAllFilesAccess, child: Text(l.dataFolderGiveAccess)),
              OutlinedButton(onPressed: () => (debugRestart ?? _restart)(), child: Text(l.dataFolderRestart)),
            ],
            if (unreachable == null)
              OutlinedButton(
                key: const ValueKey('data-folder-change'),
                onPressed: _change,
                child: Text(l.dataFolderChoose),
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

/// What is kept where (the owner's wish of 2026-12-09: "we have to show
/// where each thing is kept"): each group and its folder.
class _WhereTable extends StatelessWidget {
  const _WhereTable({required this.paths, required this.modelsApart});

  final AppPaths paths;

  /// The models folder set apart (Settings → Models); empty: none.
  final String modelsApart;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    String where(DataGroup g) {
      if (g == DataGroup.models && modelsApart.isNotEmpty) return l.dataWhereApart;
      return paths.moved.contains(g) ? l.dataFolderMine : l.dataFolderProgram;
    }

    return Column(
      key: const ValueKey('data-folder-where'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l.dataWhereTitle, style: theme.textTheme.labelLarge),
        for (final g in DataGroup.values)
          Tooltip(
            message: g == DataGroup.models && modelsApart.isNotEmpty
                ? modelsApart
                : paths.entry(g.entries.first.replaceAll('*', '')),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Icon(
                    paths.moved.contains(g) || (g == DataGroup.models && modelsApart.isNotEmpty)
                        ? Icons.folder_shared_outlined
                        : Icons.folder_outlined,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(dataGroupName(l, g))),
                  Text(where(g), key: ValueKey('data-where-${g.name}'), style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

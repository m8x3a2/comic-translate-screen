/// Settings → About: the program's data folder, opened in Explorer or
/// changed to one of the user's (the owner's wish of 2026-12-09), see
/// `services/data_folder.dart`. Android: moved between the program's private
/// storage and its folder of the shared storage (`ComicTranslateScreen`,
/// "All files access"), which a file manager shows and which stays after an
/// uninstall (the owner agreed to that, and to the history being visible to
/// other apps with that access, 2026-12-09).
library;

import 'dart:async';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../services/data_folder.dart';
import '../../services/models_move.dart';
import '../../state/app_state.dart';
import '../../state/project.dart';
import '../common/labels.dart';
import '../shell_full/main_screen.dart' show showInExplorer;

class DataFolderTile extends ConsumerStatefulWidget {
  const DataFolderTile({super.key});

  @override
  ConsumerState<DataFolderTile> createState() => _DataFolderTileState();
}

/// Tests: the folder chosen instead of the folder picker, and what happens
/// instead of starting the program again.
@visibleForTesting
Future<String?> Function()? debugPickDataFolder;
@visibleForTesting
void Function()? debugRestart;

class _DataFolderTileState extends ConsumerState<DataFolderTile> {
  Future<void> _change({String? to}) async {
    final l = context.l10n;
    final services = ref.read(servicesProvider);
    final from = services.paths.root.path;
    final standard = services.paths.standard;
    // The models folder set apart stays where it is.
    final modelsDir = ref.read(settingsProvider).modelsDir;
    final keep = [if (modelsDir.isNotEmpty) services.models.root.path];
    final dir = to ?? await (debugPickDataFolder ?? () => _pick(from))();
    if (dir == null || !mounted) return;
    final problem = checkDataFolder(from, dir);
    if (problem != null) {
      _snack(switch (problem) {
        DataFolderProblem.same => l.dataFolderSame,
        DataFolderProblem.nested => l.dataFolderNested,
        DataFolderProblem.notWritable => l.dataFolderNotWritable,
      });
      return;
    }
    final plan = planDataFolderMove(from, dir, standard: standard, keep: keep);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.dataFolderMoveTitle),
        content: Text(
          plan.existing ? l.dataFolderUseBody(dir, from) : l.dataFolderMoveBody(formatBytes(plan.bytes), dir, from),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
          ),
          FilledButton(
            key: const ValueKey('data-folder-confirm'),
            onPressed: () => Navigator.pop(c, true),
            child: Text(plan.existing ? l.dataFolderUseButton : l.dataFolderMoveButton),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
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
    log.info('data_folder_move_start', {'bytes': plan.bytes, 'existing': plan.existing});
    try {
      await moveDataFolder(from: from, to: dir, standard: standard, keep: keep, progress: (d) => progress.value = d);
      log.info('data_folder_move_end', {});
      (debugRestart ?? _restart)();
    } catch (e, st) {
      log.error('data_folder_move_failed', e, st);
      // A copy cut off: the new folder loses what came, the note stays as it was.
      if (!plan.existing) {
        for (final entry in programEntriesOf(Directory(dir), keep: keep)) {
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

  /// The folder to move to: one the user picks; on Android the program's
  /// folder of the shared storage, once "All files access" is given.
  Future<String?> _pick(String from) async {
    if (!Platform.isAndroid) return getDirectoryPath(initialDirectory: p.dirname(from));
    if (await hasAllFilesAccess()) return sharedDataDir();
    if (!mounted) return null;
    final l = context.l10n;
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
    return null;
  }

  /// The program again from the new folder, this one closed.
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l.dataFolder),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SelectableText(root),
              if (paths.chosen)
                Text(android ? l.dataFolderOwnAndroid(paths.standard) : l.dataFolderChosen(paths.standard)),
              if (unreachable != null)
                Text(
                  l.dataFolderUnreachable(unreachable),
                  key: const ValueKey('data-folder-unreachable'),
                  style: TextStyle(color: error),
                ),
              if (desktop) Text(l.dataFolderHint),
              if (android && !paths.chosen && unreachable == null) Text(l.dataFolderHintAndroid),
            ],
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            // Android has no folder window to open.
            if (desktop) OutlinedButton(onPressed: () => showInExplorer(root), child: Text(l.open)),
            if (desktop)
              OutlinedButton(
                key: const ValueKey('data-folder-change'),
                onPressed: () => _change(),
                child: Text(l.dataFolderChange),
              ),
            if (desktop && paths.chosen)
              TextButton(
                key: const ValueKey('data-folder-back'),
                onPressed: () => _change(to: paths.standard),
                child: Text(l.dataFolderBack),
              ),
            if (android && unreachable != null) ...[
              OutlinedButton(onPressed: askAllFilesAccess, child: Text(l.dataFolderGiveAccess)),
              OutlinedButton(onPressed: () => (debugRestart ?? _restart)(), child: Text(l.dataFolderRestart)),
            ],
            if (android && !paths.chosen && unreachable == null)
              OutlinedButton(
                key: const ValueKey('data-folder-change'),
                onPressed: () => _change(),
                child: Text(l.dataFolderToShared),
              ),
            if (android && paths.chosen)
              TextButton(
                key: const ValueKey('data-folder-back'),
                onPressed: () => _change(to: paths.standard),
                child: Text(l.dataFolderToApp),
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

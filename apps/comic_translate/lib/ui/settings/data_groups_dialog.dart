/// The window where the user chooses a folder of their own and which groups
/// of the program's data are kept there (the owner's wish of 2026-12-09:
/// "choose what to move; what is not chosen keeps working in the program's
/// folder"). Gives the move's plan, or null.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import '../../l10n/app_localizations.dart';
import '../../services/data_folder.dart';
import '../../services/models_move.dart';
import '../../services/user_files.dart';
import '../common/labels.dart';
import 'data_folder_tile.dart' show dataGroupName;

/// Tests: the folder chosen instead of the folder picker.
@visibleForTesting
Future<String?> Function()? debugPickDataFolder;

/// [paths] as they are; [keep]: the models folder set apart ([modelsApart]
/// its path, shown), which no group takes along; [suggested]: the folder
/// offered when none is chosen yet (Android: the only one).
Future<DataMovePlan?> showDataGroupsDialog(
  BuildContext context, {
  required AppPaths paths,
  List<String> keep = const [],
  String? modelsApart,
  String? suggested,
}) => showDialog<DataMovePlan>(
  context: context,
  builder: (_) => _GroupsDialog(paths: paths, keep: keep, modelsApart: modelsApart, suggested: suggested),
);

String _help(AppLocalizations l, DataGroup group) => switch (group) {
  DataGroup.projects => l.dataGroupProjectsHelp,
  DataGroup.models => l.dataGroupModelsHelp,
  DataGroup.userFiles => l.dataGroupUserFilesHelp,
  DataGroup.history => l.dataGroupHistoryHelp,
  DataGroup.settings => l.dataGroupSettingsHelp,
  DataGroup.service => l.dataGroupServiceHelp,
};

class _GroupsDialog extends StatefulWidget {
  const _GroupsDialog({required this.paths, required this.keep, this.modelsApart, this.suggested});

  final AppPaths paths;
  final List<String> keep;
  final String? modelsApart;
  final String? suggested;

  @override
  State<_GroupsDialog> createState() => _GroupsDialogState();
}

class _GroupsDialogState extends State<_GroupsDialog> {
  late String? _place = widget.paths.place ?? widget.suggested;

  /// What is ticked; at first what is there now (nothing yet: the projects).
  late final Set<DataGroup> _groups = widget.paths.chosen ? {...widget.paths.moved} : {DataGroup.projects};
  Map<DataGroup, int>? _sizes;
  Set<DataGroup> _existing = const {};
  String? _problem;

  @override
  void initState() {
    super.initState();
    groupSizes(widget.paths, keep: widget.keep).then(
      (sizes) {
        if (mounted) setState(() => _sizes = sizes);
      },
      onError: (Object e) {
        // The sizes are a help only: the move works without them.
        if (mounted) setState(() => _sizes = const {});
      },
    );
    _readExisting();
  }

  void _readExisting() {
    final place = _place;
    _existing = place == null || (widget.paths.place != null && p.equals(place, widget.paths.place!))
        ? const {}
        : {
            for (final g in DataGroup.values)
              if (groupEntriesIn(place, g).isNotEmpty) g,
          };
  }

  Future<void> _pick() async {
    final l = context.l10n;
    final from = _place ?? p.dirname(widget.paths.root.path);
    final String? dir;
    if (debugPickDataFolder != null) {
      dir = await debugPickDataFolder!();
    } else if (Platform.isAndroid) {
      // The system's picker gives a folder's address, not a path.
      final picked = await pickUserFolder();
      if (picked == null || !mounted) return;
      dir = treeUriToPath(picked.uri, shared: p.posix.dirname(await sharedDataDir()));
      if (dir == null) {
        if (mounted) setState(() => _problem = l.dataFolderPlainOnly);
        return;
      }
    } else {
      dir = await getDirectoryPath(initialDirectory: from);
    }
    if (dir == null || !mounted) return;
    setState(() {
      _place = dir;
      _problem = null;
      _readExisting();
    });
  }

  /// The groups that would change place.
  Set<DataGroup> get _changing {
    final paths = widget.paths;
    final samePlace = paths.place != null && _place != null && p.equals(paths.place!, _place!);
    return {
      for (final g in DataGroup.values)
        if (_groups.contains(g) != paths.moved.contains(g) || (!samePlace && _groups.contains(g))) g,
    }..removeWhere((g) => g == DataGroup.models && widget.modelsApart != null);
  }

  void _apply() {
    final l = context.l10n;
    final place = _groups.isEmpty ? null : _place;
    if (place != null) {
      final problem = checkDataFolder(widget.paths.root.path, place);
      if (problem != null) {
        setState(
          () => _problem = switch (problem) {
            DataFolderProblem.same => l.dataFolderSame,
            DataFolderProblem.nested => l.dataFolderNested,
            DataFolderProblem.notWritable => l.dataFolderNotWritable,
          },
        );
        return;
      }
    }
    Navigator.pop(context, planDataMove(widget.paths, place: place, groups: _groups, keep: widget.keep));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final changing = _changing;
    final sizes = _sizes;
    final bytes = sizes == null ? null : changing.fold(0, (sum, g) => sum + (sizes[g] ?? 0));
    final noFolder = _groups.isNotEmpty && _place == null;
    final desktop = !Platform.isAndroid && !Platform.isIOS;
    return AlertDialog(
      title: Text(l.dataGroupsTitle),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l.dataGroupsHint, style: small),
              const SizedBox(height: 12),
              // The path on a line of its own: on a phone a row beside the
              // button left it a narrow column.
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.folder_outlined),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _place ?? l.dataGroupsNoFolder,
                      key: const ValueKey('data-groups-place'),
                      style: _place == null ? TextStyle(color: theme.colorScheme.onSurfaceVariant) : null,
                    ),
                  ),
                ],
              ),
              if (desktop || Platform.isAndroid)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const ValueKey('data-groups-pick'),
                    onPressed: _pick,
                    child: Text(l.dataGroupsPick),
                  ),
                ),
              if (_problem != null) Text(_problem!, style: TextStyle(color: theme.colorScheme.error)),
              const Divider(),
              for (final g in DataGroup.values)
                CheckboxListTile(
                  key: ValueKey('data-group-${g.name}'),
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: g == DataGroup.models && widget.modelsApart != null ? false : _groups.contains(g),
                  onChanged: g == DataGroup.models && widget.modelsApart != null
                      ? null
                      : (v) => setState(() => v == true ? _groups.add(g) : _groups.remove(g)),
                  title: Text(
                    [dataGroupName(l, g), if (sizes?[g] case final s? when s > 0) formatBytes(s)].join(' · '),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_help(l, g)),
                      if (g == DataGroup.models && widget.modelsApart != null)
                        Text(l.dataGroupModelsApart(widget.modelsApart!)),
                      if (_existing.contains(g) && _groups.contains(g))
                        Text(l.dataGroupExisting, style: TextStyle(color: theme.colorScheme.tertiary)),
                    ],
                  ),
                ),
              if (Platform.isAndroid && _groups.contains(DataGroup.history) && changing.contains(DataGroup.history))
                Text(l.dataGroupsHistoryAndroid, style: small?.copyWith(color: theme.colorScheme.error)),
              const SizedBox(height: 8),
              Text(
                changing.isEmpty ? l.dataGroupsNothing : l.dataGroupsCopy(bytes == null ? '…' : formatBytes(bytes)),
                key: const ValueKey('data-groups-total'),
                style: small,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          key: const ValueKey('data-folder-confirm'),
          onPressed: changing.isEmpty || noFolder ? null : _apply,
          child: Text(l.dataGroupsApply),
        ),
      ],
    );
  }
}

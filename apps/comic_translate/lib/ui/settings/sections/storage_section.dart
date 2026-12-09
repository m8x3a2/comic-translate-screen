/// Settings → Storage (the owner's wishes of 2026-12-10: "a section of its
/// own with all the details"; "a folder of my own for each group"; "a
/// button to put the chosen ones back"; "clear any group"): how much the
/// program keeps and how much room is left, each group with its size and
/// folder, moved or cleared from its menu, several at once when ticked.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../services/data_folder.dart';
import '../../../services/disk_space.dart';
import '../../../services/models_move.dart';
import '../../../state/app_state.dart';
import '../../common/labels.dart';
import '../../shell_full/main_screen.dart' show showInExplorer;
import '../data_cleanup.dart' show showDataCleanup;
import '../settings_controls.dart';
import '../settings_section.dart';
import '../storage_actions.dart';

class StorageSection extends ConsumerStatefulWidget {
  const StorageSection({super.key});

  @override
  ConsumerState<StorageSection> createState() => _StorageSectionState();
}

class _StorageSectionState extends ConsumerState<StorageSection> {
  Map<DataGroup, int>? _sizes;
  final _free = <String, int?>{};
  bool? _access;
  final _ticked = <DataGroup>{};

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Sizes, room and access: read again after each clean-up.
  Future<void> _load() async {
    final paths = ref.read(servicesProvider).paths;
    try {
      final sizes = await groupSizes(paths, keep: keptModels(ref));
      if (mounted) setState(() => _sizes = sizes);
    } on Object {
      if (mounted) setState(() => _sizes = const {});
    }
    for (final folder in {paths.root.path, ...paths.folders}) {
      final free = await freeBytes(folder);
      if (mounted) setState(() => _free[folder] = free);
    }
    if (Platform.isAndroid) {
      final access = await hasAllFilesAccess();
      if (mounted) setState(() => _access = access);
    }
  }

  Future<void> _after(Future<void> Function() action) async {
    await action();
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final paths = ref.watch(servicesProvider).paths;
    final modelsApart = ref.watch(settingsProvider.select((s) => s.modelsDir));
    final sizes = _sizes;
    final total = sizes?.values.fold(0, (a, b) => a + b);
    final desktop = !Platform.isAndroid && !Platform.isIOS;
    final small = theme.textTheme.bodySmall;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.storageHint, style: small),
        const SizedBox(height: 12),
        SettingsGroup(
          title: l.storageSpace,
          children: [
            Text(
              total == null ? l.storageUsed('…') : l.storageUsed(formatBytes(total)),
              key: const ValueKey('storage-used'),
            ),
            if (_free[paths.root.path] case final free?) Text(l.storageFree(formatBytes(free))),
            if (Platform.isAndroid && _access != null)
              Row(
                children: [
                  Expanded(child: Text(_access! ? l.storageAccessYes : l.storageAccessNo, style: small)),
                  if (!_access!)
                    TextButton(
                      onPressed: () => _after(() async => askAllFilesAccess()),
                      child: Text(l.dataFolderGiveAccess),
                    ),
                ],
              ),
          ],
        ),
        SettingsGroup(
          title: l.dataWhereTitle,
          children: [
            for (final g in DataGroup.values)
              _GroupCard(
                group: g,
                paths: paths,
                size: sizes?[g],
                modelsApart: g == DataGroup.models && modelsApart.isNotEmpty ? modelsApart : null,
                ticked: _ticked.contains(g),
                onTick: (v) => setState(() => v ? _ticked.add(g) : _ticked.remove(g)),
                onMove: () => _after(() => moveGroups(context, ref, {g})),
                onHome: () => _after(() => moveGroups(context, ref, {g}, target: '')),
                onClear: () => _after(() => clearGroup(context, ref, g)),
              ),
            if (_ticked.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(l.storageSelected(_ticked.length)),
                    FilledButton.tonalIcon(
                      key: const ValueKey('storage-move-ticked'),
                      icon: const Icon(Icons.drive_file_move_outlined),
                      label: Text(l.storageMoveSelected),
                      onPressed: () => _after(() => moveGroups(context, ref, {..._ticked})),
                    ),
                    if (_ticked.any(paths.moved.contains))
                      OutlinedButton.icon(
                        key: const ValueKey('storage-home-ticked'),
                        icon: const Icon(Icons.home_outlined),
                        label: Text(l.storageHomeSelected),
                        onPressed: () => _after(() => moveGroups(context, ref, {..._ticked}, target: '')),
                      ),
                  ],
                ),
              ),
          ],
        ),
        SettingsGroup(
          title: l.storageFolders,
          children: [
            _FolderLine(
              title: l.dataFolderProgram,
              path: paths.root.path,
              groups: [
                for (final g in DataGroup.values)
                  if (!paths.moved.contains(g)) dataGroupName(l, g),
              ],
              free: _free[paths.root.path],
              open: desktop,
            ),
            for (final folder in paths.folders)
              _FolderLine(
                title: l.dataFolderMine,
                path: folder,
                groups: [
                  for (final g in DataGroup.values)
                    if (paths.places[g] == folder) dataGroupName(l, g),
                ],
                free: _free[folder],
                open: desktop,
              ),
            if (modelsApart.isNotEmpty)
              _FolderLine(
                title: l.dataWhereApart,
                path: modelsApart,
                groups: [l.dataGroupModels],
                free: null,
                open: desktop,
              ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (paths.chosen)
              OutlinedButton.icon(
                key: const ValueKey('storage-all-home'),
                icon: const Icon(Icons.home_outlined),
                label: Text(l.storageAllHome),
                onPressed: () => _after(() => moveGroups(context, ref, paths.moved, target: '')),
              ),
            OutlinedButton.icon(
              icon: const Icon(Icons.cleaning_services_outlined),
              label: Text(l.storageMoreCleanup),
              onPressed: () => _after(() => showDataCleanup(context, ref)),
            ),
          ],
        ),
      ],
    );
  }
}

/// One group: tick, name and size, where it is, what is in it, its menu.
class _GroupCard extends StatelessWidget {
  const _GroupCard({
    required this.group,
    required this.paths,
    required this.size,
    required this.modelsApart,
    required this.ticked,
    required this.onTick,
    required this.onMove,
    required this.onHome,
    required this.onClear,
  });

  final DataGroup group;
  final AppPaths paths;
  final int? size;

  /// The models folder set apart, for the models.
  final String? modelsApart;
  final bool ticked;
  final ValueChanged<bool> onTick;
  final VoidCallback onMove;
  final VoidCallback onHome;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final apart = modelsApart != null;
    final moved = paths.moved.contains(group);
    final missing = paths.unreachable[group];
    final where = apart
        ? l.storageGroupModelsApart(modelsApart!)
        : moved
        ? l.storageGroupIn(paths.places[group]!)
        : l.storageGroupHome;
    final desktop = !Platform.isAndroid && !Platform.isIOS;
    final key = group.name;
    return Card.outlined(
      key: ValueKey('storage-group-$key'),
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 0, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(
              key: ValueKey('storage-tick-$key'),
              value: ticked,
              onChanged: apart ? null : (v) => onTick(v ?? false),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(moved || apart ? Icons.folder_shared_outlined : Icons.folder_outlined, size: 18),
                        const SizedBox(width: 6),
                        Flexible(child: Text(dataGroupName(l, group), style: theme.textTheme.titleSmall)),
                        const SizedBox(width: 8),
                        Text(size == null ? '…' : formatBytes(size!), style: small),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(where, key: ValueKey('storage-where-$key'), style: small),
                    Text(dataGroupHelp(l, group), style: small?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                    if (missing != null)
                      Text(l.storageUnreachable(missing), style: small?.copyWith(color: theme.colorScheme.error)),
                  ],
                ),
              ),
            ),
            MenuAnchor(
              menuChildren: [
                if (!apart) ...[
                  MenuItemButton(
                    key: ValueKey('storage-move-$key'),
                    leadingIcon: const Icon(Icons.drive_file_move_outlined),
                    onPressed: onMove,
                    child: Text(l.storageMove),
                  ),
                  if (moved)
                    MenuItemButton(
                      key: ValueKey('storage-home-$key'),
                      leadingIcon: const Icon(Icons.home_outlined),
                      onPressed: onHome,
                      child: Text(l.storageMoveHome),
                    ),
                ] else
                  MenuItemButton(
                    leadingIcon: const Icon(Icons.memory),
                    onPressed: () => SettingsJump.to(context, SettingsSection.models, l.settingsModels),
                    child: Text(l.storageGoModels),
                  ),
                if (desktop)
                  MenuItemButton(
                    leadingIcon: const Icon(Icons.folder_open_outlined),
                    onPressed: () => showInExplorer(apart ? modelsApart! : paths.folderOfGroup(group)),
                    child: Text(l.storageOpen),
                  ),
                const Divider(height: 8),
                MenuItemButton(
                  key: ValueKey('storage-clear-$key'),
                  leadingIcon: const Icon(Icons.delete_outline),
                  onPressed: onClear,
                  child: Text(l.storageClear),
                ),
              ],
              builder: (context, menu, _) => IconButton(
                key: ValueKey('storage-menu-$key'),
                tooltip: l.storageGroupMenu,
                icon: const Icon(Icons.more_vert),
                onPressed: () => menu.isOpen ? menu.close() : menu.open(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A folder of the data: which groups are in it, the room left, open.
class _FolderLine extends StatelessWidget {
  const _FolderLine({
    required this.title,
    required this.path,
    required this.groups,
    required this.free,
    required this.open,
  });

  final String title;
  final String path;
  final List<String> groups;
  final int? free;
  final bool open;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final small = Theme.of(context).textTheme.bodySmall;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.labelLarge),
                SelectableText(path, style: small),
                if (groups.isNotEmpty) Text(l.storageFolderHolds(groups.join(', ')), style: small),
                if (free != null) Text(l.storageFree(formatBytes(free!)), style: small),
              ],
            ),
          ),
          if (open)
            IconButton(
              tooltip: l.storageOpen,
              icon: const Icon(Icons.folder_open_outlined),
              onPressed: () => showInExplorer(path),
            ),
        ],
      ),
    );
  }
}

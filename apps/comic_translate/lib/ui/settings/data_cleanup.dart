/// "Clean up data…" (Settings → General; the owner's idea of 2026-11-20, "as
/// an uninstaller, choosing what goes"): what the program keeps on this
/// computer, with sizes; the chosen parts are deleted after a second
/// question. Nothing is chosen at first.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../state/app_state.dart';
import '../../state/worker_pool.dart';
import '../common/labels.dart';

/// A part of the data: what it is, its size, and how it goes.
class _Part {
  _Part(this.title, this.bytes, this.delete, {this.danger = false, this.model = false});

  final String title;
  final int bytes;
  final Future<void> Function() delete;

  /// Keys: asked about apart, never chosen by "everything".
  final bool danger;
  final bool model;
}

Future<int> _size(FileSystemEntity e) async {
  try {
    if (e is File) return await e.exists() ? await e.length() : 0;
    if (e is Directory && await e.exists()) {
      var n = 0;
      await for (final f in e.list(recursive: true, followLinks: false)) {
        if (f is File) n += await f.length();
      }
      return n;
    }
  } on FileSystemException {
    // Busy or gone: counted as nothing.
  }
  return 0;
}

/// Deletes [e]; files still open (today's log) stay, the rest goes.
Future<void> _remove(FileSystemEntity e) async {
  if (e is File) {
    try {
      if (await e.exists()) await e.delete();
    } on FileSystemException {
      // In use.
    }
    return;
  }
  if (e is! Directory || !await e.exists()) return;
  await for (final f in e.list(followLinks: false)) {
    if (f is Directory) {
      await _remove(f);
      try {
        await f.delete();
      } on FileSystemException {
        // Not empty: something in it is in use.
      }
    } else {
      await _remove(f);
    }
  }
}

Future<void> showDataCleanup(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final services = ref.read(servicesProvider);
  final paths = services.paths;
  final parts = <_Part>[];
  // Every model with files on disk (half-downloaded ones too).
  for (final spec in ModelCatalog.all) {
    final dir = services.models.dirOf(spec);
    final bytes = await _size(dir);
    if (bytes == 0) continue;
    parts.add(_Part(modelText(l, spec).$1, bytes, () => services.models.delete(spec), model: true));
  }
  Future<void> addPath(String title, FileSystemEntity e) async {
    final bytes = await _size(e);
    if (bytes > 0) parts.add(_Part(title, bytes, () => _remove(e)));
  }

  await addPath(l.cleanupLogs, paths.logs);
  await addPath(l.cleanupRuns, paths.runs);
  await addPath(l.cleanupReports, paths.reports);
  await addPath(l.cleanupCache, paths.cache);
  await addPath(l.cleanupScreenHistory, paths.screenHistoryFile);
  await addPath(l.cleanupTranslatorHistory, paths.historyFile);
  await addPath(l.cleanupUsage, paths.usageFile);
  await addPath(l.cleanupTemplates, paths.settingsTemplates);
  await addPath(l.cleanupFonts, paths.fonts);
  await addPath(l.cleanupIcon, paths.customIcon.parent);
  final keys = await services.secrets.keys();
  if (keys.isNotEmpty) {
    parts.add(
      _Part(l.cleanupKeys(keys.length), 0, () async {
        for (final k in keys) {
          await services.secrets.delete(k);
        }
      }, danger: true),
    );
  }
  if (!context.mounted) return;
  final chosen = await showDialog<Set<int>>(context: context, builder: (c) => _CleanupDialog(parts));
  if (chosen == null || chosen.isEmpty || !context.mounted) return;
  final total = chosen.fold<int>(0, (n, i) => n + parts[i].bytes);
  final sure = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.warning_amber_rounded),
      title: Text(l.cleanupSureTitle),
      content: Text(
        [l.cleanupSure(chosen.length, formatBytes(total)), for (final i in chosen) '• ${parts[i].title}'].join('\n'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c, false),
          child: Text(MaterialLocalizations.of(c).cancelButtonLabel),
        ),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.cleanupDelete)),
      ],
    ),
  );
  if (sure != true) return;
  // Models in use are let go first.
  if (chosen.any((i) => parts[i].model)) await ref.read(workerPoolProvider).unload();
  for (final i in chosen) {
    await parts[i].delete();
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l.cleanupDone(formatBytes(total))), showCloseIcon: true));
  }
}

class _CleanupDialog extends StatefulWidget {
  const _CleanupDialog(this.parts);

  final List<_Part> parts;

  @override
  State<_CleanupDialog> createState() => _CleanupDialogState();
}

class _CleanupDialogState extends State<_CleanupDialog> {
  final _chosen = <int>{};

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final parts = widget.parts;
    final total = _chosen.fold<int>(0, (n, i) => n + parts[i].bytes);
    Widget tile(int i) {
      final p = parts[i];
      return CheckboxListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        value: _chosen.contains(i),
        onChanged: (v) => setState(() => v == true ? _chosen.add(i) : _chosen.remove(i)),
        title: Text(p.title, style: p.danger ? TextStyle(color: theme.colorScheme.error) : null),
        subtitle: p.danger ? Text(l.cleanupKeysHelp) : null,
        secondary: p.bytes > 0 ? Text(formatBytes(p.bytes), style: theme.textTheme.bodySmall) : null,
      );
    }

    final models = [
      for (var i = 0; i < parts.length; i++)
        if (parts[i].model) i,
    ];
    final others = [
      for (var i = 0; i < parts.length; i++)
        if (!parts[i].model) i,
    ];
    return AlertDialog(
      icon: const Icon(Icons.cleaning_services_outlined),
      title: Text(l.cleanupTitle),
      content: SizedBox(
        width: 520,
        child: parts.isEmpty
            ? Text(l.cleanupNothing)
            : ListView(
                shrinkWrap: true,
                children: [
                  Text(l.cleanupIntro, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 8),
                  if (models.isNotEmpty) ...[
                    Text(l.cleanupModels, style: theme.textTheme.titleSmall),
                    for (final i in models) tile(i),
                    const Divider(),
                  ],
                  for (final i in others) tile(i),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => setState(() {
            _chosen
              ..clear()
              ..addAll([
                for (var i = 0; i < parts.length; i++)
                  if (!parts[i].danger) i,
              ]);
          }),
          child: Text(l.cleanupAll),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: _chosen.isEmpty ? null : () => Navigator.pop(context, {..._chosen}),
          child: Text(l.cleanupNext(formatBytes(total))),
        ),
      ],
    );
  }
}

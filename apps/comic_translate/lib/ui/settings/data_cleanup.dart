/// "Clean up data…" (Settings → General; the owner's idea of 2026-11-20, "as
/// an uninstaller, choosing what goes"): what the program keeps on this
/// computer, with sizes; the chosen parts are deleted after a second
/// question. Nothing is chosen at first. Beside it (2026-12-04): "Clear the
/// models…" and "Delete the program…" (with the models or keeping them).
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../l10n/app_localizations.dart';
import '../../services/uninstall.dart';
import '../../state/app_state.dart';
import '../../web_chat/web_chat_provider.dart';
import '../../state/worker_pool.dart';
import '../common/labels.dart';
import 'backup_offer.dart';

/// A part of the data: what it is, its size, and how it goes.
class _Part {
  _Part(this.title, this.bytes, this.delete, {this.danger = false, this.important = false});

  final String title;
  final int bytes;
  final Future<void> Function() delete;

  /// Keys: asked about apart, never chosen by "everything".
  final bool danger;

  /// What a copy of the settings can keep (the keys, the recipes, the
  /// templates, the sign-ins): a copy is offered before it goes.
  final bool important;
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
  // The models have a button of their own ("Clear the models…").
  Future<void> addPath(String title, FileSystemEntity e, {bool important = false}) async {
    final bytes = await _size(e);
    if (bytes > 0) parts.add(_Part(title, bytes, () => _remove(e), important: important));
  }

  await addPath(l.cleanupLogs, paths.logs);
  await addPath(l.cleanupRuns, paths.runs);
  await addPath(l.cleanupReports, paths.reports);
  await addPath(l.cleanupCache, paths.cache);
  await addPath(l.cleanupScreenHistory, paths.screenHistoryFile);
  await addPath(l.cleanupTranslatorHistory, paths.historyFile);
  await addPath(l.cleanupUsage, paths.usageFile);
  await addPath(l.cleanupTemplates, paths.settingsTemplates, important: true);
  await addPath(l.cleanupFonts, paths.fonts);
  await addPath(l.cleanupIcon, paths.customIcon.parent);
  await addPath(l.cleanupChats, Directory(p.join(paths.root.path, 'chats')));
  await addPath(l.cleanupExchange, Directory(p.join(paths.root.path, 'exchange')));
  await addPath(l.cleanupAutosave, Directory(p.join(paths.root.path, 'autosave')));
  final host = ref.read(webChatHostProvider);
  await addPath(l.cleanupWebFiles, host.recipesDir, important: true);
  await addPath(l.cleanupWebFiles, Directory(p.join(host.root.path, 'ai_packages')));
  // The sign-ins: the profiles' folders on Windows; Android keeps them in
  // the WebView's own storage (no size to tell).
  final signIns = await _size(Directory(p.join(host.root.path, 'profiles')));
  parts.add(
    _Part(l.cleanupSignIns, signIns, () async {
      for (final profile in WebProfile.values) {
        try {
          await host.resetProfile(profile);
        } on Object {
          // "Clean" shares "Mine"'s profile on an old WebView: wiped with it.
        }
      }
    }, important: true),
  );
  final keys = await services.secrets.keys();
  if (keys.isNotEmpty) {
    parts.add(
      _Part(
        l.cleanupKeys(keys.length),
        0,
        () async {
          for (final k in keys) {
            await services.secrets.delete(k);
          }
        },
        danger: true,
        important: true,
      ),
    );
  }
  if (!context.mounted) return;
  final chosen = await showDialog<Set<int>>(context: context, builder: (c) => _CleanupDialog(parts));
  if (chosen == null || chosen.isEmpty || !context.mounted) return;
  // Important data: the warning, and a copy of the settings offered first.
  if (chosen.any((i) => parts[i].important) && !await offerBackup(context, ref, uninstall: false)) return;
  if (!context.mounted) return;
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
        subtitle: p.danger ? Text(Platform.isAndroid ? l.cleanupKeysHelpAndroid : l.cleanupKeysHelp) : null,
        secondary: p.bytes > 0 ? Text(formatBytes(p.bytes), style: theme.textTheme.bodySmall) : null,
      );
    }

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
                  for (var i = 0; i < parts.length; i++) tile(i),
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

/// "Clear the models…": every downloaded model (half-downloaded ones too)
/// goes after one question; they can be downloaded again.
Future<void> showModelsCleanup(BuildContext context, WidgetRef ref) async {
  final l = AppLocalizations.of(context);
  final services = ref.read(servicesProvider);
  final found = <ModelSpec>[];
  var total = 0;
  for (final spec in ModelCatalog.all) {
    final bytes = await _size(services.models.dirOf(spec));
    if (bytes == 0) continue;
    found.add(spec);
    total += bytes;
  }
  if (!context.mounted) return;
  if (found.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.modelsCleanupNone)));
    return;
  }
  final sure = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      icon: const Icon(Icons.warning_amber_rounded),
      title: Text(l.modelsCleanupTitle),
      content: SizedBox(
        width: 480,
        child: Text(
          [
            l.modelsCleanupBody('${found.length}', formatBytes(total)),
            for (final spec in found) '• ${modelText(l, spec).$1}',
          ].join('\n'),
        ),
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
  await ref.read(workerPoolProvider).unload();
  for (final spec in found) {
    try {
      await services.models.delete(spec);
    } on FileSystemException catch (e, st) {
      services.appLog.error('models_cleanup_failed', e, st, {'model': spec.id});
    }
  }
  services.appLog.info('models_cleanup', {'models': found.length, 'bytes': total});
  if (context.mounted) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l.modelsCleanupDone(formatBytes(total))), showCloseIcon: true));
  }
}

/// "Delete the program…": with the models or keeping them (see
/// `services/uninstall.dart`).
Future<void> showUninstall(BuildContext context, WidgetRef ref) async {
  final keep = await showDialog<bool>(context: context, builder: (c) => const _UninstallDialog());
  if (keep == null || !context.mounted) return;
  // Everything goes: the warning, and a copy of the settings offered first.
  if (!await offerBackup(context, ref, uninstall: true) || !context.mounted) return;
  final services = ref.read(servicesProvider);
  services.appLog.info('uninstall', {'keep_models': keep});
  await ref.read(workerPoolProvider).unload();
  final host = ref.read(webChatHostProvider);
  if (Platform.isWindows) {
    // Its windows closed: the profiles' folders are let go.
    await host.dispose();
    await uninstallOnWindows(
      paths: services.paths,
      secrets: services.secrets,
      modelsRoot: services.models.root,
      keepModels: keep,
    );
    exit(0);
  }
  if (!Platform.isAndroid) return;
  // With the models: nothing goes before the system's dialog (a cancel there
  // loses nothing). Keeping them: everything else goes first, agreed to apart
  // in the dialog.
  if (keep) {
    for (final profile in WebProfile.values) {
      try {
        await host.resetProfile(profile);
      } on Object {
        // "Clean" shares "Mine"'s profile on an old WebView: wiped with it.
      }
    }
    await clearAllButModels(services.paths.root, services.secrets, modelsRoot: services.models.root.path);
  }
  await uninstallOnAndroid();
}

class _UninstallDialog extends StatefulWidget {
  const _UninstallDialog();

  @override
  State<_UninstallDialog> createState() => _UninstallDialogState();
}

class _UninstallDialogState extends State<_UninstallDialog> {
  var _keep = false;

  /// Android, keeping the models: the user agreed that everything else goes
  /// before the system's dialog.
  var _clearFirst = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final exeDir = p.dirname(Platform.resolvedExecutable);
    return AlertDialog(
      icon: const Icon(Icons.delete_forever_outlined),
      title: Text(l.uninstallTitle),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: RadioGroup<bool>(
            groupValue: _keep,
            onChanged: (v) => setState(() => _keep = v ?? false),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                RadioListTile<bool>(
                  contentPadding: EdgeInsets.zero,
                  value: false,
                  title: Text(l.uninstallWithModels),
                  subtitle: Text(l.uninstallWithModelsHelp),
                ),
                RadioListTile<bool>(
                  contentPadding: EdgeInsets.zero,
                  value: true,
                  title: Text(l.uninstallKeepModels),
                  subtitle: Text(l.uninstallKeepModelsHelp),
                ),
                const SizedBox(height: 8),
                if (Platform.isWindows) ...[
                  Text(l.uninstallWindowsSteps, style: small),
                  if (packageEntries(exeDir) == null) ...[
                    const SizedBox(height: 4),
                    Text(l.uninstallWindowsByHand, style: small),
                  ],
                ],
                if (Platform.isAndroid && !_keep) Text(l.uninstallAndroidPlain, style: small),
                if (Platform.isAndroid && _keep) ...[
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _clearFirst,
                    onChanged: (v) => setState(() => _clearFirst = v ?? false),
                    title: Text(l.uninstallAndroidClearFirst, style: TextStyle(color: theme.colorScheme.error)),
                  ),
                  Text(l.uninstallAndroidKeep, style: small),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: theme.colorScheme.error),
          onPressed: Platform.isAndroid && _keep && !_clearFirst ? null : () => Navigator.pop(context, _keep),
          child: Text(Platform.isAndroid && _keep ? l.uninstallClearAndDelete : l.uninstallConfirm),
        ),
      ],
    );
  }
}

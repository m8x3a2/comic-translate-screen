/// "Export models…": which downloaded models go into one ZIP, then where it
/// goes (a computer: a place to save; a phone: the share list — Files,
/// Telegram…). "Import from disk" takes the ZIP back on any device.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../services/share_files.dart';
import '../../state/app_state.dart';
import '../common/labels.dart';

/// Opens the export for the [installed] models.
Future<void> showModelsExport(BuildContext context, List<ModelSpec> installed) =>
    showDialog<void>(context: context, builder: (_) => _ModelsExportDialog(installed));

class _ModelsExportDialog extends ConsumerStatefulWidget {
  const _ModelsExportDialog(this.installed);

  final List<ModelSpec> installed;

  @override
  ConsumerState<_ModelsExportDialog> createState() => _ModelsExportDialogState();
}

class _ModelsExportDialogState extends ConsumerState<_ModelsExportDialog> {
  late final _picked = {for (final m in widget.installed) m.id};

  /// Files written while exporting (null: not exporting).
  int? _done;
  int _total = 0;
  String? _note;

  List<ModelSpec> get _specs => [
    for (final m in widget.installed)
      if (_picked.contains(m.id)) m,
  ];

  Future<void> _export() async {
    final l = context.l10n;
    final services = ref.read(servicesProvider);
    final specs = _specs;
    final files = modelExportFiles(services.models, specs);
    if (files.isEmpty) return;
    final name = modelExportName(specs);
    String out;
    if (Platform.isAndroid) {
      // The app's own folder first, then the share list saves or sends it.
      final dir = Directory(p.join(services.paths.cache.path, 'model_export'));
      if (dir.existsSync()) await dir.delete(recursive: true);
      await dir.create(recursive: true);
      out = p.join(dir.path, name);
    } else {
      final place = await getSaveLocation(
        suggestedName: name,
        acceptedTypeGroups: [
          const XTypeGroup(label: 'ZIP', extensions: ['zip']),
        ],
      );
      if (place == null) return;
      out = place.path;
    }
    setState(() {
      _done = 0;
      _total = files.length;
      _note = null;
    });
    final log = services.appLog;
    log.info('models_export_start', {
      'models': [for (final s in specs) s.id],
      'files': files.length,
    });
    try {
      await writeModelsZip(
        files,
        out,
        onFile: (n) {
          if (mounted) setState(() => _done = n);
        },
      );
      log.info('models_export_end', {'bytes': File(out).lengthSync()});
      if (Platform.isAndroid) {
        await shareFiles([out], title: l.modelsExportTitle);
        if (mounted) setState(() => _note = l.modelsExportShared);
      } else if (mounted) {
        setState(() => _note = l.modelsExportSaved(out));
      }
    } catch (e, st) {
      log.error('models_export_failed', e, st);
      // The first line only: the rest is a trace for the log, not for the
      // person (the phone showed a screenful of widget names, 2026-12-08).
      if (mounted) setState(() => _note = l.modelsExportFailed('$e'.split('\n').first));
    } finally {
      if (mounted) setState(() => _done = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final busy = _done != null;
    final bytes = _specs.fold<int>(0, (a, s) => a + s.totalSize);
    return AlertDialog(
      title: Text(l.modelsExportTitle),
      scrollable: true,
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l.modelsExportHelp, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            for (final m in widget.installed)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: _picked.contains(m.id),
                onChanged: busy ? null : (v) => setState(() => v! ? _picked.add(m.id) : _picked.remove(m.id)),
                title: Text(modelText(l, m).$1),
                subtitle: Text(formatBytes(m.totalSize)),
              ),
            const SizedBox(height: 8),
            Text(l.modelsExportTotal(formatBytes(bytes)), style: theme.textTheme.bodyMedium),
            if (busy) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(value: _total == 0 ? null : _done! / _total),
              const SizedBox(height: 4),
              Text(l.modelsExportProgress(_done!, _total), style: theme.textTheme.bodySmall),
            ],
            if (_note != null) ...[
              const SizedBox(height: 8),
              SelectableText(_note!, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: busy ? null : () => Navigator.pop(context), child: Text(l.close)),
        FilledButton.icon(
          key: const ValueKey('models-export-go'),
          onPressed: busy || _picked.isEmpty ? null : _export,
          icon: const Icon(Icons.archive_outlined),
          label: Text(l.modelsExportGo),
        ),
      ],
    );
  }
}

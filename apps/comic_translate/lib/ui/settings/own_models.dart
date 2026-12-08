/// "Own models (GGUF)" in Models (the owner's wish, 2026-12-08): a GGUF file
/// of llama.cpp brought in with "Import from disk" is listed here; "Use for
/// translation" makes it the offline translator's level "Own model".
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart' show offlineLlmAvailable, customLevel, retiredLlmModels;
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../state/app_state.dart';
import '../common/help_dialog.dart';
import '../common/labels.dart';
import 'settings_controls.dart' show SettingsGroup;

class OwnModels extends ConsumerStatefulWidget {
  const OwnModels({super.key});

  @override
  ConsumerState<OwnModels> createState() => _OwnModelsState();
}

class _OwnModelsState extends ConsumerState<OwnModels> {
  List<File> _files = const [];

  @override
  void initState() {
    super.initState();
    _read();
  }

  void _read() => setState(() => _files = ref.read(servicesProvider).models.customModels());

  Future<void> _use(File f) async {
    await ref.read(settingsProvider.notifier).change((s) {
      s.translator = 'opus_mt';
      s.plugins['opus_mt'] = {...?s.plugins['opus_mt'], 'level': customLevel, 'custom_model': p.basename(f.path)};
    });
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.ownModelUsed(p.basename(f.path)))));
    }
  }

  Future<void> _delete(File f) async {
    final l = context.l10n;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(l.ownModelDeleteAsk(p.basename(f.path))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.delete)),
        ],
      ),
    );
    if (ok != true) return;
    await f.delete();
    _read();
  }

  @override
  Widget build(BuildContext context) {
    if (!offlineLlmAvailable) return const SizedBox.shrink();
    final l = context.l10n;
    final theme = Theme.of(context);
    final current = ref.watch(settingsProvider.select((s) => s.pluginValues('opus_mt')['custom_model']));
    return SettingsGroup(
      title: l.ownModelsTitle,
      children: [
        Text(l.ownModelsHelp, style: theme.textTheme.bodySmall),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => showHelp(context, HelpTopic.ownModels),
            icon: const Icon(Icons.help_outline, size: 18),
            label: Text(l.ownModelsHowTo),
          ),
        ),
        if (_files.isEmpty) Text(l.ownModelsNone, style: theme.textTheme.bodySmall),
        for (final f in _files)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(p.basename(f.path) == current ? Icons.check_circle : Icons.memory_outlined),
            title: Text(p.basename(f.path)),
            subtitle: Text(formatBytes(f.lengthSync())),
            trailing: Wrap(
              spacing: 4,
              children: [
                TextButton(onPressed: () => _use(f), child: Text(l.ownModelUse)),
                IconButton(tooltip: l.delete, onPressed: () => _delete(f), icon: const Icon(Icons.delete_outline)),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _read,
            icon: const Icon(Icons.refresh, size: 18),
            label: Text(l.ownModelsRefresh),
          ),
        ),
      ],
    );
  }
}

/// The GGUF files this device can translate with as "Own model": those
/// imported (by file name) and models of the catalogue no longer offered that
/// are still here (by full path), as (value, shown name, size).
List<(String, String, int)> ownModelChoices(ModelManager models) => [
  for (final f in models.customModels()) (p.basename(f.path), p.basename(f.path), f.lengthSync()),
  for (final spec in retiredLlmModels)
    if (models.fileOf(spec, spec.files.first.name) case final f when f.existsSync())
      (f.path, spec.displayName, f.lengthSync()),
];

/// "Own model" of the offline translator: picked from the files on this
/// device (it was a text field to type a file name into, 2026-12-08), or on
/// a computer any GGUF file chosen on the disk.
class OwnModelPicker extends ConsumerWidget {
  const OwnModelPicker({super.key, required this.value, required this.label, this.help, required this.onChanged});

  final String value;
  final String label;
  final String? help;
  final ValueChanged<String> onChanged;

  Future<void> _browse() async {
    final file = await openFile(
      acceptedTypeGroups: [
        const XTypeGroup(label: 'GGUF', extensions: ['gguf']),
      ],
    );
    if (file != null) onChanged(file.path);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final choices = ownModelChoices(ref.watch(servicesProvider).models);
    final known = {for (final c in choices) c.$1};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<String>(
          key: const ValueKey('opus_mt.custom_model'),
          initialValue: value.isEmpty ? null : value,
          isExpanded: true,
          decoration: InputDecoration(labelText: label, helperText: help, helperMaxLines: 4),
          hint: Text(choices.isEmpty ? l.ownModelsNone : l.ownModelPick),
          items: [
            for (final (v, name, size) in choices)
              DropdownMenuItem(value: v, child: Text('$name · ${formatBytes(size)}', overflow: TextOverflow.ellipsis)),
            // Set elsewhere (another device, a path typed before): kept.
            if (value.isNotEmpty && !known.contains(value))
              DropdownMenuItem(value: value, child: Text(p.basename(value), overflow: TextOverflow.ellipsis)),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
        if (Platform.isWindows || Platform.isLinux || Platform.isMacOS)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _browse,
              icon: const Icon(Icons.folder_open, size: 18),
              label: Text(l.ownModelBrowse),
            ),
          ),
      ],
    );
  }
}

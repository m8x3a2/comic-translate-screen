/// "Own models (GGUF)" in Models (the owner's wish, 2026-12-08): a GGUF file
/// of llama.cpp brought in with "Import from disk" is listed here; "Use for
/// translation" makes it the offline translator's level "Own model".
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart' show offlineLlmAvailable, customLevel;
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

/// A copy of the settings offered before data is deleted (the owner's
/// wish of 2026-12-05: important data, the user is warned first): the
/// settings, own servers, interface, recipes and profiles into a file of
/// "Export and import"; the keys too under a password; the sign-ins never
/// (they stay a box of "Export and import").
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_info.dart';
import '../../l10n/app_localizations.dart';
import '../../services/user_files.dart';
import '../../state/app_state.dart';
import '../../state/transfer.dart';
import '../../web_chat/web_chat_provider.dart';

/// The parts a copy before deleting carries (the keys apart: under a
/// password only).
const backupParts = {
  TransferPart.comic,
  TransferPart.screen,
  TransferPart.servers,
  TransferPart.recipes,
  TransferPart.interface,
};

/// Saves a file: its name and bytes; where it went, null when the user
/// cancelled.
typedef BackupSaver = Future<String?> Function(String name, List<int> bytes);

/// The warning before deleting, with the copy offered. True: go on (a copy
/// saved, or "Without a copy"); false: cancelled (a save given up too).
/// [uninstall]: the whole program goes (else data chosen in "Clear data").
Future<bool> offerBackup(BuildContext context, WidgetRef ref, {required bool uninstall, BackupSaver? save}) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final go = await showDialog<bool>(
    context: context,
    builder: (c) => _BackupOffer(
      uninstall: uninstall,
      save: (password) async {
        final text = await _backupText(ref, password);
        final now = DateTime.now();
        String two(int v) => '$v'.padLeft(2, '0');
        final name = 'comic-translate-copy-${now.year}${two(now.month)}${two(now.day)}$transferExtension';
        final bytes = utf8.encode(text);
        final where = save != null
            ? await save(name, bytes)
            : await saveUserFile(
                name: name,
                extension: transferExtension.substring(1),
                label: l.settingsTransfer,
                bytes: bytes,
              );
        if (where != null) messenger?.showSnackBar(SnackBar(content: Text(l.backupSaved(where)), showCloseIcon: true));
        return where != null;
      },
    ),
  );
  return go ?? false;
}

/// The file of a copy: [backupParts], and the keys when [password] is set.
Future<String> _backupText(WidgetRef ref, String password) async {
  final services = ref.read(servicesProvider);
  final settings = ref.read(settingsProvider);
  final host = ref.read(webChatHostProvider);
  final keys = password.isNotEmpty;
  return encodeTransfer(
    settings: settings,
    parts: {...backupParts, if (keys) TransferPart.keys},
    registry: services.registry,
    secrets: keys ? await readAllSecrets(services.secrets) : const {},
    recipes: await readRecipes(host.recipesDir, settings, library: host.library.dir),
    password: password,
    program: '${AppInfo.name} ${AppInfo.version}',
  );
}

class _BackupOffer extends StatefulWidget {
  const _BackupOffer({required this.uninstall, required this.save});

  final bool uninstall;

  /// Makes and saves the copy (the password, maybe empty); whether it was
  /// saved.
  final Future<bool> Function(String password) save;

  @override
  State<_BackupOffer> createState() => _BackupOfferState();
}

class _BackupOfferState extends State<_BackupOffer> {
  final _password = TextEditingController();
  var _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final password = _password;
    return AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: theme.colorScheme.error),
      title: Text(l.backupOfferTitle),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(widget.uninstall ? l.backupOfferUninstall : l.backupOfferClear),
              const SizedBox(height: 8),
              Text(l.backupOfferWhat, style: theme.textTheme.bodySmall),
              const SizedBox(height: 8),
              TextField(
                key: const ValueKey('backup/password'),
                controller: password,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: l.backupOfferPassword,
                  helperText: l.backupOfferPasswordHelp,
                  helperMaxLines: 3,
                  errorText: _error,
                  errorMaxLines: 3,
                ),
                onChanged: (_) => setState(() => _error = null),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        TextButton(
          key: const ValueKey('backup/without'),
          onPressed: _busy ? null : () => Navigator.pop(context, true),
          child: Text(l.backupOfferWithout),
        ),
        FilledButton.icon(
          key: const ValueKey('backup/save'),
          onPressed: _busy
              ? null
              : () async {
                  final text = password.text;
                  if (text.isNotEmpty && text.length < 6) {
                    setState(() => _error = l.backupPasswordShort);
                    return;
                  }
                  setState(() => _busy = true);
                  bool saved;
                  try {
                    saved = await widget.save(text);
                  } on Object catch (error) {
                    if (!mounted) return;
                    setState(() {
                      _busy = false;
                      _error = l.backupFailed('$error');
                    });
                    return;
                  }
                  if (!context.mounted) return;
                  setState(() => _busy = false);
                  // Saved: on to the deleting; given up: the choice again.
                  if (saved) Navigator.pop(context, true);
                },
          icon: const Icon(Icons.save_alt),
          label: Text(l.backupOfferSave),
        ),
      ],
    );
  }
}

/// Settings → "Export and import": what goes into a file and what is taken
/// from one, part by part (see `state/transfer.dart`). New in this project.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_info.dart';
import '../../services/user_files.dart';
import '../../state/app_state.dart';
import '../../state/settings_templates.dart';
import '../../state/transfer.dart';
import '../common/labels.dart';
import 'settings_controls.dart' show SettingsGroup;

/// The name of [part] and what it carries.
(String, String, IconData) transferPartLabel(BuildContext context, TransferPart part) {
  final l = context.l10n;
  return switch (part) {
    TransferPart.comic => (l.transferPartComic, l.transferPartComicHelp, Icons.auto_stories_outlined),
    TransferPart.screen => (l.transferPartScreen, l.transferPartScreenHelp, Icons.screenshot_monitor_outlined),
    TransferPart.servers => (l.transferPartServers, l.transferPartServersHelp, Icons.dns_outlined),
    TransferPart.keys => (l.transferPartKeys, l.transferPartKeysHelp, Icons.key_outlined),
    TransferPart.interface => (l.transferPartInterface, l.transferPartInterfaceHelp, Icons.tune),
    TransferPart.templates => (l.transferPartTemplates, l.transferPartTemplatesHelp, Icons.bookmarks_outlined),
  };
}

class TransferSection extends ConsumerStatefulWidget {
  const TransferSection({super.key});

  @override
  ConsumerState<TransferSection> createState() => _TransferSectionState();
}

class _TransferSectionState extends ConsumerState<TransferSection> {
  final _export = {...TransferPart.values}..remove(TransferPart.keys);

  /// The parts never in a file "to give to someone else".
  static const _private = {TransferPart.keys};
  final _password = TextEditingController();
  final _again = TextEditingController();

  /// A file is being made, chosen or read: nothing else starts meanwhile.
  bool _busy = false;
  String _message = '';
  bool _error = false;

  // The file being imported and what of it is chosen.
  TransferPackage? _package;
  final _import = <TransferPart>{};
  final _importPassword = TextEditingController();

  /// The passwords shown as typed (the eye by the field).
  bool _showPasswords = false;

  /// "To give to someone else": no keys, addresses without their user,
  /// query or fragment.
  bool _share = false;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    _importPassword.dispose();
    super.dispose();
  }

  void _say(String text, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _message = text;
      _error = error;
    });
    // A notice too: the line under the buttons was missed when the section
    // was scrolled (the owner, 2026-12-08: "show that it was imported").
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          showCloseIcon: true,
          backgroundColor: error ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }

  /// [work] alone, with the buttons locked from the start (the file picker
  /// included) to the end; any error is told here.
  Future<void> _locked(Future<void> Function() work) async {
    if (_busy) return;
    final failed = context.l10n.backupFailed;
    setState(() {
      _busy = true;
      _message = '';
    });
    try {
      await work();
    } on Object catch (e) {
      _say(failed('$e'), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() => _locked(() async {
    final l = context.l10n;
    if (_export.isEmpty) return _say(l.transferNothing, error: true);
    final parts = {..._export}..removeWhere((p) => _share && _private.contains(p));
    final keys = transferLocked(parts);
    if (keys && _password.text.length < 6) return _say(l.backupPasswordShort, error: true);
    if (keys && _password.text != _again.text) return _say(l.backupPasswordMismatch, error: true);
    final services = ref.read(servicesProvider);
    final settings = ref.read(settingsProvider);
    final text = await encodeTransfer(
      settings: settings,
      parts: parts,
      registry: services.registry,
      secrets: {if (parts.contains(TransferPart.keys)) ...await readAllSecrets(services.secrets)},
      password: keys ? _password.text : '',
      program: '${AppInfo.name} ${AppInfo.version}',
      share: _share,
      templates: parts.contains(TransferPart.templates)
          ? await listTemplates(services.paths.settingsTemplates)
          : const [],
    );
    final now = DateTime.now();
    String two(int v) => '$v'.padLeft(2, '0');
    final where = await saveUserFile(
      name: 'comic-translate-${now.year}${two(now.month)}${two(now.day)}$transferExtension',
      extension: transferExtension.substring(1),
      label: l.settingsTransfer,
      bytes: utf8.encode(text),
    );
    if (where != null) _say(l.backupSaved(where));
  });

  Future<void> _open() => _locked(() async {
    final l = context.l10n;
    final bytes = await openUserFile(
      extension: transferExtension.substring(1),
      // The backups of the build before are read too.
      more: [legacyBackupExtension.substring(1)],
      label: l.settingsTransfer,
    );
    if (bytes == null) return;
    final TransferPackage package;
    try {
      package = decodeTransfer(utf8.decode(bytes, allowMalformed: true));
    } on TransferFormatException {
      return _say(l.backupBadFile, error: true);
    }
    if (!mounted) return;
    setState(() {
      _package = package;
      _import
        ..clear()
        ..addAll(package.parts);
      _importPassword.clear();
    });
  });

  Future<void> _apply() => _locked(() async {
    final l = context.l10n;
    final package = _package;
    if (package == null) return;
    final chosen = _import.intersection(package.parts);
    if (chosen.isEmpty) return _say(l.transferNothing, error: true);
    var secrets = const <String, String>{};
    var opened = package;
    // A backup of the build before is locked whole; a new file, its keys.
    if (package.legacy != null || transferLocked(chosen)) {
      try {
        final unlocked = await unlockTransfer(package, _importPassword.text);
        opened = unlocked.package;
        // Only the keys (other old entries are not taken).
        if (chosen.contains(TransferPart.keys)) {
          secrets = {
            for (final e in unlocked.secrets.entries)
              if (!e.key.startsWith('signin:')) e.key: e.value,
          };
        }
      } on TransferPasswordException {
        return _say(l.backupWrongPassword, error: true);
      }
    }
    final services = ref.read(servicesProvider);
    final next = settingsWithTransfer(ref.read(settingsProvider), opened, chosen, services.registry);
    try {
      await applyTransfer(
        next: next,
        saveSettings: ref.read(settingsProvider.notifier).replace,
        store: services.secrets,
        secrets: secrets,
      );
    } on TransferRollbackException catch (e) {
      // Some of it stays as the file made it: told apart from a clean failure.
      if (e.keys.isNotEmpty) ref.read(credentialRevisionProvider.notifier).changed();
      return _say(l.transferRollbackFailed('${e.cause}', e.keys.join(', ')), error: true);
    }
    if (secrets.isNotEmpty) ref.read(credentialRevisionProvider.notifier).changed();
    // The templates join those here (one of the same name is replaced).
    if (chosen.contains(TransferPart.templates)) {
      for (final t in opened.templates) {
        await saveTemplate(services.paths.settingsTemplates, t.name, t.settings);
      }
      ref.read(settingsTemplatesRevisionProvider.notifier).changed();
    }
    if (!mounted) return;
    final names = [
      for (final part in TransferPart.values)
        if (chosen.contains(part)) transferPartLabel(context, part).$1,
    ];
    setState(() => _package = null);
    _say(l.transferApplied(names.join(', ')));
  });

  Widget _partTile(TransferPart part, Set<TransferPart> set, {bool enabled = true}) {
    final (name, help, icon) = transferPartLabel(context, part);
    return CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      value: set.contains(part),
      onChanged: !enabled || _busy ? null : (v) => setState(() => v == true ? set.add(part) : set.remove(part)),
      secondary: Icon(icon),
      title: Text(name),
      subtitle: Text(help),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final package = _package;
    Widget password(TextEditingController c, String label) => TextField(
      controller: c,
      obscureText: !_showPasswords,
      decoration: InputDecoration(
        labelText: label,
        suffixIcon: IconButton(
          tooltip: _showPasswords ? l.passwordHide : l.passwordShow,
          icon: Icon(_showPasswords ? Icons.visibility_off_outlined : Icons.visibility_outlined),
          onPressed: () => setState(() => _showPasswords = !_showPasswords),
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_message.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_message, style: small?.copyWith(color: _error ? theme.colorScheme.error : Colors.green)),
          ),
        SettingsGroup(
          title: l.transferExportTitle,
          children: [
            Text(l.transferExportHelp, style: small),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _export.length == TransferPart.values.length
                            ? _export.clear()
                            : _export.addAll(TransferPart.values);
                      }),
                child: Text(l.transferAll),
              ),
            ),
            for (final part in TransferPart.values)
              _partTile(part, _export, enabled: !(_share && _private.contains(part))),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _share,
              onChanged: _busy ? null : (v) => setState(() => _share = v),
              title: Text(l.transferShare),
              subtitle: Text(l.transferShareHelp),
            ),
            if (!_share && transferLocked(_export)) ...[
              Text(l.backupPasswordHelp, style: small),
              password(_password, l.backupPassword),
              password(_again, l.backupPasswordAgain),
              const SizedBox(height: 8),
            ],
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.icon(
                  onPressed: _busy ? null : _save,
                  icon: const Icon(Icons.file_upload_outlined),
                  label: Text(l.transferExport),
                ),
                if (_busy) const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              ],
            ),
          ],
        ),
        SettingsGroup(
          title: l.transferImportTitle,
          children: [
            Text(l.transferImportHelp, style: small),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _busy ? null : _open,
                icon: const Icon(Icons.file_open_outlined),
                label: Text(l.transferOpen),
              ),
            ),
            if (package != null) ...[
              if (package.program.isNotEmpty) Text(l.transferFrom(package.program), style: small),
              if (package.legacy != null) Text(l.transferLegacy, style: small),
              for (final part in TransferPart.values)
                if (package.parts.contains(part)) _partTile(part, _import),
              if (package.legacy != null || transferLocked(package.parts.intersection(_import)))
                password(_importPassword, l.backupPassword),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _busy ? null : _apply,
                    icon: const Icon(Icons.download_done),
                    label: Text(l.transferApply),
                  ),
                  TextButton(onPressed: _busy ? null : () => setState(() => _package = null), child: Text(l.cancel)),
                ],
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// Settings → "Export and import": what goes into a file and what is taken
/// from one, part by part (see `state/transfer.dart`). New in this project.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_info.dart';
import '../../services/user_files.dart';
import '../../state/app_state.dart';
import '../../state/transfer.dart';
import '../../web_chat/recipe_library.dart';
import '../../web_chat/web_chat_provider.dart';
import '../common/labels.dart';
import 'settings_screen.dart' show SettingsGroup;

/// The name of [part] and what it carries.
(String, String, IconData) transferPartLabel(BuildContext context, TransferPart part) {
  final l = context.l10n;
  return switch (part) {
    TransferPart.comic => (l.transferPartComic, l.transferPartComicHelp, Icons.auto_stories_outlined),
    TransferPart.screen => (l.transferPartScreen, l.transferPartScreenHelp, Icons.screenshot_monitor_outlined),
    TransferPart.servers => (l.transferPartServers, l.transferPartServersHelp, Icons.dns_outlined),
    TransferPart.keys => (l.transferPartKeys, l.transferPartKeysHelp, Icons.key_outlined),
    TransferPart.recipes => (l.transferPartRecipes, l.transferPartRecipesHelp, Icons.receipt_long_outlined),
    TransferPart.interface => (l.transferPartInterface, l.transferPartInterfaceHelp, Icons.tune),
  };
}

class TransferSection extends ConsumerStatefulWidget {
  const TransferSection({super.key});

  @override
  ConsumerState<TransferSection> createState() => _TransferSectionState();
}

class _TransferSectionState extends ConsumerState<TransferSection> {
  final _export = {...TransferPart.values}..remove(TransferPart.keys);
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
    final keys = !_share && _export.contains(TransferPart.keys);
    if (keys && _password.text.length < 6) return _say(l.backupPasswordShort, error: true);
    if (keys && _password.text != _again.text) return _say(l.backupPasswordMismatch, error: true);
    final services = ref.read(servicesProvider);
    final settings = ref.read(settingsProvider);
    final String text;
    try {
      text = await encodeTransfer(
        settings: settings,
        parts: {..._export}..removeWhere((p) => _share && p == TransferPart.keys),
        registry: services.registry,
        secrets: keys ? await readAllSecrets(services.secrets) : const {},
        recipes: _export.contains(TransferPart.recipes)
            ? await readRecipes(
                ref.read(webChatHostProvider).recipesDir,
                settings,
                library: ref.read(webChatHostProvider).library.dir,
              )
            : const {},
        password: keys ? _password.text : '',
        program: '${AppInfo.name} ${AppInfo.version}',
        share: _share,
      );
    } on TransferShareException catch (e) {
      return _say(l.transferShareBadRecipe(e.files.join(', ')), error: true);
    }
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
    if (package.legacy != null || chosen.contains(TransferPart.keys)) {
      try {
        final unlocked = await unlockTransfer(package, _importPassword.text);
        opened = unlocked.package;
        if (chosen.contains(TransferPart.keys)) secrets = unlocked.secrets;
      } on TransferPasswordException {
        return _say(l.backupWrongPassword, error: true);
      }
    }
    final services = ref.read(servicesProvider);
    final host = ref.read(webChatHostProvider);
    final next = settingsWithTransfer(ref.read(settingsProvider), opened, chosen, services.registry, host.recipesDir);
    try {
      await applyTransfer(
        next: next,
        saveSettings: ref.read(settingsProvider.notifier).replace,
        store: services.secrets,
        recipesDir: host.recipesDir,
        secrets: secrets,
        recipes: chosen.contains(TransferPart.recipes) ? opened.recipes : const {},
      );
    } on TransferRollbackException catch (e) {
      // Some of it stays as the file made it: told apart from a clean failure.
      if (e.keys.isNotEmpty) ref.read(credentialRevisionProvider.notifier).changed();
      return _say(l.transferRollbackFailed('${e.cause}', [...e.keys, ...e.recipes].join(', ')), error: true);
    }
    if (secrets.isNotEmpty) ref.read(credentialRevisionProvider.notifier).changed();
    // The recipes brought go into the library (every recipe of the other
    // library, chosen or not), with the editor's and the screen's choice of
    // them.
    if (chosen.contains(TransferPart.recipes)) host.library.addAllFrom(opened.recipes);
    final adopted = deepCopySettings(ref.read(settingsProvider));
    if (adoptRecipeFiles(adopted, host.library)) await ref.read(settingsProvider.notifier).replace(adopted);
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
              _partTile(part, _export, enabled: !(_share && part == TransferPart.keys)),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _share,
              onChanged: _busy ? null : (v) => setState(() => _share = v),
              title: Text(l.transferShare),
              subtitle: Text(l.transferShareHelp),
            ),
            if (!_share && _export.contains(TransferPart.keys)) ...[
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
              if (package.legacy != null ||
                  (package.parts.contains(TransferPart.keys) && _import.contains(TransferPart.keys)))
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

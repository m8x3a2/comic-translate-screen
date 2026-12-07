/// The program's language in Settings → General (the owner's wish of
/// 2026-12-06): English, Russian or a language of the user's own; "A file
/// to translate" (for a chat AI) and "Load a language".
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../services/user_files.dart';
import '../../state/app_state.dart';
import '../../state/ui_strings.dart';
import '../common/info_hint.dart';
import '../common/labels.dart';
import 'settings_controls.dart';

/// The own languages saved (read anew when one is loaded).
final ownLanguagesProvider = Provider<List<OwnLanguage>>(
  (ref) => ownLanguagesIn(ref.watch(servicesProvider).paths.languages),
);

/// The strings an own language lacks (new in the program since it was made).
final _missingProvider = FutureProvider.family<Set<String>, OwnLanguage>(
  (ref, own) async => missingKeys(own, await builtInStrings(own.base)),
);

/// Names of the built-in languages in themselves.
const builtInLanguageNames = {'en': 'English', 'ru': 'Русский'};

class LanguageChoice extends ConsumerWidget {
  const LanguageChoice({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final s = ref.watch(settingsProvider);
    final own = ref.watch(ownLanguagesProvider);
    final options = {...builtInLanguageNames, for (final o in own) ownLanguageSetting(o.code): o.name};
    final current = own.where((o) => ownLanguageSetting(o.code) == s.uiLanguage).firstOrNull;
    final missing = current == null ? null : ref.watch(_missingProvider(current));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsDropdown(
          label: l.uiLanguage,
          value: options.containsKey(s.uiLanguage) ? s.uiLanguage : 'en',
          options: options,
          onChanged: (v) => changeSettings(ref, (s) => s.uiLanguage = v),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            TextButton.icon(
              icon: const Icon(Icons.file_download_outlined),
              label: Text(l.languageTemplate),
              onPressed: () => _template(context),
            ),
            TextButton.icon(
              icon: const Icon(Icons.file_upload_outlined),
              label: Text(l.languageLoad),
              onPressed: () => _load(context, ref),
            ),
            if (current != null && (missing?.value?.isNotEmpty ?? false))
              TextButton.icon(
                icon: const Icon(Icons.playlist_add_outlined),
                label: Text(l.languageMissing('${missing!.value!.length}')),
                onPressed: () => _missing(context, current, missing.value!),
              ),
            InfoHint(l.languageOwnHelp),
          ],
        ),
      ],
    );
  }

  /// Saves the file a chat AI translates, from English or Russian.
  Future<void> _template(BuildContext context) async {
    final l = context.l10n;
    final from = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: Text(l.languageTemplateFrom),
        children: [
          for (final e in builtInLanguageNames.entries)
            SimpleDialogOption(onPressed: () => Navigator.pop(c, e.key), child: Text(e.value)),
        ],
      ),
    );
    if (from == null || !context.mounted) return;
    final text = languageTemplate(
      from: await builtInStrings(from),
      fromCode: from,
      other: await builtInStrings(from == 'en' ? 'ru' : 'en'),
    );
    if (!context.mounted) return;
    final saved = await saveUserFile(
      name: 'comic-translate-language-$from.json',
      extension: 'json',
      label: 'JSON',
      bytes: utf8.encode(text),
    );
    if (saved != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.languageTemplateSaved), showCloseIcon: true));
    }
  }

  /// The strings [own] lacks (new in the program), to translate and load.
  Future<void> _missing(BuildContext context, OwnLanguage own, Set<String> keys) async {
    final l = context.l10n;
    final text = languageTemplate(
      from: await builtInStrings(own.base),
      fromCode: own.base,
      other: await builtInStrings(own.base == 'en' ? 'ru' : 'en'),
      code: own.code,
      name: own.name,
      only: keys,
    );
    if (!context.mounted) return;
    final saved = await saveUserText(
      name: 'comic-translate-language-${own.code}-missing.json',
      extension: 'json',
      label: 'JSON',
      text: text,
      mime: 'application/json',
    );
    if (saved != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.languageTemplateSaved), showCloseIcon: true));
    }
  }

  /// Loads a translated file: checked, saved among the languages, chosen.
  Future<void> _load(BuildContext context, WidgetRef ref) async {
    final l = context.l10n;
    final bytes = await openUserFile(extension: 'json', label: 'JSON');
    if (bytes == null || !context.mounted) return;
    final bases = {for (final b in builtInLanguages) b: await builtInStrings(b)};
    if (!context.mounted) return;
    LanguageLoaded loaded;
    try {
      loaded = readLanguageFile(utf8.decode(bytes, allowMalformed: true), (b) => bases[b]!);
    } on LanguageFileException catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.languageLoadFailed('$e')), showCloseIcon: true));
      return;
    }
    // The same language loaded before: the file adds to it (a file of the
    // missing strings has only those).
    final earlier = ref.read(ownLanguagesProvider).where((o) => o.code == loaded.language.code).firstOrNull;
    if (earlier != null) loaded = mergeLanguage(earlier, loaded, bases[loaded.language.base]!);
    final dir = ref.read(servicesProvider).paths.languages..createSync(recursive: true);
    await File(p.join(dir.path, '${loaded.language.code}.json')).writeAsString(jsonEncode(loaded.language.toJson()));
    ref.invalidate(ownLanguagesProvider);
    await ref.read(settingsProvider.notifier).change((s) => s.uiLanguage = ownLanguageSetting(loaded.language.code));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l.languageLoaded(loaded.language.name, '${loaded.taken}', '${loaded.left}')),
          showCloseIcon: true,
        ),
      );
    }
  }
}

/// A new install: the program's language asked first (English by default:
/// closing the question keeps it).
Future<void> maybeAskLanguage(BuildContext context, WidgetRef ref) async {
  if (ref.read(settingsProvider).languageAsked) return;
  final chosen = await showDialog<String>(
    context: context,
    builder: (c) {
      final l = c.l10n;
      return SimpleDialog(
        title: Text(l.languageFirstTitle),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(l.languageFirstHelp, style: Theme.of(c).textTheme.bodySmall),
          ),
          for (final e in builtInLanguageNames.entries)
            SimpleDialogOption(
              key: ValueKey('language/${e.key}'),
              onPressed: () => Navigator.pop(c, e.key),
              child: Text(e.value, style: Theme.of(c).textTheme.titleMedium),
            ),
        ],
      );
    },
  );
  await ref.read(settingsProvider.notifier).change((s) {
    s.languageAsked = true;
    if (chosen != null) s.uiLanguage = chosen;
  });
}

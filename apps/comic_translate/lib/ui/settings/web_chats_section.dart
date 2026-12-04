/// Settings → "Chat sites": the library of the user's recipes of chat sites
/// (`web_chat/recipe_library.dart`), one for the editor and the Screen
/// Translator: add (paste an AI's answer, choose a file, a site by its
/// address), rename, replace, delete; which settings chose each. The
/// dialogs here serve the settings of a chat site too. New in this project.
library;

import 'dart:convert';

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart' show builtInWebRecipes, webChatOcrId, webChatTranslatorId;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../services/user_files.dart';
import '../../state/app_state.dart';
import '../../web_chat/recipe_library.dart';
import '../../web_chat/web_chat_provider.dart';
import 'settings_screen.dart' show SettingsGroup;

String _images(AppLocalizations l, bool yes) => yes ? l.webChatRecipeImagesYes : l.webChatRecipeImagesNo;

/// The check of [text] as the user reads it.
String recipeCheckText(AppLocalizations l, RecipeCheck check) => check.ok
    ? l.webChatsCheckOk(check.recipe!.name, check.recipe!.recipientLabel, _images(l, check.recipe!.images))
    : l.webChatsCheckBad(check.error!);

/// "Paste a recipe…": the JSON (or an AI's whole answer) checked as it is
/// typed, a name, then saved into [library] (or replacing [replacing]).
Future<LibraryRecipe?> pasteRecipe(BuildContext context, RecipeLibrary library, {LibraryRecipe? replacing}) async {
  final l = AppLocalizations.of(context);
  final text = TextEditingController();
  final name = TextEditingController(text: replacing?.name ?? '');
  final saved = await showDialog<LibraryRecipe>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) {
        final check = text.text.trim().isEmpty ? null : RecipeCheck.of(text.text);
        final theme = Theme.of(c);
        return AlertDialog(
          title: Text(replacing == null ? l.webChatsPaste : l.webChatsReplace),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(l.webChatsPasteHelp, style: theme.textTheme.bodySmall),
                  const SizedBox(height: 8),
                  TextField(
                    controller: text,
                    autofocus: true,
                    minLines: 6,
                    maxLines: 14,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: '{"format": "cts-web-recipe", …}',
                    ),
                    onChanged: (_) => setState(() {
                      final now = text.text.trim().isEmpty ? null : RecipeCheck.of(text.text);
                      if (now?.ok == true && name.text.trim().isEmpty) name.text = now!.recipe!.name;
                    }),
                  ),
                  if (check != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      recipeCheckText(l, check),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: check.ok ? Colors.green : theme.colorScheme.error,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  TextField(
                    controller: name,
                    decoration: InputDecoration(
                      labelText: l.webChatRecipeName,
                      helperText: l.webChatRecipeNameHelp,
                      helperMaxLines: 3,
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
            FilledButton(
              onPressed: check?.ok == true
                  ? () {
                      if (replacing != null) {
                        library.replace(replacing.id, text.text, name: name.text);
                        Navigator.pop(c, library.byId(replacing.id));
                      } else {
                        Navigator.pop(c, library.add(text.text, name: name.text));
                      }
                    }
                  : null,
              child: Text(l.webChatRecordSave),
            ),
          ],
        );
      },
    ),
  );
  text.dispose();
  name.dispose();
  if (saved != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.webChatsSaved(saved.name))));
  }
  return saved;
}

/// "Choose a file…": a recipe file checked, then copied into [library]
/// under a name of the user's. A file that does not fit is told (nothing
/// changes).
Future<LibraryRecipe?> importRecipeFile(BuildContext context, RecipeLibrary library) async {
  final l = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.of(context);
  final bytes = await openUserFile(extension: 'json', label: l.webChatRecipeFiles);
  if (bytes == null || !context.mounted) return null;
  final text = utf8.decode(bytes, allowMalformed: true);
  final check = RecipeCheck.of(text);
  if (!check.ok) {
    messenger.showSnackBar(SnackBar(content: Text(recipeCheckText(l, check)), showCloseIcon: true));
    return null;
  }
  final name = await _askName(context, check);
  if (name == null) return null;
  final saved = library.add(text, name: name);
  messenger.showSnackBar(SnackBar(content: Text(l.webChatsSaved(saved.name))));
  return saved;
}

/// The name of a checked recipe, with what it is above the field.
Future<String?> _askName(BuildContext context, RecipeCheck check) {
  final l = AppLocalizations.of(context);
  final field = TextEditingController(text: check.recipe!.name);
  return showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(l.webChatRecipeName),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(recipeCheckText(l, check), style: Theme.of(c).textTheme.bodySmall?.copyWith(color: Colors.green)),
          const SizedBox(height: 8),
          TextField(
            controller: field,
            autofocus: true,
            decoration: InputDecoration(helperText: l.webChatRecipeNameHelp, helperMaxLines: 3),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
        FilledButton(
          onPressed: () => Navigator.pop(c, field.text.trim().isEmpty ? null : field.text.trim()),
          child: Text(l.webChatRecordSave),
        ),
      ],
    ),
  ).whenComplete(field.dispose);
}

/// The simple recipe of a site added by its address: the agent finds the
/// field, the button and the answer by itself.
Map<String, Object?> starterRecipe(String name, Uri start) {
  final host = start.host.startsWith('www.') ? start.host.substring(4) : start.host;
  return {
    'format': webRecipeFormat,
    'version': 1,
    'id': 'my_${host.replaceAll(RegExp(r'[^a-z0-9]+'), '_')}',
    'name': name,
    'description': 'Made by "Add a site": the agent finds the field, the button and the answer by itself.',
    'start': start.toString(),
    'domains': [host],
    'images': false,
    'steps': [
      {
        'do': 'waitFor',
        'for': ['auto:input'],
        'timeoutS': 40,
      },
      {
        'do': 'type',
        'into': ['auto:input'],
      },
      {
        'do': 'send',
        'click': ['auto:send'],
        'press': 'Enter',
        'timeoutS': 30,
      },
      {
        'do': 'wait',
        'busy': ['aria:Stop', 'aria:Остановить'],
        'stableMs': 2500,
        'minMs': 1500,
        'timeoutS': 180,
      },
      {
        'do': 'read',
        'from': ['auto:answer'],
      },
    ],
  };
}

/// "Add a site…": a name and the chat's address; a simple recipe saved.
Future<LibraryRecipe?> addSite(BuildContext context, RecipeLibrary library) async {
  final l = AppLocalizations.of(context);
  final name = TextEditingController();
  final address = TextEditingController(text: 'https://');
  final saved = await showDialog<LibraryRecipe>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) {
        final uri = Uri.tryParse(address.text.trim());
        final ok = name.text.trim().isNotEmpty && uri != null && uri.scheme == 'https' && uri.host.contains('.');
        return AlertDialog(
          title: Text(l.webChatsAddSite),
          content: SizedBox(
            width: 520,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.webChatsAddSiteHelp, style: Theme.of(c).textTheme.bodySmall),
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: InputDecoration(labelText: l.webChatsSiteName, hintText: 'DeepSeek — перевод комиксов'),
                  onChanged: (_) => setState(() {}),
                ),
                TextField(
                  controller: address,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(labelText: l.webChatsSiteAddress),
                  onChanged: (_) => setState(() {}),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
            FilledButton(
              onPressed: ok
                  ? () =>
                        Navigator.pop(c, library.add(jsonEncode(starterRecipe(name.text.trim(), uri)), name: name.text))
                  : null,
              child: Text(l.webChatRecordSave),
            ),
          ],
        );
      },
    ),
  );
  name.dispose();
  address.dispose();
  return saved;
}

/// Where [s] chose library entry [id] (the editor's and the screen's
/// settings of a chat site).
List<String> usesOf(AppLocalizations l, AppSettings s, String id) {
  bool chose(Map<String, Object?>? values) => values != null && values[libraryRecipeKey] == id;
  return [
    if (chose(s.plugins[webChatTranslatorId])) l.webChatsUseEditorTranslate,
    if (chose(s.plugins[webChatOcrId])) l.webChatsUseEditorOcr,
    if (chose(s.screenTool.ocr?.values[webChatOcrId])) l.webChatsUseScreenOcr,
    if (chose(s.screenTool.translatorValues[webChatTranslatorId])) l.webChatsUseScreenTranslate,
  ];
}

class WebChatsSection extends ConsumerStatefulWidget {
  const WebChatsSection({super.key});

  @override
  ConsumerState<WebChatsSection> createState() => _WebChatsSectionState();
}

class _WebChatsSectionState extends ConsumerState<WebChatsSection> {
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final library = ref.read(webChatHostProvider).library;
    final settings = ref.watch(settingsProvider);
    final mine = library.list();
    final bySite = <String, List<LibraryRecipe>>{};
    for (final r in mine) {
      bySite.putIfAbsent(r.host, () => []).add(r);
    }
    Future<void> act(Future<Object?> Function() work) async {
      await work();
      if (mounted) setState(() {});
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l.webChatsIntro, style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.tonalIcon(
              onPressed: () => act(() => pasteRecipe(context, library)),
              icon: const Icon(Icons.content_paste),
              label: Text(l.webChatsPaste),
            ),
            OutlinedButton.icon(
              onPressed: () => act(() => importRecipeFile(context, library)),
              icon: const Icon(Icons.file_open_outlined),
              label: Text(l.webChatRecipeChoose),
            ),
            OutlinedButton.icon(
              onPressed: () => act(() => addSite(context, library)),
              icon: const Icon(Icons.add_link),
              label: Text(l.webChatsAddSite),
            ),
          ],
        ),
        SettingsGroup(
          title: l.webChatsMine,
          children: [
            if (mine.isEmpty) Text(l.webChatsNone, style: theme.textTheme.bodySmall),
            for (final MapEntry(key: site, value: recipes) in bySite.entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(site, style: theme.textTheme.titleSmall),
              ),
              for (final r in recipes)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(r.images ? Icons.image_outlined : Icons.notes),
                  title: Text(r.name),
                  subtitle: Text(
                    [
                      '${l.webChatRecipeSendsTo(r.recipe.recipientLabel)}; ${_images(l, r.images)}',
                      if (usesOf(l, settings, r.id) case final uses when uses.isNotEmpty)
                        l.webChatsUsedBy(uses.join(', ')),
                    ].join('\n'),
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) => act(() async {
                      switch (v) {
                        case 'rename':
                          final name = await _rename(context, r.name);
                          if (name != null) library.rename(r.id, name);
                        case 'replace':
                          await pasteRecipe(context, library, replacing: r);
                        case 'delete':
                          final yes = await showDialog<bool>(
                            context: context,
                            builder: (c) => AlertDialog(
                              content: Text(l.webChatsDeleteAsk(r.name)),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
                                FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.webChatsDelete)),
                              ],
                            ),
                          );
                          if (yes == true) library.delete(r.id);
                      }
                      return null;
                    }),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'rename', child: Text(l.webChatsRename)),
                      PopupMenuItem(value: 'replace', child: Text(l.webChatsReplace)),
                      PopupMenuItem(value: 'delete', child: Text(l.webChatsDelete)),
                    ],
                  ),
                ),
            ],
          ],
        ),
        SettingsGroup(
          title: l.webChatsBuiltIn,
          children: [
            for (final MapEntry(key: id, value: r) in builtInWebRecipes.entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.verified_outlined),
                title: Text(r.name),
                subtitle: Text('${l.webChatRecipeSendsTo(r.recipients)} ($id)'),
              ),
          ],
        ),
      ],
    );
  }

  Future<String?> _rename(BuildContext context, String now) {
    final l = AppLocalizations.of(context);
    final field = TextEditingController(text: now);
    return showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.webChatsRename),
        content: TextField(controller: field, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
          FilledButton(
            onPressed: () => Navigator.pop(c, field.text.trim().isEmpty ? null : field.text.trim()),
            child: Text(l.webChatRecordSave),
          ),
        ],
      ),
    ).whenComplete(field.dispose);
  }
}

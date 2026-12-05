/// Settings → "Chat sites": the library of the user's recipes of chat sites
/// (`web_chat/recipe_library.dart`), one for the editor and the Screen
/// Translator: add (paste an AI's answer, choose a file, a site by its
/// address), rename, replace, delete; which settings chose each. The
/// dialogs here serve the settings of a chat site too. New in this project.
library;

import 'dart:convert';
import 'dart:io' show Platform;

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart' show builtInWebRecipes, webChatOcrId, webChatTranslatorId;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../services/user_files.dart';
import '../../state/app_state.dart';
import '../../web_chat/recipe_library.dart';
import '../../web_chat/recipe_repos.dart';
import '../../web_chat/sign_ins.dart';
import '../../web_chat/web_chat_host.dart';
import '../../web_chat/web_chat_provider.dart';
import '../common/owned_fields.dart';
import 'settings_controls.dart' show SettingsGroup;

String _images(AppLocalizations l, bool yes) => yes ? l.webChatRecipeImagesYes : l.webChatRecipeImagesNo;

/// The check of [text] as the user reads it.
String recipeCheckText(AppLocalizations l, RecipeCheck check) => check.ok
    ? l.webChatsCheckOk(check.recipe!.name, check.recipe!.recipientLabel, _images(l, check.recipe!.images))
    : l.webChatsCheckBad(check.error!);

/// Why a site cannot move to an address, as the user reads it.
String siteMoveProblemText(AppLocalizations l, SiteMoveProblem why) => switch (why) {
  SiteMoveProblem(holder: final holder?) => l.webChatsSiteAddressTaken(holder),
  SiteMoveProblem(error: final error?) => l.webChatsCheckBad(error),
  _ => l.webChatsAddressBad,
};

/// "Paste a recipe…": the JSON (or an AI's whole answer) checked as it is
/// typed, a name, then saved into [library] (or replacing [replacing]).
Future<LibraryRecipe?> pasteRecipe(BuildContext context, RecipeLibrary library, {LibraryRecipe? replacing}) async {
  final l = AppLocalizations.of(context);
  final saved = await showDialog<LibraryRecipe>(
    context: context,
    builder: (c) => OwnedFields(
      initial: ['', replacing?.name ?? ''],
      builder: (c, fields, setState) {
        final [text, name] = fields;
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
  return askText(
    context,
    title: l.webChatRecipeName,
    initial: check.recipe!.name,
    help: l.webChatRecipeNameHelp,
    above: recipeCheckText(l, check),
    aboveColour: Colors.green,
  );
}

/// The recipe editor: its name, the address of the chat's page, "Accepts
/// pictures" (an attach step added when it has none) and its JSON for those
/// who know; checked before it is saved. [entry]: the recipe changed (else a
/// new one, from [base]).
Future<LibraryRecipe?> editRecipe(
  BuildContext context,
  RecipeLibrary library, {
  LibraryRecipe? entry,
  Map<String, Object?>? base,
}) async {
  final l = AppLocalizations.of(context);
  final start = entry != null ? (jsonDecode(entry.file.readAsStringSync()) as Map).cast<String, Object?>() : {...?base};
  final saved = await showDialog<LibraryRecipe>(
    context: context,
    builder: (c) => _RecipeEditor(library: library, entry: entry, start: start),
  );
  if (saved != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.webChatsSaved(saved.name))));
  }
  return saved;
}

/// The dialog of [editRecipe]. Its fields live as long as the dialog (they
/// are still drawn while it closes, so they go only with it).
class _RecipeEditor extends StatefulWidget {
  const _RecipeEditor({required this.library, required this.entry, required this.start});

  final RecipeLibrary library;
  final LibraryRecipe? entry;
  final Map<String, Object?> start;

  @override
  State<_RecipeEditor> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends State<_RecipeEditor> {
  late final name = TextEditingController(text: '${widget.start['name'] ?? ''}');
  late final address = TextEditingController(text: '${widget.start['start'] ?? 'https://'}');
  late final text = TextEditingController(text: const JsonEncoder.withIndent('  ').convert(widget.start));
  late var images = widget.start['images'] == true;
  var added = false;

  @override
  void dispose() {
    name.dispose();
    address.dispose();
    text.dispose();
    super.dispose();
  }

  /// The recipe as the fields make it, or why not.
  (Map<String, Object?>?, String?) build_(AppLocalizations l) {
    final Map<String, Object?> json;
    try {
      json = (jsonDecode(text.text) as Map).cast<String, Object?>();
    } on Object {
      return (null, 'JSON');
    }
    if (name.text.trim().isNotEmpty) json['name'] = name.text.trim();
    // The address field is what is saved: one that is not https:// is an
    // error, never the JSON's old address kept in silence.
    final uri = Uri.tryParse(address.text.trim());
    if (uri == null || !webRecipeAddressOk(uri)) return (null, l.webChatsAddressBad);
    final before = Uri.tryParse('${json['start'] ?? ''}');
    json['start'] = uri.toString();
    if (before?.host != uri.host) json['domains'] = [siteDomainOf(uri)];
    added = setRecipeImages(json, images);
    final check = RecipeCheck.of(jsonEncode(json));
    return check.ok ? (json, null) : (null, check.error);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final entry = widget.entry;
    final library = widget.library;
    final (json, why) = build_(l);
    return AlertDialog(
      title: Text(entry == null ? l.webChatsNewRecipe : l.webChatsEditRecipe),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: name,
                decoration: InputDecoration(labelText: l.webChatRecipeName),
                onChanged: (_) => setState(() {}),
              ),
              TextField(
                controller: address,
                keyboardType: TextInputType.url,
                decoration: InputDecoration(labelText: l.webChatsRecipeAddress),
                onChanged: (_) => setState(() {}),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: images,
                onChanged: (v) => setState(() => images = v ?? false),
                title: Text(l.webChatsImagesBox),
                subtitle: Text(l.webChatsImagesBoxHelp),
              ),
              if (images && added)
                Text(l.webChatsImagesAdded, style: theme.textTheme.bodySmall?.copyWith(color: Colors.orange)),
              const SizedBox(height: 8),
              Text(l.webChatsRecipeJson, style: theme.textTheme.bodySmall),
              TextField(
                controller: text,
                minLines: 6,
                maxLines: 16,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                decoration: const InputDecoration(border: OutlineInputBorder()),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 6),
              Text(
                json != null ? recipeCheckText(l, RecipeCheck.of(jsonEncode(json))) : l.webChatsCheckBad('$why'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: json != null ? Colors.green : theme.colorScheme.error,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l.cancel)),
        FilledButton(
          onPressed: json == null
              ? null
              : () {
                  final out = jsonEncode(json);
                  if (entry != null) {
                    library.replace(entry.id, out, name: name.text);
                    Navigator.pop(context, library.byId(entry.id));
                  } else {
                    Navigator.pop(context, library.add(out, name: name.text));
                  }
                },
          child: Text(l.webChatRecordSave),
        ),
      ],
    );
  }
}

/// "Add a site…": a name and the chat's address; a simple recipe saved.
Future<LibraryRecipe?> addSite(BuildContext context, RecipeLibrary library) async {
  final l = AppLocalizations.of(context);
  final saved = await showDialog<LibraryRecipe>(
    context: context,
    builder: (c) => OwnedFields(
      initial: const ['', 'https://'],
      builder: (c, fields, setState) {
        final [name, address] = fields;
        final uri = Uri.tryParse(address.text.trim());
        final ok = name.text.trim().isNotEmpty && uri != null && webRecipeAddressOk(uri);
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
                  ? () {
                      library.addSite(name.text.trim(), uri);
                      Navigator.pop(c, library.add(jsonEncode(starterRecipe(name.text.trim(), uri)), name: name.text));
                    }
                  : null,
              child: Text(l.webChatRecordSave),
            ),
          ],
        );
      },
    ),
  );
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
    // The recipes under their site (by exact origin): the named sites first,
    // then those of recipes with no site named.
    final sites = library.sites();
    final bySite = <String, List<LibraryRecipe>>{for (final s in sites) s.origin: []};
    for (final r in mine) {
      bySite.putIfAbsent(r.recipe.start.origin, () => []).add(r);
    }
    ChatSite? siteAt(String origin) => sites.where((s) => s.origin == origin).firstOrNull;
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
            OutlinedButton.icon(
              key: const ValueKey('repo/add'),
              onPressed: () => act(() async {
                final url = await askText(
                  context,
                  title: l.webChatsRepoAdd,
                  help: l.webChatsRepoAsk,
                  keyboardType: TextInputType.url,
                  problem: (t) {
                    try {
                      repoAddress(t);
                      return null;
                    } on RepoException catch (e) {
                      return e.message;
                    }
                  },
                );
                if (url != null && url.trim().isNotEmpty && context.mounted) await _takeRepo(context, url);
                return null;
              }),
              icon: const Icon(Icons.cloud_download_outlined),
              label: Text(l.webChatsRepoAdd),
            ),
          ],
        ),
        if (ref.read(recipeReposProvider).list() case final repos when repos.isNotEmpty)
          SettingsGroup(
            title: l.webChatsRepos,
            children: [
              Text(l.webChatsRepoHelp, style: theme.textTheme.bodySmall),
              for (final repo in repos)
                ListTile(
                  key: ValueKey('repo/${repo.url}'),
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.cloud_outlined),
                  title: Text(repo.name),
                  subtitle: Text(
                    '${repo.url}\n${l.webChatsRepoInfo('${repo.installed.length}', repo.updated == null ? '—' : MaterialLocalizations.of(context).formatShortDate(repo.updated!.toLocal()))}',
                  ),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) => act(() async {
                      if (v == 'update') await _takeRepo(context, repo.url);
                      if (v == 'remove') await ref.read(recipeReposProvider).remove(repo.url);
                      return null;
                    }),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: 'update', child: Text(l.webChatsRepoUpdate)),
                      PopupMenuItem(value: 'remove', child: Text(l.webChatsRepoRemove)),
                    ],
                  ),
                ),
              if (repos.length > 1)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => act(() async {
                      for (final repo in repos) {
                        if (!context.mounted) break;
                        await _takeRepo(context, repo.url);
                      }
                      return null;
                    }),
                    icon: const Icon(Icons.sync),
                    label: Text(l.webChatsRepoUpdateAll),
                  ),
                ),
            ],
          ),
        SettingsGroup(
          title: l.webChatsMine,
          children: [
            if (mine.isEmpty) Text(l.webChatsNone, style: theme.textTheme.bodySmall),
            for (final MapEntry(key: origin, value: recipes) in bySite.entries) ...[
              _SiteHeader(
                site: siteAt(origin),
                origin: origin,
                recipes: recipes,
                library: library,
                onChanged: () => setState(() {}),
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
                        case 'edit':
                          await editRecipe(context, library, entry: r);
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
                      PopupMenuItem(value: 'edit', child: Text(l.webChatsEditRecipe)),
                      PopupMenuItem(value: 'rename', child: Text(l.webChatsRename)),
                      PopupMenuItem(value: 'replace', child: Text(l.webChatsReplace)),
                      PopupMenuItem(value: 'delete', child: Text(l.webChatsDelete)),
                    ],
                  ),
                ),
            ],
          ],
        ),
        // Built anew whenever a recipe's site changes (a replaced recipe with
        // the same id too): its rows act on the recipes as they are now.
        _SignInGroup(key: ValueKey([for (final r in mine) '${r.id}@${jsonEncode(r.recipe.json)}'].join('|'))),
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

  /// Takes the link [url] (anew or updated) and tells what it did.
  Future<void> _takeRepo(BuildContext context, String url) async {
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    String text;
    try {
      final r = await ref.read(recipeReposProvider).take(url);
      text = [
        l.webChatsRepoDone(r.name, '${r.added.length}', '${r.updated.length}'),
        if (r.kept.isNotEmpty) l.webChatsRepoKept(r.kept.join(', ')),
        if (r.failed.isNotEmpty) l.webChatsRepoFailed('${r.failed.length}', r.failed.values.first),
      ].join('; ');
    } on RepoException catch (e) {
      text = l.webChatsRepoError(e.message);
    }
    messenger?.showSnackBar(SnackBar(content: Text(text), showCloseIcon: true, duration: const Duration(seconds: 8)));
  }

  Future<String?> _rename(BuildContext context, String now) =>
      askText(context, title: AppLocalizations.of(context).webChatsRename, initial: now);
}

/// "Sign-in on the sites": the sign-in of each site pasted in (Cookie-Editor,
/// the text copied here, a key's value) or copied out, profile "Mine".
class _SignInGroup extends ConsumerStatefulWidget {
  const _SignInGroup({super.key});

  @override
  ConsumerState<_SignInGroup> createState() => _SignInGroupState();
}

class _SignInGroupState extends ConsumerState<_SignInGroup> {
  late final Future<List<WebRecipe>> _sites = signInSites(ref.read(webChatHostProvider));
  String? _busy;

  /// The recipe of [recipe]'s site as it is now (replaced meanwhile: its
  /// sign-in keys and signs may have changed).
  Future<WebRecipe> _fresh(WebRecipe recipe) async {
    for (final r in await signInSites(ref.read(webChatHostProvider))) {
      if (r.start.origin == recipe.start.origin) return r;
    }
    return recipe;
  }

  Future<void> _paste(WebRecipe old) async {
    final recipe = await _fresh(old);
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    // A site whose sign-in keys are not known: its whole storage only when chosen.
    final unknownKeys = WebChatHost.signInKeys(recipe) == null;
    var allStorage = false;
    final text = await showDialog<String>(
      context: context,
      builder: (c) => OwnedFields(
        initial: const [''],
        builder: (c, fields, setState) => AlertDialog(
          title: Text('${l.webChatsSignInPaste} ${recipe.start.origin}'),
          content: SizedBox(
            width: 560,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l.webChatsSignInPasteHelp, style: Theme.of(c).textTheme.bodySmall),
                const SizedBox(height: 8),
                TextField(
                  controller: fields.single,
                  autofocus: true,
                  minLines: 5,
                  maxLines: 12,
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                  decoration: const InputDecoration(border: OutlineInputBorder()),
                ),
                if (unknownKeys)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: allStorage,
                    onChanged: (v) => setState(() => allStorage = v ?? false),
                    title: Text(l.webChatsSignInAllStorage),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: Text(l.cancel)),
            FilledButton(onPressed: () => Navigator.pop(c, fields.single.text), child: Text(l.webChatRecordSave)),
          ],
        ),
      ),
    );
    if (text == null || text.trim().isEmpty) return;
    setState(() => _busy = recipe.start.origin);
    try {
      final session = WebSession.parse(text, recipe, protectedToo: true);
      final r = await ref
          .read(webChatHostProvider)
          .writeSignIn(WebProfile.main, recipe, session, allStorage: allStorage);
      messenger.showSnackBar(
        SnackBar(
          showCloseIcon: true,
          duration: const Duration(seconds: 8),
          content: Text(
            [
              l.webChatsSignInDone(recipe.start.origin, '${r.cookies}', '${r.storage}'),
              switch (r.outcome) {
                SignInOutcome.restored => l.signInRestored(recipe.start.origin),
                SignInOutcome.again => l.signInAgain(recipe.start.origin),
                SignInOutcome.check => l.signInCheck(recipe.start.origin),
                SignInOutcome.manual => l.signInManual(recipe.start.origin),
                SignInOutcome.failed => l.signInFailed(recipe.start.origin, l.signInNoneTaken),
              },
              if (r.wrongOrigin) l.signInWrongOrigin(recipe.start.origin),
            ].where((t) => t.isNotEmpty).join('\n'),
          ),
        ),
      );
    } on FormatException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.webChatFailed(e.message)), showCloseIcon: true));
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.webChatFailed(WebChatHost.safeText('$e'))), showCloseIcon: true));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  Future<void> _copy(WebRecipe old) async {
    final recipe = await _fresh(old);
    if (!mounted) return;
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final unknownKeys = WebChatHost.signInKeys(recipe) == null;
    var allStorage = false;
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setState) => AlertDialog(
          icon: const Icon(Icons.warning_amber_rounded),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.webChatsSignInCopyWarn(recipe.start.origin)),
              if (unknownKeys)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: allStorage,
                  onChanged: (v) => setState(() => allStorage = v ?? false),
                  title: Text(l.webChatsSignInAllStorage),
                ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.webChatsSignInCopy)),
          ],
        ),
      ),
    );
    if (yes != true) return;
    setState(() => _busy = recipe.start.origin);
    try {
      final session = await ref.read(webChatHostProvider).readSignIn(WebProfile.main, recipe, allStorage: allStorage);
      await Clipboard.setData(
        ClipboardData(text: session.toExportText(recipe.start.origin, start: recipe.start.toString())),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text([l.webChatsSignInCopied, if (session.refused > 0) l.webChatsSignInNoCookies].join('\n')),
          showCloseIcon: true,
        ),
      );
    } on Object catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(l.webChatFailed(WebChatHost.safeText('$e'))), showCloseIcon: true));
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return SettingsGroup(
      title: l.webChatsSignIns,
      children: [
        Text(l.webChatsSignInsHelp, style: theme.textTheme.bodySmall),
        Text(l.webChatsSignInPortNote, style: theme.textTheme.bodySmall),
        // Checked by the owner (2026-12-04): Windows → Android whole; back,
        // DeepSeek asked to sign in again.
        if (Platform.isAndroid) Text(l.signInsFromPhoneNote, style: theme.textTheme.bodySmall),
        FutureBuilder<List<WebRecipe>>(
          future: _sites,
          builder: (context, snap) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final r in snap.data ?? const <WebRecipe>[])
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SizedBox(width: 240, child: Text(r.start.origin, overflow: TextOverflow.ellipsis)),
                      OutlinedButton.icon(
                        onPressed: _busy != null ? null : () => _paste(r),
                        icon: const Icon(Icons.login),
                        label: Text(l.webChatsSignInPaste),
                      ),
                      TextButton.icon(
                        onPressed: _busy != null ? null : () => _copy(r),
                        icon: const Icon(Icons.copy),
                        label: Text(l.webChatsSignInCopy),
                      ),
                      if (_busy == r.start.origin)
                        const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A site's line in the library: its name (or its address when none is
/// named), the address, and what is done with it: name or rename it, move
/// it to another address (its recipes with it), a new recipe for it, delete
/// it with its recipes.
class _SiteHeader extends StatelessWidget {
  const _SiteHeader({
    required this.site,
    required this.origin,
    required this.recipes,
    required this.library,
    required this.onChanged,
  });

  final ChatSite? site;
  final String origin;
  final List<LibraryRecipe> recipes;
  final RecipeLibrary library;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final site = this.site;
    final address = site?.address ?? Uri.parse('$origin/');
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(site?.name ?? address.host, style: theme.textTheme.titleSmall),
                Text(address.toString(), style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_horiz),
            onSelected: (v) async {
              switch (v) {
                case 'new':
                  await editRecipe(context, library, base: starterRecipe(site?.name ?? address.host, address));
                case 'name':
                  final name = await askText(
                    context,
                    title: site == null ? l.webChatsSiteName : l.webChatsSiteRename,
                    initial: site?.name ?? address.host,
                  );
                  if (name == null) break;
                  if (site == null) {
                    library.addSite(name, address);
                  } else {
                    library.renameSite(site.id, name);
                  }
                case 'move':
                  // Checked as it is typed, before anything is written: the
                  // address itself, another site's there (their recipes would
                  // mix), each recipe of this one still a recipe there.
                  final to = await askText(
                    context,
                    title: l.webChatsSiteMove,
                    initial: address.toString(),
                    help: l.webChatsSiteMoveHelp,
                    keyboardType: TextInputType.url,
                    problem: (text) {
                      final uri = Uri.tryParse(text);
                      final why = uri == null ? const SiteMoveProblem.address() : library.moveProblem(origin, uri);
                      return why == null ? null : siteMoveProblemText(l, why);
                    },
                  );
                  final uri = to == null ? null : Uri.tryParse(to);
                  if (uri == null || library.moveProblem(origin, uri) != null) break;
                  final named = site ?? library.addSite(address.host, address);
                  library.moveSite(named.id, uri);
                case 'delete':
                  final yes = await showDialog<bool>(
                    context: context,
                    builder: (c) => AlertDialog(
                      content: Text(l.webChatsSiteDeleteAsk(site?.name ?? address.host, '${recipes.length}')),
                      actions: [
                        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l.cancel)),
                        FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l.webChatsDelete)),
                      ],
                    ),
                  );
                  if (yes != true) break;
                  if (site != null) {
                    library.deleteSite(site.id, recipes: true);
                  } else {
                    for (final r in recipes) {
                      library.delete(r.id);
                    }
                  }
              }
              onChanged();
            },
            itemBuilder: (_) => [
              PopupMenuItem(value: 'new', child: Text(l.webChatsNewRecipe)),
              PopupMenuItem(value: 'name', child: Text(site == null ? l.webChatsSiteName : l.webChatsSiteRename)),
              PopupMenuItem(value: 'move', child: Text(l.webChatsSiteMove)),
              PopupMenuItem(value: 'delete', child: Text(l.webChatsSiteDelete)),
            ],
          ),
        ],
      ),
    );
  }
}

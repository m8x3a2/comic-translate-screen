/// The program window's side of "Chat site in a browser": the questions of
/// the plugins in the background workers ([PipelineWorker.webChat]) go one
/// at a time per browser to the site of their recipe, in the program's own
/// browser window or in the user's Chrome or Edge through the extension.
/// Also what the settings need: the recipes, opening the window, wiping
/// the clean profile, the extension and its code. New in this project.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:path/path.dart' as p;

import 'extension_bridge.dart';
import 'web_chat_runner.dart';
import 'window_browser.dart';

/// The page agent and the recipes that come with the program.
const webAgentAsset = 'assets/web_chat/agent.js';
const webRecipesAsset = 'assets/web_chat/recipes';
const webExtensionAsset = 'assets/web_chat/extension';

/// The files of the extension (assets/web_chat/extension), the agent added.
const webExtensionFiles = [
  'manifest.json',
  'background.js',
  'popup.html',
  'popup.js',
  '_locales/en/messages.json',
  '_locales/ru/messages.json',
];

class WebChatHost {
  WebChatHost({
    required this.dataDir,
    required this.loadAsset,
    required this.words,
    required this.windowTitle,
    required this.approved,
    this.onProblem,
    EventLog? log,
    this.testPage,
  }) : log = log ?? EventLog.silent();

  /// The program's data folder; everything goes under `web_chat`.
  final Directory dataDir;

  /// Reads a text asset of the program.
  final Future<String> Function(String key) loadAsset;
  final WebChatWords Function() words;
  final String Function(WebProfile profile) windowTitle;

  /// Whether the user allowed a plugin to send to a site (`plugin@host`,
  /// always or once since the program started): nothing goes anywhere else.
  final bool Function(String approvalKey) approved;

  /// The site wants something of the user (the main window tells it).
  final void Function(WebProblemKind kind, WebRecipe recipe)? onProblem;
  final EventLog log;

  /// Tests: the page for an ask instead of a browser.
  final WebPage Function(WebChatAsk ask)? testPage;

  Directory get root => Directory(p.join(dataDir.path, 'web_chat'));

  /// The user's recipes: a file here with the id of a recipe of the program
  /// replaces it (a fix that came before the program's update).
  Directory get recipesDir => Directory(p.join(root.path, 'recipes'));

  /// Where the extension is written for "Load unpacked".
  Directory get extensionDir => Directory(p.join(root.path, 'extension'));

  late final WebChatRunner _runner = WebChatRunner(words: words, onProblem: onProblem, log: log);
  WindowBrowser? _window;
  ExtensionBridge? _extension;
  final Map<String, Future<void>> _queues = {};

  Future<WindowBrowser> window() async => _window ??= WindowBrowser(
    profilesDir: Directory(p.join(root.path, 'profiles')),
    agentSource: await loadAsset(webAgentAsset),
    title: windowTitle,
    log: log,
  );

  /// The bridge to the extension, listening from now on.
  Future<ExtensionBridge> extension() async {
    final bridge = _extension ??= ExtensionBridge(codeFile: File(p.join(root.path, 'extension.json')), log: log);
    await bridge.start();
    return bridge;
  }

  /// The bridge when it was started (the settings show its state).
  ExtensionBridge? get startedExtension => _extension;

  /// Sends [ask] to its site: one question at a time per browser (and
  /// profile), as a person would type them.
  Future<String> ask(WebChatAsk ask, CancelToken cancel) {
    final key = ask.browser == WebBrowser.own ? 'own' : 'window:${ask.profile.name}';
    final answer = Completer<String>();
    final queue = (_queues[key] ?? Future<void>.value()).then((_) async {
      try {
        answer.complete(await _ask(ask, cancel));
      } catch (e, st) {
        answer.completeError(e, st);
      }
    });
    _queues[key] = queue;
    unawaited(
      queue.whenComplete(() {
        if (identical(_queues[key], queue)) _queues.remove(key);
      }),
    );
    return answer.future;
  }

  /// The last failure of each recipe (for the package for an AI).
  final Map<String, String> lastFailures = {};

  Future<String> _ask(WebChatAsk ask, CancelToken cancel) async {
    cancel.throwIfCancelled();
    final recipe = await recipeFor(ask);
    checkRecipient(recipe, ask, approved: approved);
    try {
      return await _run(ask, recipe, cancel);
    } on TranslationException catch (e) {
      lastFailures[recipe.id] = e.message;
      rethrow;
    }
  }

  Future<String> _run(WebChatAsk ask, WebRecipe recipe, CancelToken cancel) async {
    final test = testPage;
    final WebPage page;
    if (test != null) {
      page = test(ask);
    } else if (ask.browser == WebBrowser.own) {
      page = (await extension()).page(recipe);
    } else {
      page = await (await window()).page(ask.profile, hidden: ask.hideWindow);
    }
    log.info('web_chat_ask', {
      'recipe': recipe.id,
      'browser': ask.browser.name,
      'profile': ask.profile.name,
      'pictures': ask.images.length,
      'chars': ask.prompt.length,
      'page': ask.page,
    });
    return _runner.run(page, recipe, ask, cancel);
  }

  /// Refuses [ask] unless the user allowed its plugin to send to its site
  /// ([WebChatAsk.approvalKey], once or always: [approved]) and its recipe
  /// sends there and nowhere else ([WebChatAsk.host]): a recipe file or a
  /// copy in the recipes folder may have changed after the permission was
  /// given.
  static void checkRecipient(WebRecipe recipe, WebChatAsk ask, {required bool Function(String key) approved}) {
    final sends = ask.prompt.isNotEmpty || ask.images.isNotEmpty;
    if (!sends) return;
    if (ask.host.isEmpty || ask.pluginId.isEmpty || !approved(ask.approvalKey)) {
      throw TranslationException(
        'sending to ${ask.host.isEmpty ? 'the site' : ask.host} was not allowed: start the translation again '
        'and allow it when asked',
        kind: TranslationErrorKind.config,
      );
    }
    final why = recipe.sendsOnlyTo(ask.host);
    if (why == null) return;
    throw TranslationException(
      'the recipe "${recipe.id}" would send to another site than the one allowed (${ask.host}): $why. '
      'A copy in the recipes folder may fix a recipe, not move it to another site; for another site '
      'choose its own recipe file, and the program asks again',
      kind: TranslationErrorKind.config,
    );
  }

  /// The recipe of [ask]: its own file, else the user's copy in
  /// [recipesDir], else the program's.
  Future<WebRecipe> recipeFor(WebChatAsk ask) async {
    if (ask.recipeFile.isNotEmpty) return _read(File(ask.recipeFile));
    return recipe(ask.recipeId);
  }

  Future<WebRecipe> recipe(String id) async {
    final own = File(p.join(recipesDir.path, '$id$webRecipeExtension'));
    if (own.existsSync()) return _read(own);
    final String text;
    try {
      text = await loadAsset('$webRecipesAsset/$id$webRecipeExtension');
    } on Object {
      throw TranslationException('no recipe "$id"', kind: TranslationErrorKind.config);
    }
    return WebRecipe.parse(text);
  }

  Future<WebRecipe> _read(File file) async {
    try {
      return WebRecipe.parse(await file.readAsString());
    } on FileSystemException catch (e) {
      throw TranslationException(
        'the recipe file cannot be read: ${file.path} (${e.message})',
        kind: TranslationErrorKind.config,
      );
    } on FormatException catch (e) {
      throw TranslationException(
        'the recipe file ${file.path} has a mistake: ${e.message}',
        kind: TranslationErrorKind.config,
      );
    }
  }

  /// The settings' "Open the browser": the window of [profile] at the
  /// recipe's site, in front.
  Future<void> openWindow(WebProfile profile, String recipeId, {String recipeFile = ''}) async {
    final recipe = await recipeFor(WebChatAsk(recipeId: recipeId, recipeFile: recipeFile, prompt: ''));
    await (await window()).show(profile, recipe.start);
  }

  /// "Transfer the sign-in": what the user pasted ([input]: a token, or the
  /// cookies of a cookie extension) goes into the program's browser profile
  /// of [ask], for its recipe's site only; then the site's page opens there.
  /// For a site that signs in only through Google, which does not let one
  /// sign in inside a program's window: the user signs in in their own
  /// browser and brings the sign-in over. The values are kept nowhere else:
  /// not in the log, a settings template or a package for an AI.
  Future<({int cookies, int storage, int skipped})> transferSession(WebChatAsk ask, String input) async {
    if (ask.browser == WebBrowser.own) {
      throw TranslationException(
        'your own browser keeps its own sign-in: sign in to the site there as usual',
        kind: TranslationErrorKind.config,
      );
    }
    final recipe = await recipeFor(ask);
    final WebSession session;
    try {
      session = WebSession.parse(input, recipe);
    } on FormatException catch (e) {
      throw TranslationException(e.message, kind: TranslationErrorKind.config);
    }
    final page = testPage?.call(ask) ?? await (await window()).page(ask.profile);
    await _onSite(page, recipe);
    final r = await page.call('session', {...session.toJson(), 'domains': recipe.domains});
    if (r is! Map || r['ok'] != true) {
      throw TranslationException(
        'the sign-in could not be put in: ${r is Map ? r['error'] : r}',
        kind: TranslationErrorKind.other,
      );
    }
    // The site reads its sign-in when its page loads.
    await page.open(recipe.start);
    await page.show();
    final result = (
      cookies: (r['cookies'] as num?)?.toInt() ?? 0,
      storage: (r['storage'] as num?)?.toInt() ?? 0,
      skipped: session.skipped + ((r['skipped'] as num?)?.toInt() ?? 0),
    );
    log.info('web_session_transfer', {
      'recipe': recipe.id,
      'profile': ask.profile.name,
      'cookies': result.cookies,
      'storage': result.storage,
      'skipped': result.skipped,
    });
    return result;
  }

  /// [page] on a page of [recipe]'s site, loaded (opened when it is not).
  Future<void> _onSite(WebPage page, WebRecipe recipe) async {
    for (var i = 0; i < 150; i++) {
      final at = await page.currentUrl().catchError((Object _) => null);
      if (at == null || !recipe.covers(at)) {
        if (i % 50 == 0) await page.open(recipe.start);
      } else {
        final r = await page.call('ready', const {}).catchError((Object _) => null);
        if (r is Map && r['ready'] == true) return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
    throw TranslationException('${recipe.host} did not open', kind: TranslationErrorKind.network);
  }

  /// Everything a chat AI needs to fix the recipe of [ask] (its browser,
  /// profile and recipe): how recipes are written, the recipe, its last
  /// failure and what the page offers now (fields and buttons with their
  /// names; no text of the conversation). The page of the site should be
  /// open in the browser.
  Future<String> aiPackage(WebChatAsk ask) async {
    final recipe = await recipeFor(ask);
    final page =
        testPage?.call(ask) ??
        (ask.browser == WebBrowser.own ? (await extension()).page(recipe) : await (await window()).page(ask.profile));
    Object? probe;
    try {
      // On the recipe's site: a blank or other page tells nothing.
      final url = await page.currentUrl().catchError((Object _) => null);
      if (url == null || !recipe.covers(url)) {
        await page.open(recipe.start);
        await Future<void>.delayed(const Duration(seconds: 5));
      }
      probe = await page.call('probe', const {});
    } on Object catch (e) {
      probe = 'the page could not be read: $e';
    }
    const json = JsonEncoder.withIndent('  ');
    return [
      'I use Comic Translate Screen: it asks the chat of a web site in a browser through a "recipe", a JSON file of steps '
          'its page agent follows. The recipe for ${recipe.host} no longer works. Fix it.',
      '',
      webRecipeGuide,
      '',
      'The recipe now:',
      '```json',
      json.convert(recipe.json),
      '```',
      '',
      'Its last failure: ${lastFailures[recipe.id] ?? 'none recorded'}',
      '',
      'What the page offers now (visible fields, file fields and buttons):',
      '```json',
      json.convert(probe),
      '```',
      '',
      'Answer with the whole fixed recipe in one ```json block. Prefer locators by accessible name (aria:), '
          'placeholder or role over CSS classes that look generated; keep a fallback in each list.',
    ].join('\n');
  }

  /// [aiPackage] as a file in `web_chat/ai_packages` (to attach it to a
  /// chat, or keep it); returns the file.
  Future<File> saveAiPackage(WebChatAsk ask) async {
    final text = await aiPackage(ask);
    final recipe = await recipeFor(ask);
    final now = DateTime.now();
    String two(int v) => '$v'.padLeft(2, '0');
    final stamp = '${now.year}${two(now.month)}${two(now.day)}-${two(now.hour)}${two(now.minute)}${two(now.second)}';
    final file = File(p.join(root.path, 'ai_packages', '${recipe.id}_$stamp.md'));
    await file.parent.create(recursive: true);
    await file.writeAsString(text);
    return file;
  }

  /// Wipes [profile]: its window closes and its folder goes.
  Future<void> resetProfile(WebProfile profile) async => (await window()).reset(profile);

  /// Writes the extension (with the agent) into [extensionDir] for the
  /// browser's "Load unpacked"; returns the folder.
  Future<Directory> writeExtension() async {
    final dir = extensionDir;
    for (final name in webExtensionFiles) {
      final file = File(p.joinAll([dir.path, ...name.split('/')]));
      await file.parent.create(recursive: true);
      await file.writeAsString(await loadAsset('$webExtensionAsset/$name'));
    }
    await File(p.join(dir.path, 'agent.js')).writeAsString(await loadAsset(webAgentAsset));
    return dir;
  }

  Future<void> dispose() async {
    await _window?.dispose();
    await _extension?.dispose();
  }
}

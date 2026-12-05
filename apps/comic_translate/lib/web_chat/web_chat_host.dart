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

import 'android_browser.dart';
import 'chat_browser.dart';
import 'extension_bridge.dart';
import 'recipe_library.dart';
import 'web_chat_runner.dart';
import 'web_recording.dart';
import 'window_browser.dart';

/// The page agent and the recipes that come with the program.
const webAgentAsset = 'assets/web_chat/agent.js';
const webRecipesAsset = 'assets/web_chat/recipes';
const webExtensionAsset = 'assets/web_chat/extension';

/// The end of the diagnostics: what they hold and what they do not.
const webDiagnosticsPrivacy =
    '(Included: the site, the browser mode, the stage and short error texts, with any address cut to its site '
    'and path and any file path to the file\'s name. Not included: sign-in data, the query or fragment of an '
    'address, the text of the conversation.)';

/// "Transfer the sign-in" is off in releases: a page cannot put a site's
/// protected (HttpOnly) cookies back as they were, so the transferred
/// sign-in would be weaker than the site's own. Sign in to the site in its
/// window, or use your own browser through the extension.
const webSessionTransferEnabled = false;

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
    this.sessionTransfer = webSessionTransferEnabled,
    this.testWindow,
    this.androidLabels,
  }) : log = log ?? EventLog.silent();

  /// The bar of the window on Android, in the interface language.
  final AndroidBrowserLabels Function()? androidLabels;

  /// Tests: the program's window for "Open the browser window", as it comes
  /// (it may never come).
  final Future<WebPage> Function(WebProfile profile)? testWindow;

  /// Whether [transferSession] works ([webSessionTransferEnabled]; tests).
  final bool sessionTransfer;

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

  /// The user's own recipes, one library for the editor and the screen.
  late final RecipeLibrary library = RecipeLibrary(Directory(p.join(root.path, 'library')));

  /// Where the extension is written for "Load unpacked".
  Directory get extensionDir => Directory(p.join(root.path, 'extension'));

  /// Each question's number, in its log lines ("run": ask12) and in the
  /// window's visibility changes made meanwhile.
  var _askSeq = 0;
  final Map<WebProfile, int> _asking = {};
  ChatBrowser? _window;

  /// The program's browser window, when it was made (no new one is).
  ChatBrowser? get madeWindow => _window;
  ExtensionBridge? _extension;
  final Map<String, Future<void>> _queues = {};

  Future<ChatBrowser> window() async => _window ??= Platform.isAndroid
      ? AndroidBrowser(
          agentSource: await loadAsset(webAgentAsset),
          title: windowTitle,
          labels:
              androidLabels ??
              () => const AndroidBrowserLabels(back: 'Back', reload: 'Reload', hide: 'Hide', close: 'Close'),
          log: log,
        )
      : WindowBrowser(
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
      // Kept for the exports only as they may show it: its kind and a
      // short text, addresses cut to site and path.
      lastFailures[recipe.id] = '(${e.kind.name}) ${safeText(e.message)}';
      rethrow;
    }
  }

  Future<String> _run(WebChatAsk ask, WebRecipe recipe, CancelToken cancel) async {
    final id = ++_askSeq;
    // The run's steps kept for the package for an AI ([lastTraces]) and
    // passed on to the program's log as before; from the start, so a run
    // that fails opening the window does not leave the run before it as
    // "the last one" (Codex's review of 60b1113).
    final trace = RunTrace();
    final runLog = EventLog([trace, _ToLog(log)]).child(runId: 'ask$id', stage: log.stage);
    final test = testPage;
    final WebPage page;
    try {
      if (test != null) {
        page = test(ask);
      } else if (ask.browser == WebBrowser.own) {
        page = (await extension()).page(recipe);
      } else {
        page = await (await window()).page(ask.profile, hidden: ask.hideWindow);
      }
    } on Object catch (e) {
      runLog.warn('web_chat_no_page', {'error': safeText('$e')});
      lastTraces[recipe.id] = (lines: trace.lines, end: 'it failed before the page was reached: ${safeText('$e')}');
      rethrow;
    }
    // A window the user minimised is not drawn: parked instead, out of view
    // still (see win32_window.dart).
    if (page case final WebPageDrawing drawing) {
      if (await drawing.keepDrawing()) runLog.info('web_window_visibility', {'shown': false, 'by': 'minimised'});
    }
    runLog.info('web_chat_ask', {
      'ask': id,
      'recipe': recipe.id,
      'browser': ask.browser.name,
      'profile': ask.profile.name,
      'pictures': ask.images.length,
      'chars': ask.prompt.length,
      'page': ask.page,
    });
    if (ask.browser == WebBrowser.window) _asking[ask.profile] = id;
    try {
      final answer = await WebChatRunner(
        words: words,
        onProblem: onProblem,
        log: runLog,
      ).run(page, recipe, ask, cancel);
      lastTraces[recipe.id] = (lines: trace.lines, end: 'it worked: an answer of ${answer.length} characters came');
      return answer;
    } on Object catch (e) {
      lastTraces[recipe.id] = (lines: trace.lines, end: 'it failed: ${safeText('$e')}');
      rethrow;
    } finally {
      if (_asking[ask.profile] == id) _asking.remove(ask.profile);
    }
  }

  /// The steps of the last run of each recipe, and how it ended (for the
  /// package for an AI: where the recipe went wrong; the owner's wish of
  /// 2026-12-05).
  final Map<String, ({List<String> lines, String end})> lastTraces = {};

  /// Refuses [ask] unless the user allowed its plugin to send to its exact
  /// addresses ([WebChatAsk.approvalKey], always or once for this run:
  /// [approved]) and its recipe sends on these and nowhere else
  /// ([WebChatAsk.recipients]): a recipe file or a copy in the recipes folder
  /// may have changed after the permission was given. The page the browser
  /// shows is checked against them before each typing and sending
  /// ([WebChatRunner]).
  static void checkRecipient(WebRecipe recipe, WebChatAsk ask, {required bool Function(String key) approved}) {
    final sends = ask.prompt.isNotEmpty || ask.images.isNotEmpty;
    if (!sends) return;
    if (ask.recipients.isEmpty || ask.pluginId.isEmpty || !approved(ask.approvalKey)) {
      throw TranslationException(
        'sending to ${ask.host.isEmpty ? 'the site' : ask.host} was not allowed: start the translation again '
        'and allow it when asked',
        kind: TranslationErrorKind.config,
      );
    }
    final why = recipe.sendsOnlyTo(ask.recipients);
    if (why == null) return;
    throw TranslationException(
      'the recipe "${recipe.id}" would send to another address than the ones allowed (${ask.host}): $why. '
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

  /// What the last "Open the browser window" came to, by recipe (for the
  /// diagnostics).
  final Map<String, WebOpenStatus> lastOpen = {};

  /// Whether a question is being asked in the window of [profile] now.
  bool busy(WebProfile profile) => _queues.containsKey('window:${profile.name}');

  /// The settings' "Open the browser window": the window of [profile] in
  /// front, at the recipe's site, and how that went ([onState] on each
  /// change; the last one is returned). An open window keeps its page when
  /// a question is being asked in it or it already shows the site: it only
  /// comes to front, the user watches the sending and the answer. Otherwise
  /// it opens the recipe's start page and waits up to [timeout] for it.
  /// A page whose last load failed is loaded anew. [again] ("Load again"):
  /// a new load whatever the page shows, the last error forgotten; only a
  /// question being asked keeps its page.
  Future<WebOpenStatus> openWindow(
    WebProfile profile,
    String recipeId, {
    String recipeFile = '',
    bool again = false,
    void Function(WebOpenStatus status)? onState,
    Duration timeout = const Duration(seconds: 30),
    Duration tick = const Duration(milliseconds: 250),
  }) async {
    final recipe = await recipeFor(WebChatAsk(recipeId: recipeId, recipeFile: recipeFile, prompt: ''));
    final site = recipe.host;
    WebOpenStatus status = WebOpenStatus(WebOpenState.loading, site: site);
    void report(WebOpenStatus next) {
      status = next;
      lastOpen[recipe.id] = next;
      onState?.call(next);
    }

    report(status);
    // One deadline for all of it: creating the window, reading its address,
    // the navigation, bringing it to front and the page answering. Any of
    // them may hang (WebView2 on Windows did, 2026-12-04).
    final sw = Stopwatch()..start();
    var stage = 'creating the browser window';
    Future<T> within<T>(Future<T> work) {
      final left = timeout - sw.elapsed;
      if (left <= Duration.zero) return Future.error(TimeoutException(stage));
      return work.timeout(left, onTimeout: () => throw TimeoutException(stage));
    }

    var keep = false;
    try {
      final page = await within(
        testWindow?.call(profile) ??
            (testPage != null
                ? Future.value(
                    testPage!(WebChatAsk(recipeId: recipeId, recipeFile: recipeFile, prompt: '', profile: profile)),
                  )
                : window().then((w) => w.page(profile))),
      );
      stage = 'reading the window\'s address';
      Uri? at;
      try {
        at = await within(page.currentUrl());
      } on TimeoutException {
        rethrow;
      } on Object {
        at = null;
      }
      // A failed load may leave the site's address in the window: not a page
      // to keep.
      final failedBefore = page is WebPageLoadErrors && (page as WebPageLoadErrors).loadError != null;
      keep = busy(profile) || (!again && !failedBefore && at != null && recipe.covers(at));
      if (page case final WebPageLoadErrors errors) errors.clearLoadError();
      if (!keep) {
        stage = 'starting the page\'s load';
        await within(page.open(recipe.start));
      }
      stage = 'bringing the window to front';
      await within(page.show());
      stage = 'waiting for the page';
      while (true) {
        final next = await within(_openState(page, recipe, keep));
        if (next != null) {
          report(next);
          break;
        }
        final left = timeout - sw.elapsed;
        if (left <= Duration.zero) throw TimeoutException(stage);
        await Future<void>.delayed(left < tick ? left : tick);
      }
    } on TimeoutException {
      report(
        WebOpenStatus(
          WebOpenState.failed,
          site: site,
          kept: keep,
          detail: stage == 'waiting for the page'
              ? 'the page did not open in ${timeout.inSeconds} s'
              : 'the browser did not answer in ${timeout.inSeconds} s ($stage)',
        ),
      );
    } on TranslationException catch (e) {
      report(WebOpenStatus(WebOpenState.failed, site: site, detail: e.message));
    } on WebPageClosed {
      report(WebOpenStatus(WebOpenState.failed, site: site, detail: 'the browser window was closed'));
    }
    log.info('web_window_state', {
      'recipe': recipe.id,
      'profile': profile.name,
      'state': status.state.name,
      'kept': keep,
      if (status.detail.isNotEmpty) 'detail': status.detail,
    });
    return status;
  }

  /// Where [page] stands for [recipe] now; null while it still loads.
  Future<WebOpenStatus?> _openState(WebPage page, WebRecipe recipe, bool kept) async {
    final site = recipe.host;
    if (page case WebPageLoadErrors(:final loadError?)) {
      return WebOpenStatus(WebOpenState.failed, site: site, detail: loadError, kept: kept);
    }
    final at = await page.currentUrl().catchError((Object _) => null);
    if (at == null || !recipe.covers(at)) return null;
    final ready = await page.call('ready', const {}).catchError((Object _) => null);
    if (ready is! Map || ready['ready'] != true) return null;
    final problem = await page
        .call('problem', {'recipe': recipe.json, 'domains': recipe.domains})
        .catchError((Object _) => null);
    final kind = problem is Map ? WebProblemKind.values.where((k) => k.name == problem['kind']).firstOrNull : null;
    return WebOpenStatus(
      switch (kind) {
        WebProblemKind.login => WebOpenState.signIn,
        WebProblemKind.check || WebProblemKind.consent => WebOpenState.check,
        _ => WebOpenState.opened,
      },
      site: site,
      kept: kept,
    );
  }

  /// Diagnostics for a chat AI that helps the user set the chat site up,
  /// after [request] (in the user's language): the site, the browser mode,
  /// where opening stopped and why, in short. Made even when the page cannot
  /// be read; it opens nothing. Without sign-in data, the query of any
  /// address (only scheme, host and path) or anything of the conversation.
  Future<String> diagnostics(WebChatAsk ask, {required String request, String program = ''}) async {
    WebRecipe? recipe;
    String recipeError = '';
    try {
      recipe = await recipeFor(ask);
    } on TranslationException catch (e) {
      recipeError = e.message;
    }
    final lines = <String>[
      request,
      '',
      '## Diagnostics (Comic Translate Screen, chat site in a browser)',
      if (program.isNotEmpty) '- Program: $program',
      '- System: ${Platform.operatingSystem}',
      if (recipe != null) ...[
        '- Site: ${recipe.name} (${recipe.host})',
        '- Recipe: ${ask.recipeFile.isNotEmpty ? 'own file ${p.basename(ask.recipeFile)}' : recipe.id}',
      ] else
        '- Recipe: cannot be read: ${safeText(recipeError)}',
      '- Browser: ${switch (ask.browser) {
        WebBrowser.window => 'the program\'s window ($windowEngine), profile "${ask.profile.name}"',
        WebBrowser.own => 'own Chrome or Edge through the extension',
      }}',
    ];
    if (ask.browser == WebBrowser.window) {
      if (Platform.isAndroid || Platform.isWindows) {
        lines.addAll(await (await window()).describe().catchError((Object _) => const <String>[]));
      }
      lines.add('- Window open: ${_window?.isOpen(ask.profile) == true ? 'yes' : 'no'}');
    } else {
      final bridge = _extension;
      lines.add('- Extension: ${bridge == null ? 'not started' : bridge.state.name}');
    }
    final open = recipe == null ? null : lastOpen[recipe.id];
    lines.add(
      '- Opening the site: ${open == null ? 'not tried since the program started' : '${open.state.name}'
                '${open.kept ? ' (the open window was kept)' : ''}${open.detail.isEmpty ? '' : ': ${safeText(open.detail)}'}'}',
    );
    if (recipe != null) {
      lines.add('- Last failure of a question: ${safeText(lastFailures[recipe.id] ?? 'none recorded')}');
    }
    // What the page shows, if it can be read in a moment: never opened here.
    final page = recipe == null ? null : _existingPage(ask, recipe);
    if (page == null) {
      lines.add('- Page: no browser window is open');
    } else {
      final at = await page
          .currentUrl()
          .timeout(const Duration(seconds: 3), onTimeout: () => null)
          .catchError((Object _) => null);
      lines.add('- Page address: ${at == null ? 'unknown (blank or not loaded)' : _plainUrl(at)}');
      if (at != null) lines.add('- On the recipe\'s site: ${recipe!.covers(at) ? 'yes' : 'no'}');
      if (page case WebPageLoadErrors(:final loadError?)) lines.add('- Load error: ${safeText(loadError)}');
      final ready = await page
          .call('ready', const {})
          .timeout(const Duration(seconds: 3), onTimeout: () => null)
          .catchError((Object e) => {'error': '$e'});
      lines.add(
        '- Page agent: ${switch (ready) {
          {'ready': true} => 'answers, the page is loaded',
          {'ready': false} => 'answers, the page is still loading',
          {'error': final e} => 'does not answer (${safeText('$e')})',
          _ => 'does not answer',
        }}',
      );
    }
    lines.add('');
    lines.add(webDiagnosticsPrivacy);
    return lines.join('\n');
  }

  /// The page of [ask] when its browser is open already, else null.
  WebPage? _existingPage(WebChatAsk ask, WebRecipe recipe) {
    if (testPage case final test?) return test(ask);
    if (ask.browser == WebBrowser.own) {
      final bridge = _extension;
      return bridge != null && bridge.state == ExtensionState.connected ? bridge.page(recipe) : null;
    }
    final window = _window;
    if (window == null || !window.isOpen(ask.profile)) return null;
    return window.openPage(ask.profile);
  }

  /// What [text] (an error, a load failure) may show in an export: every
  /// address cut to scheme, host and path (no query, fragment or user),
  /// what follows a "?" or "#" elsewhere left out, a file path cut to the
  /// file's name, at most [max] characters.
  static String safeText(String text, {int max = 240}) {
    var t = text.replaceAllMapped(_urlPattern, (m) {
      final url = Uri.tryParse(m[0]!);
      return url == null || !url.hasScheme ? '[address]' : _plainUrl(url);
    });
    t = t.replaceAllMapped(_opaquePattern, (m) => '[${m[1]!.toLowerCase()} address]');
    t = t.replaceAllMapped(_queryPattern, (m) => m[1]!);
    t = t.replaceAllMapped(_pathPattern, (m) => m[0]!.split(RegExp(r'[\\/]')).last);
    t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
    return t.length <= max ? t : '${t.substring(0, max)}…';
  }

  static final _urlPattern = RegExp(r'''[a-zA-Z][a-zA-Z0-9+.\-]*://[^\s"'<>(){}]+''');

  /// Addresses without "//" that may carry anything: told by their kind only.
  static final _opaquePattern = RegExp(
    r'''\b(data|mailto|blob|javascript|about|tel|sms):[^\s"'<>]*''',
    caseSensitive: false,
  );
  static final _queryPattern = RegExp(r'''([^\s?#"'<>]+)[?#][^\s"'<>]+''');
  static final _pathPattern = RegExp(
    r'''(?<![\w/])(?:[A-Za-z]:[\\/]|\\\\|/(?:home|Users|root|tmp|var|mnt|data)/)[^\s"'<>]*''',
  );

  /// The query parameters an address of a program's own recipe keeps in an
  /// export, by recipe, host and exact `name=value`: what that recipe needs
  /// to be understood (`udm=50`: Google's AI Mode). Nothing else is kept, and
  /// nothing at all for a recipe file of the user's or a copy of a program's
  /// recipe in the recipes folder (a same-named parameter there may be
  /// anything).
  static const builtInPublicParameters = <String, Map<String, Set<String>>>{'google_ai_mode': publicParameters};

  /// Query parameters known to be public, by host and exact `name=value`:
  /// kept in a file given to someone else ("To give to someone else"), in
  /// a recipe of anyone's or the settings (`udm=50`: Google's AI Mode).
  static const publicParameters = <String, Set<String>>{
    'www.google.com': {'udm=50'},
  };

  /// [json] (a recipe as read) for an export: every address in it without
  /// user, fragment or query, but the parameters in [keep] (host → exact
  /// `name=value`; see [builtInPublicParameters]).
  static Object? safeRecipe(Object? json, {Map<String, Set<String>> keep = const {}}) => switch (json) {
    final Map<Object?, Object?> m => {for (final e in m.entries) e.key: safeRecipe(e.value, keep: keep)},
    final List<Object?> l => [for (final v in l) safeRecipe(v, keep: keep)],
    final String s when _urlPattern.hasMatch(s) => s.replaceAllMapped(_urlPattern, (m) => _recipeUrl(m[0]!, keep)),
    _ => json,
  };

  static String _recipeUrl(String text, Map<String, Set<String>> keep) {
    final url = Uri.tryParse(text);
    if (url == null) return '[address]';
    final plain = _plainUrl(url);
    final scheme = url.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') return plain;
    final allowed = keep[url.host.toLowerCase()] ?? const {};
    final kept = {
      for (final e in url.queryParameters.entries)
        if (allowed.contains('${e.key}=${e.value}')) e.key: e.value,
    };
    return kept.isEmpty ? plain : '$plain?${Uri(queryParameters: kept).query}';
  }

  /// Whether [ask]'s recipe is the program's own, as it came (not a file of
  /// the user's, nor a copy of it in the recipes folder).
  bool _builtIn(WebChatAsk ask) =>
      ask.recipeFile.isEmpty && !File(p.join(recipesDir.path, '${ask.recipeId}$webRecipeExtension')).existsSync();

  /// [url] without its query, fragment or user: `https://site/path`.
  /// Never throws: an address of an unexpected kind becomes a placeholder.
  static String _plainUrl(Uri url) {
    try {
      final scheme = url.scheme.toLowerCase();
      if (scheme == 'http' || scheme == 'https') return url.hasAuthority ? '${url.origin}${url.path}' : scheme;
      // A file on someone's computer: its name only.
      if (scheme == 'file') return '[file ${url.pathSegments.where((s) => s.isNotEmpty).lastOrNull ?? ''}]';
      if (url.hasAuthority && url.host.isNotEmpty) return '$scheme://${url.host}${url.path}';
      return '[$scheme address]';
    } on Object {
      return '[address]';
    }
  }

  /// "Transfer the sign-in": what the user pasted ([input]: a token, or the
  /// cookies of a cookie extension) goes into the program's browser profile
  /// of [ask], for its recipe's site only; then the site's page opens there.
  /// For a site that signs in only through Google, which does not let one
  /// sign in inside a program's window: the user signs in in their own
  /// browser and brings the sign-in over. The values are kept nowhere else:
  /// not in the log, a settings template or a package for an AI.
  ///
  /// Counted are only the entries the browser shows it took ([cookies],
  /// [storage]); [failed] it did not take, [refused] protected cookies left
  /// out, [skipped] those of other sites. Off in releases
  /// ([webSessionTransferEnabled]).
  Future<({int cookies, int storage, int skipped, int failed, int refused})> transferSession(
    WebChatAsk ask,
    String input,
  ) async {
    if (!sessionTransfer) {
      throw TranslationException(
        'transferring a sign-in is turned off: sign in to the site in its window, or use your own browser',
        kind: TranslationErrorKind.config,
      );
    }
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
      failed: (r['failed'] as num?)?.toInt() ?? 0,
      refused: session.refused,
    );
    if (result.cookies + result.storage == 0) {
      throw TranslationException(
        'the browser took none of the sign-in (${result.failed} refused by it, ${result.refused} protected cookies '
        'left out): sign in to the site in its window instead',
        kind: TranslationErrorKind.other,
      );
    }
    log.info('web_session_transfer', {
      'recipe': recipe.id,
      'profile': ask.profile.name,
      'cookies': result.cookies,
      'storage': result.storage,
      'skipped': result.skipped,
      'failed': result.failed,
      'refused': result.refused,
    });
    return result;
  }

  /// The sign-in of [recipe]'s site in [profile]'s window, read by the
  /// browser: its cookies (protected ones too, with their protection and
  /// reach; none where the browser does not tell them: Android) and the
  /// local storage of the site's page of the recipe's exact origin (only
  /// the keys its recipe names, when it names any). For the user's own copy:
  /// "Copy the sign-in", a settings file locked with a password. Never in
  /// the log. [WebSession.refused]: cookies left out (Android).
  ///
  /// [allStorage]: a site whose sign-in keys are not known ([signInKeys]
  /// null) gives its whole local storage (drafts and settings may be in it
  /// too) only when the user chose so; else none of it.
  Future<WebSession> readSignIn(WebProfile profile, WebRecipe recipe, {bool allStorage = false}) async {
    final browser = await window();
    final all = await browser.cookiesOf(profile, recipe);
    final cookies = browser.cookieAttributesKnown ? all : const <WebCookie>[];
    final page = await browser.page(profile, hidden: true);
    await _onSite(page, recipe);
    final origin = recipe.start.origin;
    final storage = <String, String>{};
    // A page redirected elsewhere (another origin of the site): its storage
    // is not this sign-in's.
    final at = await page.currentUrl().catchError((Object _) => null);
    final keys = signInKeys(recipe);
    if (at != null && at.hasAuthority && at.origin == origin && (keys != null || allStorage)) {
      // The origin checked again by the page in the same call.
      final r = await page.call('signInStorage', {'domains': recipe.domains, 'origin': origin});
      if (r is Map && r['storage'] is Map) {
        for (final e in (r['storage'] as Map).entries) {
          if (e.key is! String || e.value is! String) continue;
          if (keys != null && !keys.contains(e.key)) continue;
          storage[e.key as String] = e.value as String;
        }
      }
    }
    log.info('web_sign_in_read', {
      'site': recipe.host,
      'cookies': cookies.length,
      'left_out': all.length - cookies.length,
      'storage': storage.length,
    });
    return WebSession(cookies: cookies, storage: storage, origin: origin, refused: all.length - cookies.length);
  }

  /// The local-storage keys of [recipe]'s sign-in: those its recipe names,
  /// else those a recipe of the program names for the same site (DeepSeek's
  /// `userToken`); null: none named, every entry of the site's exact origin.
  static Set<String>? signInKeys(WebRecipe recipe) {
    final own = recipe.session?.localStorage ?? const [];
    if (own.isNotEmpty) return own.toSet();
    final known = _builtInSignInKeys[recipe.host];
    return known == null ? null : {...known};
  }

  static const _builtInSignInKeys = {
    'chat.deepseek.com': ['userToken'],
  };

  /// [session] put into [profile]'s window for [recipe]'s site: the cookies
  /// by the browser itself (protected ones and their reach as they were),
  /// the local storage only on a page of its exact origin (after any
  /// redirect) and only the sign-in's keys ([signInKeys]); then the page
  /// loads anew and the outcome is told apart ([SignInWritten]).
  ///
  /// [allStorage]: as for [readSignIn], for a site whose keys are not known.
  Future<SignInWritten> writeSignIn(
    WebProfile profile,
    WebRecipe recipe,
    WebSession session, {
    Duration timeout = const Duration(seconds: 40),
    bool allStorage = false,
  }) async {
    final browser = await window();
    final cookies = [
      for (final c in session.cookies)
        if (c.domain.isEmpty)
          WebCookie(
            name: c.name,
            value: c.value,
            domain: recipe.start.host,
            path: c.path,
            expires: c.expires,
            secure: c.secure,
            sameSite: c.sameSite,
            httpOnly: c.httpOnly,
          )
        else
          c,
    ];
    final taken = cookies.isEmpty ? 0 : await browser.putCookies(profile, cookies);
    final page = await browser.page(profile, hidden: true);
    final keys = signInKeys(recipe);
    final entries = {
      for (final e in session.storage.entries)
        if (keys == null ? allStorage : keys.contains(e.key)) e.key: e.value,
    };
    var storage = 0;
    var wrongOrigin = false;
    final origin = session.origin.isNotEmpty ? session.origin : recipe.start.origin;
    if (entries.isNotEmpty) {
      await _onSite(page, recipe);
      final at = await page.currentUrl().catchError((Object _) => null);
      if (at == null || !at.hasAuthority || at.origin != origin) {
        wrongOrigin = true;
      } else {
        final r = await page.call('session', {
          'cookies': const [],
          'storage': entries,
          'domains': recipe.domains,
          'origin': origin,
        });
        if (r is Map && r['ok'] == false) wrongOrigin = true;
        if (r is Map) storage = (r['storage'] as num?)?.toInt() ?? 0;
      }
    }
    // The site reads its sign-in when its page loads.
    await page.open(recipe.start);
    var state = WebOpenState.failed;
    final sw = Stopwatch()..start();
    while (sw.elapsed < timeout) {
      await Future<void>.delayed(const Duration(milliseconds: 400));
      final now = await _openState(page, recipe, false).catchError((Object _) => null);
      if (now != null) {
        state = now.state;
        break;
      }
    }
    // Opened is not signed in (a public page opens too): the site's own sign
    // of a signed-in user, where its recipe names one.
    bool? signedIn;
    final marks = recipe.session?.signedIn ?? const [];
    if (state == WebOpenState.opened && marks.isNotEmpty) {
      final r = await page
          .call('present', {'locators': marks, 'origin': recipe.start.origin})
          .catchError((Object _) => null);
      signedIn = r is Map && r['present'] == true;
    }
    final written = SignInWritten(
      cookies: taken,
      cookiesOf: cookies.length,
      storage: storage,
      storageOf: entries.length,
      wrongOrigin: wrongOrigin,
      state: state,
      signedIn: signedIn,
    );
    log.info('web_sign_in_written', {
      'site': recipe.host,
      'cookies': taken,
      'of': cookies.length,
      'storage': storage,
      'storage_of': entries.length,
      'wrong_origin': wrongOrigin,
      'state': state.name,
      'signed_in': signedIn,
      'outcome': written.outcome.name,
    });
    return written;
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
      probe = 'the page could not be read: ${safeText('$e')}';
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
      json.convert(
        safeRecipe(recipe.json, keep: _builtIn(ask) ? builtInPublicParameters[recipe.id] ?? const {} : const {}),
      ),
      '```',
      '',
      'Its last failure: ${safeText(lastFailures[recipe.id] ?? 'none recorded')}',
      if (lastTraces[recipe.id] case final t?) ...[
        '',
        'How its last run went, step by step as the page agent did it (seconds since the start; "done" a step '
            'of the recipe done and "via" the locator that worked, "wait" why it waited, "fail" why it stopped; '
            'no text of the conversation):',
        '```',
        ...t.lines,
        '```',
        'It ended: ${t.end}.',
      ],
      'Browser: ${ask.browser == WebBrowser.own ? 'own Chrome or Edge (extension)' : 'the program\'s window ($windowEngine)'}; '
          'opening the site: ${lastOpen[recipe.id]?.state.name ?? 'not tried'}'
          '${lastOpen[recipe.id]?.detail.isNotEmpty == true ? ' (${safeText(lastOpen[recipe.id]!.detail)})' : ''}',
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

  /// A package for an AI to finish the recipe of the site the user recorded
  /// ([recording]): the format, the recording and its draft, and what the
  /// page offers when [profile]'s window still shows that site. Nothing is
  /// opened or loaded (the window may show another site by now: then only
  /// the recording and the draft go).
  Future<String> recordingPackage(WebProfile profile, WebRecording recording) async {
    final draft = draftRecipe(recording).recipe;
    final domains = [for (final d in (draft['domains'] as List?) ?? const []) '$d'];
    final site = domains.isEmpty ? '' : domains.first;
    // The exact origin recorded (scheme, host, port): a neighbour of the
    // same site (accounts.…) is another page.
    final recorded = Uri.tryParse(recording.start);
    final origin = recorded == null || !recorded.hasAuthority ? '' : webOrigin(recorded);
    final page = testPage?.call(WebChatAsk(recipeId: '', prompt: '', profile: profile)) ?? _window?.openPage(profile);
    String note;
    Object? probe;
    try {
      final url = page == null ? null : await page.currentUrl().catchError((Object _) => null);
      final same = url != null && origin.isNotEmpty && webOrigin(url) == origin;
      Object? read;
      if (page != null && same) read = await page.call('probe', const {});
      // Read from the same origin still (the page may have moved meanwhile).
      final readAt = read is Map ? Uri.tryParse('${read['url'] ?? ''}') : null;
      if (readAt != null && readAt.hasAuthority && webOrigin(readAt) == origin) {
        probe = read;
        note = 'What the page of $site offers now (visible fields, file fields and buttons):';
      } else if (page != null && same) {
        note = 'The page moved while it was read: only the recording and the draft are here.';
      } else {
        note = page == null
            ? 'The browser window is closed now: only the recording and the draft are here.'
            : 'The browser window shows another site now: only the recording and the draft are here.';
      }
    } on Object catch (e) {
      note = 'The page could not be read: ${safeText('$e')}';
    }
    const json = JsonEncoder.withIndent('  ');
    return [
      'I use Comic Translate Screen: it asks the chat of a web site in a browser through a "recipe", a JSON file of steps '
          'its page agent follows. I recorded what I do on ${site.isEmpty ? 'my site' : site}; the program made a draft '
          'recipe of it. Check it and finish it.',
      '',
      webRecipeGuide,
      '',
      'What I did, recorded by the program (what I typed, the answers and the text of the page are not kept); '
          '"part" is "setup" (readying the chat, once) or "steps" (a question, each time):',
      '```json',
      json.convert(recording.toJson()),
      '```',
      '',
      'The draft recipe:',
      '```json',
      json.convert(draft),
      '```',
      '',
      note,
      if (probe != null) ...['```json', json.convert(probe), '```'],
      '',
      'Answer with the whole recipe in one ```json block. Prefer locators by accessible name (aria:), '
          'placeholder or data-testid over CSS classes that look generated; keep a fallback in each list.',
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

  /// "Record what I do" in [profile]'s window: [op] is start, mark (the
  /// question starts here), read or stop. What the agent has recorded, or
  /// null (none going on, or the page went to another site: each site keeps
  /// its own).
  Future<WebRecording?> record(WebProfile profile, String op) async {
    final page =
        testPage?.call(WebChatAsk(recipeId: '', prompt: '', profile: profile)) ?? await (await window()).page(profile);
    if (op == 'start') await page.show();
    final r = await page.call('record', {'op': op});
    return r is Map ? WebRecording.fromJson(r.cast<String, Object?>()) : null;
  }

  /// [url] (https only) opened in [profile]'s window, shown: a site of the
  /// user's own, to record what they do there.
  Future<void> openAddress(WebProfile profile, Uri url) async {
    if (url.scheme != 'https' || !url.hasAuthority) throw ArgumentError('an https:// address');
    final page =
        testPage?.call(WebChatAsk(recipeId: '', prompt: '', profile: profile)) ?? await (await window()).page(profile);
    await page.open(url);
    await page.show();
  }

  /// [profile]'s window shown as it is, when it is open (nothing loads): to
  /// see what the site shows now. Whether it was open.
  Future<bool> showWindow(WebProfile profile) async {
    final w = _window;
    final page = w?.openPage(profile);
    if (page == null) return false;
    log.info('web_window_visibility', {
      'profile': profile.name,
      'shown': true,
      'by': 'user',
      if (_asking[profile] case final id?) 'during': 'ask$id',
    });
    await page.show();
    return true;
  }

  /// The developer tools of [profile]'s browser window (for a recipe: the
  /// field, the button and the answer's block).
  Future<void> openDevTools(WebProfile profile) async => (await window()).openDevTools(profile);

  /// Whether the "Clean" profile works here: not on an Android WebView that
  /// keeps one profile for both windows.
  Future<bool> cleanAvailable() async {
    if (!Platform.isAndroid) return true;
    final w = await window();
    return w is! AndroidBrowser || await w.profilesApart() != false;
  }

  /// The engine of the program's window here, as diagnostics and the
  /// packages for an AI name it.
  static String get windowEngine => Platform.isAndroid ? 'Android System WebView' : 'WebView2';

  /// Whether [openDevTools] works here (Windows).
  bool get hasDevTools => !Platform.isAndroid;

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

/// How a sign-in put back came out ([WebChatHost.writeSignIn]).
enum SignInOutcome {
  /// The site's sign of a signed-in user is there.
  restored,

  /// The site wants a sign-in: expired, or it asks anew.
  again,

  /// A check (a robot test, cookies) in the window first.
  check,

  /// Written, and the page opened; whether the account is open the program
  /// cannot tell (no sign of a signed-in user known for the site): look in
  /// the window.
  manual,

  /// The browser took none of it, or the page did not open.
  failed,
}

class SignInWritten {
  const SignInWritten({
    required this.cookies,
    required this.cookiesOf,
    required this.storage,
    required this.storageOf,
    required this.wrongOrigin,
    required this.state,
    this.signedIn,
  });

  final int cookies;
  final int cookiesOf;
  final int storage;
  final int storageOf;

  /// The site's page was of another origin than the sign-in's: its storage
  /// was not written.
  final bool wrongOrigin;
  final WebOpenState state;

  /// The site's sign of a signed-in user found (null: none known, or the page
  /// did not open).
  final bool? signedIn;

  SignInOutcome get outcome {
    if (cookies + storage == 0) return SignInOutcome.failed;
    return switch (state) {
      WebOpenState.signIn => SignInOutcome.again,
      WebOpenState.check => SignInOutcome.check,
      WebOpenState.opened => switch (signedIn) {
        true => SignInOutcome.restored,
        false => SignInOutcome.again,
        null => SignInOutcome.manual,
      },
      WebOpenState.loading || WebOpenState.failed => SignInOutcome.failed,
    };
  }
}

/// The events of one run, as lines for an AI: time since the start, the
/// event and its details (strings made safe: [WebChatHost.safeText]).
class RunTrace implements LogSink {
  final _sw = Stopwatch()..start();
  final lines = <String>[];

  /// At most this many lines (a long wait repeats itself).
  static const keep = 200;

  @override
  void write(LogEvent event) {
    if (lines.length >= keep) return;
    final name = event.event.startsWith('web_chat_') ? event.event.substring(9) : event.event;
    final data = {
      for (final e in event.data.entries)
        if (e.key != 'recipe' && e.key != 'stack')
          e.key: e.value is String ? WebChatHost.safeText(e.value as String) : e.value,
    };
    final line =
        '+${(_sw.elapsedMilliseconds / 1000).toStringAsFixed(1)} s $name ${jsonEncode(data, toEncodable: (o) => '$o')}';
    // A wait said again: once.
    String what(String l) => l.substring(l.indexOf(' s '));
    if (lines.isEmpty || what(lines.last) != what(line)) lines.add(line);
  }

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {}
}

/// Passes events on to [log] as they are.
class _ToLog implements LogSink {
  _ToLog(this.log);

  final EventLog log;

  @override
  void write(LogEvent event) => log.write(event);

  @override
  Future<void> flush() async {}

  @override
  Future<void> close() async {}
}

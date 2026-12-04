/// Runs a site recipe in a browser page through the page agent
/// (`assets/web_chat/agent.js`): opens the chat, calls the agent's steps a
/// few times a second until the answer, a problem the user has to solve
/// (a check, a sign-in) or a failure. The browser is behind [WebPage]: the
/// program's window or the user's Chrome through the extension. New in this
/// project.
library;

import 'dart:async';
import 'dart:convert';

import 'package:ct_core/ct_core.dart';

/// A page the agent cannot be reached in right now (it is loading).
class WebPageBusy implements Exception {
  /// The request may have run in the page before its answer was lost.
  const WebPageBusy([this.reason = '']) : notRun = false;

  /// The request did not reach the page (no agent there yet, the tab is
  /// elsewhere): asking again is safe.
  const WebPageBusy.notRun([this.reason = '']) : notRun = true;

  final String reason;
  final bool notRun;

  @override
  String toString() => 'the page is busy: $reason';
}

/// The browser window (or tab) was closed.
class WebPageClosed implements Exception {
  const WebPageClosed();

  @override
  String toString() => 'the browser window was closed';
}

/// One tab of a browser where the agent works.
abstract interface class WebPage {
  /// `window.__cts[method](args)`, the agent put into the page first when it
  /// is not there. Throws [WebPageBusy] while the page loads and
  /// [WebPageClosed] once it is closed.
  Future<Object?> call(String method, Map<String, Object?> args);

  /// Opens [url] in the page.
  Future<void> open(Uri url);

  /// Shows the window in front (a check to pass).
  Future<void> show();

  /// Hides the window (while everything works, when asked).
  Future<void> hide();

  /// The address of the page as the browser itself reports it (not the
  /// page's scripts); null while unknown.
  Future<Uri?> currentUrl();
}

/// A page that tells why it did not load (the program's window: WebView2
/// reports a failed navigation; a page without that cannot).
abstract interface class WebPageLoadErrors {
  /// The last failed load since [clearLoadError], in short; null: none.
  String? get loadError;
  void clearLoadError();
}

/// Where opening the site in the browser stands ("Open the browser window").
enum WebOpenState {
  /// The page is loading.
  loading,

  /// The page of the site opened and its agent answers.
  opened,

  /// The site wants the user to sign in.
  signIn,

  /// The site asks for a check or a consent the user answers in the window.
  check,

  /// The page did not open: a load error, or nothing in time.
  failed,
}

class WebOpenStatus {
  const WebOpenStatus(this.state, {required this.site, this.detail = '', this.kept = false});

  final WebOpenState state;

  /// The site as the user knows it (`www.google.com`).
  final String site;

  /// Why it failed, in short (a load error, "no answer in 30 s").
  final String detail;

  /// The window was open already: its page was kept, only brought to front.
  final bool kept;

  bool get done => state != WebOpenState.loading;
}

/// What the agent's banner says to the user, in the interface language.
class WebChatWords {
  const WebChatWords({
    required this.title,
    required this.problem,
    required this.continueLabel,
    required this.cancelLabel,
    required this.sentAsk,
    required this.waitLabel,
    required this.resendLabel,
    required this.sendUnknown,
  });

  final String title;

  /// What to do about a problem of [kind].
  final String Function(WebProblemKind kind) problem;
  final String continueLabel;
  final String cancelLabel;

  /// After a check that came once the message was sent: wait for its answer
  /// or send it again?
  final String sentAsk;
  final String waitLabel;
  final String resendLabel;

  /// The page's answer to "send" was lost: did the message go? Wait for its
  /// answer or send it again?
  final String sendUnknown;
}

/// What the user chose after a check that came once the message was sent.
enum _AfterSent { wait, resend }

/// The beginning (spaces made single) and the end (no spaces) of [prompt]:
/// how the agent finds the chat's copy of the message.
Map<String, String> promptMarker(String prompt) {
  final flat = prompt.replaceAll(RegExp(r'\s+'), ' ').trim();
  final squashed = prompt.replaceAll(RegExp(r'\s+'), '');
  return {
    'start': flat.substring(0, flat.length < 24 ? flat.length : 24),
    'tail': squashed.substring(squashed.length < 40 ? 0 : squashed.length - 40),
  };
}

class WebChatRunner {
  WebChatRunner({
    required this.words,
    this.tick = const Duration(milliseconds: 300),
    this.openWait = const Duration(seconds: 40),
    this.problemWait = const Duration(minutes: 10),
    this.onProblem,
    EventLog? log,
  }) : log = log ?? EventLog.silent();

  final WebChatWords Function() words;

  /// Between two calls of a waiting step.
  final Duration tick;

  /// For the site's page to open.
  final Duration openWait;

  /// For the user to pass a check.
  final Duration problemWait;

  /// Told when the site wants something of the user (the main window shows
  /// a notice).
  final void Function(WebProblemKind kind, WebRecipe recipe)? onProblem;
  final EventLog log;

  /// Times a run starts over after the user solved a problem.
  static const restarts = 3;

  /// The text of the chat's answer to [ask] by [recipe] in [page].
  Future<String> run(WebPage page, WebRecipe recipe, WebChatAsk ask, CancelToken cancel) async {
    if (recipe.maxPromptChars > 0 && ask.prompt.length > recipe.maxPromptChars) {
      throw TranslationException(
        'the message (${ask.prompt.length} characters) is longer than ${recipe.name} takes '
        '(${recipe.maxPromptChars}): lower "Bubbles in one message"',
        kind: TranslationErrorKind.config,
      );
    }
    if (ask.images.isNotEmpty && !recipe.images) {
      throw TranslationException(
        '${recipe.name} takes no pictures: turn off reading by the site, or use a recipe with "images"',
        kind: TranslationErrorKind.config,
      );
    }
    final images = [
      for (final (i, png) in ask.images.indexed)
        {'name': 'picture_${i + 1}.png', 'type': 'image/png', 'base64': base64Encode(png)},
    ];
    final marker = promptMarker(ask.prompt);
    // The exact addresses allowed for this question (the recipe's, which
    // [WebChatHost.checkRecipient] found among the allowed ones).
    final recipients = ask.recipients.isEmpty ? recipe.recipients : ask.recipients;
    // Time spent on the user's checks does not count.
    var budget = ask.timeout;
    final sw = Stopwatch()..start();
    void spend() {
      budget -= sw.elapsed;
      sw.reset();
      if (budget.isNegative) {
        throw TranslationException(
          '${recipe.name} gave no whole answer in ${ask.timeout.inSeconds} s',
          kind: TranslationErrorKind.timeout,
        );
      }
    }

    if (ask.hideWindow) {
      log.info('web_window_visibility', {'shown': false, 'by': 'run'});
      await page.hide();
    }
    var index = 0;
    Map<String, Object?> memo = {};
    var reopen = true;
    // The recipe's "setup" runs first on a page opened anew, not in a chat
    // kept open.
    var steps = recipe.steps;
    var json = recipe.json;
    for (var attempt = 0; ; attempt++) {
      if (reopen) {
        // "Continue in the open chat": a next message in the chat the user
        // opened (a restart, "Send again" too), while it shows the site.
        final kept = ask.keepPage && await _onRecipePage(page, recipe);
        if (kept) {
          log.info('web_chat_keep_page', {'recipe': recipe.id});
        } else {
          await _openStart(page, recipe, cancel);
        }
        steps = recipe.stepsFor(fresh: !kept);
        json = recipe.jsonFor(fresh: !kept);
        index = 0;
        memo = {};
      }
      reopen = true;
      var lastWhy = '';
      while (true) {
        cancel.throwIfCancelled();
        spend();
        final step = steps[index];
        // The prompt and the pictures are typed, attached and sent only on a
        // page at an address the user allowed, as the browser reports it now
        // (after any redirect); the agent checks its document again. On
        // another page of the recipe's sites (a sign-in, a check) the step
        // runs without them: the agent only looks for what the user must do.
        final carries =
            step.kind == WebStepKind.type || step.kind == WebStepKind.attach || step.kind == WebStepKind.send;
        var withhold = false;
        if (carries) {
          final at = await page.currentUrl();
          if (at == null || !recipe.covers(at)) {
            await _sleep(cancel);
            continue;
          }
          if (!recipients.contains(webOrigin(at))) {
            withhold = true;
            if (lastWhy != 'not allowed: ${webOrigin(at)}') {
              lastWhy = 'not allowed: ${webOrigin(at)}';
              log.info('web_chat_wait', {'recipe': recipe.id, 'step': index + 1, 'why': lastWhy});
            }
          }
        }
        Object? raw;
        // The answer to "send" lost: the message may have gone.
        var lost = false;
        try {
          raw = await page.call('step', {
            'recipe': json,
            // The agent checks them first, with what it took before the
            // page's scripts ran.
            'domains': recipe.domains,
            'origins': recipients,
            'index': index,
            'memo': memo,
            'marker': marker,
            if (step.kind == WebStepKind.type && !withhold) 'prompt': ask.prompt,
            if (step.kind == WebStepKind.attach && !withhold) 'images': images,
          });
        } on WebPageBusy catch (e) {
          if (step.kind != WebStepKind.send || e.notRun || withhold) {
            await _sleep(cancel);
            continue;
          }
          lost = true;
        } on WebPageClosed {
          throw TranslationException('the browser window was closed', kind: TranslationErrorKind.other);
        }
        if (!lost && raw is! Map) {
          if (step.kind != WebStepKind.send || withhold) {
            await _sleep(cancel);
            continue;
          }
          lost = true;
        }
        if (lost) {
          // Never sent again by itself: the user says whether it went.
          log.warn('web_chat_send_unknown', {'recipe': recipe.id, 'step': index + 1});
          sw.stop();
          final choice = await _ask(page, recipe, cancel, words().sendUnknown);
          sw
            ..reset()
            ..start();
          if (choice == _AfterSent.resend) break;
          index++;
          memo = {
            ...memo,
            'sent': DateTime.now().millisecondsSinceEpoch,
            'changed': null,
            'last': null,
            'started': <String, Object?>{},
          };
          continue;
        }
        raw as Map;
        final r = raw.cast<String, Object?>();
        memo = (r['memo'] as Map?)?.cast<String, Object?>() ?? memo;
        switch (r['state']) {
          case 'next':
            index = (r['index'] as num).toInt();
            log.info('web_chat_step', {
              'recipe': recipe.id,
              'done': step.kind.name,
              // Which locator found what (the recipe's words, no text of the page).
              if (step.kind == WebStepKind.send && memo['sentVia'] != null) 'via': memo['sentVia'],
            });
          case 'navigate':
            index = (r['index'] as num).toInt();
            final url = Uri.parse('${r['url']}');
            if (!recipe.covers(url)) {
              throw TranslationException(
                'the recipe "${recipe.id}" asked to open ${url.hasAuthority ? "${url.origin}${url.path}" : url.scheme}, outside its sites',
                kind: TranslationErrorKind.config,
              );
            }
            await _openReady(page, url, recipe, cancel);
          case 'wait':
            final why = '${r['why'] ?? ''}';
            if (why != lastWhy) log.info('web_chat_wait', {'recipe': recipe.id, 'step': index + 1, 'why': why});
            lastWhy = why;
            await _sleep(cancel);
          case 'done':
            log.info('web_chat_done', {'recipe': recipe.id, 'ms': ask.timeout.inMilliseconds - budget.inMilliseconds});
            return '${r['text'] ?? ''}';
          case 'problem':
            final problem = (r['problem'] as Map?)?.cast<String, Object?>() ?? const {};
            final kind =
                WebProblemKind.values.where((k) => k.name == problem['kind']).firstOrNull ?? WebProblemKind.error;
            log.warn('web_chat_problem', {'recipe': recipe.id, 'kind': kind.name, 'detail': '${problem['detail']}'});
            if (attempt >= restarts) {
              throw TranslationException('${recipe.name} keeps asking: ${kind.name}', kind: _kindOf(kind));
            }
            sw.stop();
            await _solve(page, recipe, kind, cancel);
            // Once the message may have gone, starting over could send it
            // twice: the user says whether to wait for its answer or send it
            // again.
            if (memo['sent'] != null && await _ask(page, recipe, cancel, words().sentAsk) == _AfterSent.wait) {
              reopen = false;
              // The step's own time starts anew after the check.
              memo = {...memo, 'changed': null, 'last': null, 'started': <String, Object?>{}};
            }
            sw
              ..reset()
              ..start();
            if (ask.hideWindow) {
              log.info('web_window_visibility', {'shown': false, 'by': 'run'});
              await page.hide();
            }
          case 'fail':
            log.warn('web_chat_fail', {'recipe': recipe.id, 'error': '${r['error']}'});
            throw TranslationException(
              'the recipe "${recipe.id}" does not fit the page of ${recipe.host} any more: ${r['error']}. '
              'Open the browser window to see the page; fix the recipe (Settings, the chat site)',
              kind: TranslationErrorKind.config,
            );
          default:
            await _sleep(cancel);
        }
        if (r['state'] == 'problem') break;
      }
    }
  }

  Future<void> _sleep(CancelToken cancel) async {
    await Future<void>.delayed(tick);
    cancel.throwIfCancelled();
  }

  /// Whether [page] shows a loaded page of [recipe]'s sites now.
  Future<bool> _onRecipePage(WebPage page, WebRecipe recipe) async {
    final at = await page.currentUrl().catchError((Object _) => null);
    if (at == null || !recipe.covers(at)) return false;
    try {
      final r = await page.call('ready', const {});
      return r is Map && r['ready'] == true;
    } on Object {
      return false;
    }
  }

  /// A new chat on the recipe's start page.
  Future<void> _openStart(WebPage page, WebRecipe recipe, CancelToken cancel) =>
      _openReady(page, recipe.start, recipe, cancel);

  Future<void> _openReady(WebPage page, Uri url, WebRecipe recipe, CancelToken cancel) async {
    // The document before: the page counts as open once another one is there
    // (right after open() the old one may still answer).
    Object? before;
    try {
      final r = await page.call('ready', const {});
      if (r is Map) before = r['doc'];
    } on WebPageBusy {
      before = null;
    } on WebPageClosed {
      before = null;
    }
    try {
      await page.open(url);
    } on WebPageClosed {
      throw TranslationException('the browser window was closed', kind: TranslationErrorKind.other);
    }
    final sw = Stopwatch()..start();
    while (sw.elapsed < openWait) {
      await _sleep(cancel);
      try {
        final r = await page.call('ready', const {});
        if (r is Map && r['ready'] == true && r['doc'] != before) {
          final at = Uri.tryParse('${r['url']}');
          if (at != null && at.scheme.startsWith('http')) return;
        }
      } on WebPageBusy {
        continue;
      } on WebPageClosed {
        throw TranslationException('the browser window was closed', kind: TranslationErrorKind.other);
      }
    }
    throw TranslationException(
      '${recipe.host} did not open in ${openWait.inSeconds} s',
      kind: TranslationErrorKind.network,
    );
  }

  /// Shows the page with the agent's banner and waits for the user: the
  /// problem gone, "Continue" or "Cancel".
  Future<void> _solve(WebPage page, WebRecipe recipe, WebProblemKind kind, CancelToken cancel) async {
    onProblem?.call(kind, recipe);
    final w = words();
    final banner = {
      'title': w.title,
      'text': w.problem(kind),
      'continueLabel': w.continueLabel,
      'cancelLabel': w.cancelLabel,
    };
    log.info('web_window_visibility', {'shown': true, 'by': 'problem'});
    await page.show();
    final sw = Stopwatch()..start();
    var shown = false;
    while (sw.elapsed < problemWait) {
      cancel.throwIfCancelled();
      try {
        if (!shown) {
          await page.call('banner', banner);
          shown = true;
        }
        final state = await page.call('bannerState', const {});
        if (state is Map) {
          if (state['action'] == 'cancel') {
            throw TranslationException('stopped at ${recipe.host}: ${kind.name}', kind: _kindOf(kind));
          }
          if (state['action'] == 'continue') return;
          // A new page (the check passed and went on) lost the banner.
          if (state['shown'] != true) shown = false;
        }
        final still = await page.call('problem', {'recipe': recipe.json, 'domains': recipe.domains});
        if (still == null) {
          await page.call('removeBanner', const {});
          return;
        }
      } on WebPageBusy {
        shown = false;
      } on WebPageClosed {
        throw TranslationException('the browser window was closed', kind: TranslationErrorKind.other);
      }
      await Future<void>.delayed(tick * 2);
    }
    throw TranslationException(
      '${recipe.host} still asks (${kind.name}) after ${problemWait.inMinutes} minutes',
      kind: _kindOf(kind),
    );
  }

  /// The banner's question when it is not known whether the message went
  /// ([text]: after a check that came once it was sent, or the page's
  /// answer to "send" lost): wait for the answer on the page, send again,
  /// or stop. Nothing is sent again without the user's word.
  Future<_AfterSent> _ask(WebPage page, WebRecipe recipe, CancelToken cancel, String text) async {
    final w = words();
    final banner = {
      'title': w.title,
      'text': text,
      'continueLabel': w.waitLabel,
      'resendLabel': w.resendLabel,
      'cancelLabel': w.cancelLabel,
    };
    log.info('web_window_visibility', {'shown': true, 'by': 'problem'});
    await page.show();
    final sw = Stopwatch()..start();
    var shown = false;
    while (sw.elapsed < problemWait) {
      cancel.throwIfCancelled();
      try {
        if (!shown) {
          await page.call('banner', banner);
          shown = true;
        }
        final state = await page.call('bannerState', const {});
        if (state is Map) {
          switch (state['action']) {
            case 'continue':
              return _AfterSent.wait;
            case 'resend':
              return _AfterSent.resend;
            case 'cancel':
              throw TranslationException(
                'stopped at ${recipe.host}; the message may have been sent',
                kind: TranslationErrorKind.config,
              );
          }
          if (state['shown'] != true) shown = false;
        }
      } on WebPageBusy {
        shown = false;
      } on WebPageClosed {
        throw TranslationException('the browser window was closed', kind: TranslationErrorKind.other);
      }
      await Future<void>.delayed(tick * 2);
    }
    throw TranslationException(
      'no answer to "wait or send again" at ${recipe.host}',
      kind: TranslationErrorKind.config,
    );
  }

  static TranslationErrorKind _kindOf(WebProblemKind kind) => switch (kind) {
    WebProblemKind.login => TranslationErrorKind.auth,
    WebProblemKind.limit => TranslationErrorKind.rateLimit,
    WebProblemKind.error => TranslationErrorKind.server,
    WebProblemKind.check || WebProblemKind.consent => TranslationErrorKind.config,
  };
}

/// The program's own browser windows for the chat sites (WebView2 on
/// Windows, through desktop_webview_window): one window per profile, each
/// with its own folder of cookies and sign-ins. "Clean" can be wiped with
/// one button, as if the browser were installed anew. WebView2 is the
/// system's Edge engine: Microsoft keeps it up to date, the program ships no
/// browser of its own. New in this project.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:desktop_webview_window/desktop_webview_window.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:path/path.dart' as p;

import 'chat_browser.dart';
import 'web_chat_runner.dart';
import 'win32_window.dart';

class WindowBrowser implements ChatBrowser {
  WindowBrowser({required this.profilesDir, required this.agentSource, required this.title, EventLog? log})
    : log = log ?? EventLog.silent();

  /// `web_chat/profiles` in the data folder: one folder per profile.
  final Directory profilesDir;

  /// The page agent (`assets/web_chat/agent.js`).
  final String agentSource;

  /// The window's title for a profile.
  final String Function(WebProfile profile) title;
  final EventLog log;

  final Map<WebProfile, _WindowPage> _pages = {};
  final Map<WebProfile, Future<_WindowPage>> _opening = {};

  Directory folderOf(WebProfile profile) => Directory(p.join(profilesDir.path, profile.name));

  /// Whether WebView2 is installed (Windows 10 may lack it).
  static Future<bool> available() => WebviewWindow.isWebviewAvailable();

  @override
  Future<WebPage> page(WebProfile profile, {bool hidden = false}) {
    final open = _pages[profile];
    if (open != null && !open.closed) return Future.value(open);
    return _opening[profile] ??= _create(profile, hidden).whenComplete(() {
      // Returning the removed entry would make this Future wait for itself.
      _opening.remove(profile);
    });
  }

  Future<_WindowPage> _create(WebProfile profile, bool hidden) async {
    if (!await available()) {
      throw TranslationException(
        'WebView2 is not installed: get the "Microsoft Edge WebView2 Runtime" from microsoft.com, or use '
        'your own Chrome or Edge with the extension',
        kind: TranslationErrorKind.config,
      );
    }
    setWebView2Arguments();
    final folder = folderOf(profile);
    await folder.create(recursive: true);
    final sw = Stopwatch()..start();
    // Hidden: made off every screen (nothing can flash before it is parked).
    final away = hidden && bornOffScreen ? offScreenPoint(1100) : null;
    final view = await WebviewWindow.create(
      configuration: CreateConfiguration(
        windowWidth: 1100,
        windowHeight: 820,
        windowPosX: away?.$1 ?? 0,
        windowPosY: away?.$2 ?? 0,
        useWindowPositionAndSize: away != null,
        title: title(profile),
        openHidden: hidden,
        windows: WindowsWebviewOptions(userDataFolder: folder.path, denyCameraAndMicrophone: true),
      ),
    );
    log.info('web_window_created', {'profile': profile.name, 'ms': sw.elapsedMilliseconds});
    // In every new document, before the site's own scripts.
    await view.addScriptToExecuteOnDocumentCreated(agentSource);
    final page = _WindowPage(view);
    _pages[profile] = page;
    // Made hidden: parked at once (a window never shown is not drawn).
    if (hidden) await page.hide();
    page.onNavigationRetry = (url, attempt) {
      log.warn('web_window_navigate_again', {'profile': profile.name, 'host': url.host, 'attempt': attempt});
    };
    page.onNavigationLost = (url, attempts) {
      log.warn('web_window_navigate_lost', {'profile': profile.name, 'host': url.host, 'attempts': attempts});
    };
    page._errors = view.onLoadError.listen((e) {
      page.loadError = e.description.isEmpty ? e.kind.name : e.description;
      log.warn('web_window_load_error', {'profile': profile.name, 'kind': e.kind.name, 'detail': e.description});
    });
    final hwnd = view.nativeWindowHandle;
    unawaited(
      view.onClose.then((_) {
        page.closed = true;
        forgetParked(hwnd);
        unawaited(page._errors?.cancel());
      }),
    );
    log.info('web_window_open', {'profile': profile.name, 'hidden': hidden});
    return page;
  }

  @override
  Future<List<WebCookie>> cookiesOf(WebProfile profile, WebRecipe recipe) async {
    final page = await this.page(profile, hidden: true) as _WindowPage;
    return [
      for (final c in await page.view.getAllCookies())
        if (cookieForRecipe(c.domain, recipe))
          WebCookie(
            name: c.name,
            value: c.value,
            domain: c.domain.startsWith('.') ? c.domain.substring(1) : c.domain,
            // WebView2 writes a cookie of the subdomains too as ".domain".
            hostOnly: !c.domain.startsWith('.'),
            path: c.path.isEmpty ? '/' : c.path,
            expires: c.sessionOnly ? null : c.expires?.toUtc(),
            secure: c.secure,
            httpOnly: c.httpOnly,
            sameSite: switch (c.sameSite) {
              0 => 'None',
              1 => 'Lax',
              2 => 'Strict',
              _ => '',
            },
          ),
    ];
  }

  @override
  bool get cookieAttributesKnown => true;

  @override
  Future<int> putCookies(WebProfile profile, List<WebCookie> cookies) async {
    final page = await this.page(profile, hidden: true) as _WindowPage;
    var taken = 0;
    for (final c in cookies) {
      try {
        await page.view.setCookie(
          WebviewCookie(
            name: c.name,
            value: c.value,
            // For the subdomains too only when the site made it so.
            domain: c.hostOnly ? c.domain : '.${c.domain}',
            path: c.path,
            expires: c.expires,
            secure: c.secure,
            httpOnly: c.httpOnly,
            sessionOnly: c.expires == null,
          ),
          sameSite: switch (c.sameSite) {
            'None' => 0,
            'Lax' => 1,
            'Strict' => 2,
            _ => -1,
          },
        );
        taken++;
      } on PlatformException catch (e) {
        log.warn('web_cookie_refused', {'profile': profile.name, 'domain': c.domain, 'error': e.message});
      }
    }
    return taken;
  }

  @override
  bool get hasDevTools => true;

  @override
  Future<List<String>> describe() async {
    final installed = await available().catchError((Object _) => false);
    return ['- WebView2 installed: ${installed ? 'yes' : 'no'}'];
  }

  /// The developer tools of [profile]'s window (opened when it is not):
  /// off until asked, then F12 and the page's "Inspect" work there too.
  @override
  Future<void> openDevTools(WebProfile profile) async {
    final page = await this.page(profile) as _WindowPage;
    await page.view.openDevToolsWindow();
    await page.show();
  }

  @override
  bool isOpen(WebProfile profile) => !(_pages[profile]?.closed ?? true);

  @override
  WebPage? openPage(WebProfile profile) => isOpen(profile) ? _pages[profile] : null;

  /// Closes the window of [profile] and deletes its folder: cookies,
  /// sign-ins, history, everything.
  @override
  Future<void> reset(WebProfile profile) async {
    await _close(profile);
    final folder = folderOf(profile);
    // WebView2 lets the files go a moment after its window closed.
    for (var attempt = 0; attempt < 10 && folder.existsSync(); attempt++) {
      try {
        await folder.delete(recursive: true);
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
    }
    if (folder.existsSync()) {
      throw FileSystemException('the profile folder is still in use', folder.path);
    }
    log.info('web_window_reset', {'profile': profile.name});
  }

  Future<void> _close(WebProfile profile) async {
    final page = _pages.remove(profile);
    if (page == null || page.closed) return;
    await page.view.close();
    await page.view.onClose.timeout(const Duration(seconds: 5), onTimeout: () {});
  }

  @override
  Future<void> dispose() async {
    for (final profile in [..._pages.keys]) {
      await _close(profile);
    }
  }
}

class _WindowPage implements WebPage, WebPageLoadErrors, WebPageDrawing {
  _WindowPage(this.view);

  final Webview view;
  bool closed = false;
  StreamSubscription<WebviewLoadError>? _errors;

  @override
  String? loadError;

  @override
  void clearLoadError() => loadError = null;

  @override
  Future<Object?> call(String method, Map<String, Object?> args) async {
    if (closed) throw const WebPageClosed();
    // The agent comes into every document before the page's own scripts
    // (addScriptToExecuteOnDocumentCreated) and cannot be replaced there. A
    // document without it (the blank page before the first one) gets
    // nothing: it is never put in later, when the page could already have
    // put something of its own in its place.
    final script =
        '(() => { const a = window.__cts; if (!a) return {"__noagent": true}; '
        'return a[${jsonEncode(method)}](${jsonEncode(args)}); })()';
    final Object? result;
    try {
      result = await view.evaluateJavaScript(script);
    } on PlatformException catch (e) {
      if (closed) throw const WebPageClosed();
      throw WebPageBusy(e.message ?? e.code);
    }
    if (result is Map && result['__noagent'] == true) throw const WebPageBusy.notRun('no agent');
    return result;
  }

  @override
  Future<void> open(Uri url) async {
    if (closed) throw const WebPageClosed();
    loadError = null;
    // WebView2 may let the first navigation of a new window go without
    // starting it (the window stayed dark until "Open the browser window"
    // was pressed again, 2026-12-04): asked again until it starts.
    final tries = await navigateUntilStarted(
      launch: () => view.launch(url.toString(), triggerOnUrlRequestEvent: false),
      started: _navigationStarted,
      wait: navigationStartWait,
      attempts: navigationAttempts,
      onRetry: (attempt) => onNavigationRetry?.call(url, attempt),
      stop: () => closed,
    );
    if (tries == 0) onNavigationLost?.call(url, navigationAttempts);
  }

  /// How long a navigation may take to start before it is asked again, and
  /// how many times it is asked.
  static const navigationStartWait = Duration(seconds: 3);
  static const navigationAttempts = 4;

  void Function(Uri url, int attempt)? onNavigationRetry;
  void Function(Uri url, int attempts)? onNavigationLost;

  /// Completes with true when the window reports a navigation (loading, or
  /// another address) or a load error, with false after [wait].
  Future<bool> _navigationStarted(Duration wait) {
    final before = view.navigationState.value;
    final done = Completer<bool>();
    late final Timer timer;
    late final void Function() check;
    void finish(bool started) {
      if (done.isCompleted) return;
      timer.cancel();
      view.navigationState.removeListener(check);
      done.complete(started);
    }

    check = () {
      final now = view.navigationState.value;
      if (now.isLoading || now.url != before.url || loadError != null) finish(true);
    };
    timer = Timer(wait, () => finish(false));
    view.navigationState.addListener(check);
    return done.future;
  }

  @override
  Future<void> show() async {
    if (closed) throw const WebPageClosed();
    showWindowInFront(view.nativeWindowHandle);
  }

  @override
  Future<bool> keepDrawing() async {
    if (closed || !isMinimized(view.nativeWindowHandle)) return false;
    parkWindow(view.nativeWindowHandle);
    return true;
  }

  /// Off every screen, still drawing (see [parkWindow]).
  @override
  Future<void> hide() async {
    if (closed) return;
    parkWindow(view.nativeWindowHandle);
  }

  /// As WebView2 reports it (its navigation state), not as the page says.
  @override
  Future<Uri?> currentUrl() async => closed ? null : Uri.tryParse(view.navigationState.value.url ?? '');
}

/// Calls [launch] until [started] (listening from before each call) tells
/// the navigation began, at most [attempts] times; the attempt it began on,
/// or 0 when it never did. [stop]: give up (the window was closed).
Future<int> navigateUntilStarted({
  required Future<void> Function() launch,
  required Future<bool> Function(Duration wait) started,
  required Duration wait,
  required int attempts,
  void Function(int attempt)? onRetry,
  bool Function()? stop,
}) async {
  for (var attempt = 1; attempt <= attempts; attempt++) {
    final began = started(wait);
    // A launch that never comes back is one that did not start.
    await launch().timeout(wait, onTimeout: () {});
    if (await began) return attempt;
    if (stop?.call() ?? false) return 0;
    if (attempt < attempts) onRetry?.call(attempt);
  }
  return 0;
}

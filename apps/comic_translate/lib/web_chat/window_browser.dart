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

import 'web_chat_runner.dart';
import 'win32_window.dart';

class WindowBrowser {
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

  /// The window of [profile], opened when it is not (hidden at first with
  /// [hidden]).
  Future<WebPage> page(WebProfile profile, {bool hidden = false}) {
    final open = _pages[profile];
    if (open != null && !open.closed) return Future.value(open);
    return _opening[profile] ??= _create(profile, hidden).whenComplete(() => _opening.remove(profile));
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
    final view = await WebviewWindow.create(
      configuration: CreateConfiguration(
        windowWidth: 1100,
        windowHeight: 820,
        title: title(profile),
        openHidden: hidden,
        windows: WindowsWebviewOptions(userDataFolder: folder.path, denyCameraAndMicrophone: true),
      ),
    );
    // In every new document, before the site's own scripts.
    await view.addScriptToExecuteOnDocumentCreated(agentSource);
    final page = _WindowPage(view);
    _pages[profile] = page;
    unawaited(view.onClose.then((_) => page.closed = true));
    log.info('web_window_open', {'profile': profile.name, 'hidden': hidden});
    return page;
  }

  /// Opens the window of [profile] at [url] and puts it in front (the
  /// settings' "Open the browser").
  Future<void> show(WebProfile profile, Uri url) async {
    final page = await this.page(profile);
    await page.open(url);
    await page.show();
  }

  /// Closes the window of [profile] and deletes its folder: cookies,
  /// sign-ins, history, everything.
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

  Future<void> dispose() async {
    for (final profile in [..._pages.keys]) {
      await _close(profile);
    }
  }
}

class _WindowPage implements WebPage {
  _WindowPage(this.view);

  final Webview view;
  bool closed = false;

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
    await view.launch(url.toString());
  }

  @override
  Future<void> show() async {
    if (closed) throw const WebPageClosed();
    showWindowInFront(view.nativeWindowHandle);
  }

  @override
  Future<void> hide() async {
    if (closed) return;
    hideWindow(view.nativeWindowHandle);
  }

  /// As WebView2 reports it (its navigation state), not as the page says.
  @override
  Future<Uri?> currentUrl() async => closed ? null : Uri.tryParse(view.navigationState.value.url ?? '');
}

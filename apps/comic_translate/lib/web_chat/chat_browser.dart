/// The program's own browser for the chat sites: one window per profile,
/// each with its own cookies and sign-ins. WebView2 on Windows
/// (`window_browser.dart`), the Android System WebView on Android
/// (`android_browser.dart`). New in this project.
library;

import 'package:ct_core/ct_core.dart';

import 'web_chat_runner.dart';

abstract interface class ChatBrowser {
  /// The window of [profile], opened when it is not (hidden at first with
  /// [hidden]).
  Future<WebPage> page(WebProfile profile, {bool hidden = false});

  /// Whether the window of [profile] is open.
  bool isOpen(WebProfile profile);

  /// The page of the open window of [profile] (null: none is open).
  WebPage? openPage(WebProfile profile);

  /// Closes the window of [profile] and deletes its cookies, sign-ins and
  /// history.
  Future<void> reset(WebProfile profile);

  /// Whether the developer tools open in a window of their own (Windows).
  bool get hasDevTools;

  /// The developer tools of [profile]'s window (opened when it is not).
  Future<void> openDevTools(WebProfile profile);

  /// For the diagnostics: the engine and whether it can work here, in short
  /// lines.
  Future<List<String>> describe();

  Future<void> dispose();
}

/// A page whose window may stop drawing when the user minimises it
/// (WebView2): [keepDrawing] puts it out of view in a way it keeps drawing;
/// true when it changed anything.
abstract interface class WebPageDrawing {
  Future<bool> keepDrawing();
}

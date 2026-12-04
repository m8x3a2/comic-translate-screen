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

  /// The cookies of [profile]'s browser that [recipe]'s sites get (their
  /// protected ones too): the sign-in, read by the browser itself.
  Future<List<WebCookie>> cookiesOf(WebProfile profile, WebRecipe recipe);

  /// Whether [cookiesOf] tells each cookie's protection and reach
  /// (HttpOnly, SameSite, the subdomains, the expiry): WebView2 does;
  /// Android's store gives names and values only, so a sign-in read there
  /// carries no cookies (they would come back weaker or wider than the site
  /// made them).
  bool get cookieAttributesKnown;

  /// [cookies] put into [profile]'s browser as they are (protected ones
  /// too); how many it took.
  Future<int> putCookies(WebProfile profile, List<WebCookie> cookies);

  Future<void> dispose();
}

/// Whether the browser sends the cookie of [domain] (".domain": the
/// subdomains too, as WebView2 writes it) to [recipe]'s site itself (its
/// start page's host): the sign-in of one site, never the others its recipe
/// may work on ([WebCookie.appliesTo]).
bool cookieForRecipe(String domain, WebRecipe recipe) {
  final dotted = domain.startsWith('.');
  return WebCookie(name: '', value: '', domain: dotted ? domain.substring(1) : domain, hostOnly: !dotted)
      .appliesTo(recipe.start.host);
}

/// A page whose window may stop drawing when the user minimises it
/// (WebView2): [keepDrawing] puts it out of view in a way it keeps drawing;
/// true when it changed anything.
abstract interface class WebPageDrawing {
  Future<bool> keepDrawing();
}

/// A question to a chat site in a browser (see `web_recipe.dart`): what a
/// plugin in the background asks the program's window to send, and the
/// settings both share. New in this project.
library;

import 'dart:typed_data';

import '../cancel.dart';

/// Where the chat site is opened.
enum WebBrowser {
  /// The program's own browser window (WebView2 on Windows).
  window,

  /// The user's Chrome or Edge, through the program's extension.
  own,
}

/// The program window's browser profiles: [main] keeps its sign-ins and
/// cookies, [clean] can be wiped with one button (as if reinstalled).
enum WebProfile { main, clean }

/// One message to the chat of a site and the pictures that go with it.
class WebChatAsk {
  const WebChatAsk({
    required this.recipeId,
    required this.prompt,
    this.recipeFile = '',
    this.images = const [],
    this.browser = WebBrowser.window,
    this.profile = WebProfile.main,
    this.timeout = const Duration(minutes: 3),
    this.hideWindow = false,
    this.page = '',
    this.host = '',
  });

  /// A recipe that comes with the program (or one in the recipes folder).
  final String recipeId;

  /// The user's own recipe file; when set, used instead of [recipeId].
  final String recipeFile;

  final String prompt;

  /// PNG pictures, in order.
  final List<Uint8List> images;
  final WebBrowser browser;
  final WebProfile profile;

  /// For the whole answer, waiting included (checks the user passes do not
  /// count).
  final Duration timeout;

  /// The program's window hides while everything works.
  final bool hideWindow;

  /// The page asked for, for the log.
  final String page;

  /// The site the user allowed sending to (the plugin's endpoint host): the
  /// recipe that runs must send there and nowhere else (see
  /// `WebRecipe.sendsOnlyTo`). A question with a prompt or pictures and no
  /// host is refused; the settings' buttons that only open the site send
  /// nothing.
  final String host;
}

/// Sends [ask] to the chat and gives the text of its answer. Throws a
/// `TranslationException` the user can act on (sign in, a check to pass, a
/// recipe the site outgrew), or `CancelledException`.
typedef WebChatPort = Future<String> Function(WebChatAsk ask, CancelToken cancel);

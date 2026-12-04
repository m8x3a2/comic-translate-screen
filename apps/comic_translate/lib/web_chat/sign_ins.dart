/// The sign-ins to chat sites the user carries (Settings → Chat sites,
/// "Export and import" locked with a password): which sites there are (the
/// program's recipes and the library's, one per site), and the site of a
/// sign-in brought from elsewhere. The sign-in itself is read and put back
/// by the program's browser (`WebChatHost.readSignIn` / `writeSignIn`),
/// protected cookies as they were. New in this project.
library;

import 'dart:convert';

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart' show builtInWebRecipes;

import 'recipe_library.dart' show starterRecipe;
import 'web_chat_host.dart';
import 'web_chat_runner.dart' show WebOpenState;

/// One recipe per site (the program's first, then the library's): where a
/// sign-in is read from and put back.
Future<List<WebRecipe>> signInSites(WebChatHost host) async {
  final out = <String, WebRecipe>{};
  for (final id in builtInWebRecipes.keys) {
    try {
      final r = await host.recipe(id);
      out.putIfAbsent(r.host, () => r);
    } on Object {
      // A recipe of the program that does not read: no site of it.
    }
  }
  for (final r in host.library.list()) {
    out.putIfAbsent(r.host, () => r.recipe);
  }
  return [...out.values];
}

/// The recipe a sign-in of [site] brought from elsewhere goes in by: one of
/// [sites] for it, else a simple one of its own (the site is known by its
/// address in the sign-in's text: [text]'s `start`).
WebRecipe recipeForSignIn(String site, String text, List<WebRecipe> sites) {
  for (final r in sites) {
    if (r.host == site) return r;
  }
  for (final r in sites) {
    if (r.covers(Uri(scheme: 'https', host: site))) return r;
  }
  return WebRecipe.fromJson(starterRecipe(site, Uri(scheme: 'https', host: site, path: '/')));
}

/// The site a sign-in's text names (`WebSession.toExportText`), or ''.
String signInSiteOf(String text) {
  try {
    final json = jsonDecode(text);
    return json is Map && json['format'] == webSignInFormat ? '${json['site'] ?? ''}' : '';
  } on FormatException {
    return '';
  }
}

/// How a sign-in put back came out, as the user reads it.
enum SignInOutcome { restored, again, check, failed }

SignInOutcome signInOutcome(WebOpenState state) => switch (state) {
  WebOpenState.opened => SignInOutcome.restored,
  WebOpenState.signIn => SignInOutcome.again,
  WebOpenState.check => SignInOutcome.check,
  WebOpenState.loading || WebOpenState.failed => SignInOutcome.failed,
};

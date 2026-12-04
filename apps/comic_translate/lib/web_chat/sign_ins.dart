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
/// [sites] of that very site (its host), else a simple one of its own at
/// the exact address the sign-in names (`start`, else the site's root):
/// never another site's recipe whose domains happen to cover the host.
WebRecipe recipeForSignIn(String site, String text, List<WebRecipe> sites) {
  for (final r in sites) {
    if (r.host == site) return r;
  }
  var start = Uri(scheme: 'https', host: site, path: '/');
  try {
    final json = jsonDecode(text);
    final named = json is Map ? Uri.tryParse('${json['start'] ?? ''}') : null;
    if (named != null && named.scheme == 'https' && named.host == site) start = named;
  } on FormatException {
    // The site's root.
  }
  return WebRecipe.fromJson(starterRecipe(site, start));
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

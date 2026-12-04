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

/// One recipe per site, by its exact origin (scheme, host, port; the
/// program's first, then the library's): where a sign-in is read from and
/// put back.
Future<List<WebRecipe>> signInSites(WebChatHost host) async {
  final out = <String, WebRecipe>{};
  for (final id in builtInWebRecipes.keys) {
    try {
      final r = await host.recipe(id);
      out.putIfAbsent(r.start.origin, () => r);
    } on Object {
      // A recipe of the program that does not read: no site of it.
    }
  }
  for (final r in host.library.list()) {
    out.putIfAbsent(r.recipe.start.origin, () => r.recipe);
  }
  return [...out.values];
}

/// The exact origin a sign-in's text is of: its `origin`, else its `start`'s,
/// else its site's over https; '' when none.
String signInOriginOf(String text) {
  try {
    final json = jsonDecode(text);
    if (json is! Map) return '';
    final origin = Uri.tryParse('${json['origin'] ?? ''}');
    if (origin != null && origin.hasAuthority) return origin.origin;
    final start = Uri.tryParse('${json['start'] ?? ''}');
    if (start != null && start.hasAuthority) return start.origin;
    final site = '${json['site'] ?? ''}';
    return site.isEmpty ? '' : Uri(scheme: 'https', host: site).origin;
  } on FormatException {
    return '';
  }
}

/// The recipe a sign-in brought from elsewhere goes in by: one of [sites]
/// of its exact origin, else a simple one of its own at the exact address
/// it names (`start`, else its origin's root). Never a recipe of the same
/// host on another port or scheme, nor another site's whose domains happen
/// to cover the host.
WebRecipe recipeForSignIn(String site, String text, List<WebRecipe> sites) {
  final origin = signInOriginOf(text);
  final want = origin.isNotEmpty ? origin : Uri(scheme: 'https', host: site).origin;
  for (final r in sites) {
    if (r.start.origin == want) return r;
  }
  var start = Uri.parse('$want/');
  try {
    final json = jsonDecode(text);
    final named = json is Map ? Uri.tryParse('${json['start'] ?? ''}') : null;
    if (named != null && named.hasAuthority && named.origin == want) start = named;
  } on FormatException {
    // The origin's root.
  }
  return WebRecipe.fromJson(starterRecipe(start.host, start));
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

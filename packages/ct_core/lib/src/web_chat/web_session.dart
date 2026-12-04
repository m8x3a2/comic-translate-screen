/// "Transfer the sign-in": what a user signed in to a chat site in their own
/// browser pastes, read into the cookies and local-storage entries the
/// program's browser gets for that site. Sites that sign in only through
/// Google cannot be signed in to inside the program's window, but many keep
/// a sign-in of their own once signed in (DeepSeek: `userToken` in local
/// storage). New in this project.
///
/// Nothing here is kept: the values go into the browser profile and nowhere
/// else (not the log, not a settings template, not a package for an AI).
library;

import 'dart:convert';

import 'web_recipe.dart';

/// The `format` of the program's sign-in text ([WebSession.toExportText]).
const webSignInFormat = 'cts-sign-in';

/// One cookie to set.
class WebCookie {
  const WebCookie({
    required this.name,
    required this.value,
    this.domain = '',
    this.path = '/',
    this.expires,
    this.secure = true,
    this.sameSite = '',
    this.httpOnly = false,
    this.hostOnly = true,
  });

  /// Whether the browser sends this cookie to [host]: one of that very host
  /// ([hostOnly]), or one of a parent domain of it (or the host itself).
  /// Cookies know no port: one host's two ports share them.
  bool appliesTo(String host) {
    final h = host.toLowerCase();
    final d = domain.toLowerCase();
    if (d.isEmpty) return false;
    return hostOnly ? h == d : (h == d || h.endsWith('.$d'));
  }

  final String name;
  final String value;

  /// Without a leading dot; empty: the page's own host.
  final String domain;
  final String path;

  /// Null: until the browser closes.
  final DateTime? expires;
  final bool secure;

  /// `Strict`, `Lax`, `None` or empty.
  final String sameSite;

  /// The site keeps it away from its own scripts. A page cannot set such a
  /// cookie: it would become one the page's scripts can read, so it is
  /// refused ([WebSession.refused]), not weakened.
  final bool httpOnly;

  /// For [domain] alone (true), or its subdomains too (false; written as
  /// `.domain` by Cookie-Editor and WebView2). Unknown: alone.
  final bool hostOnly;

  Map<String, Object?> toJson() => {
    'name': name,
    'value': value,
    if (domain.isNotEmpty) 'domain': domain,
    'path': path,
    if (expires != null) 'expires': expires!.toUtc().toIso8601String(),
    'secure': secure,
    if (sameSite.isNotEmpty) 'sameSite': sameSite,
    if (httpOnly) 'httpOnly': true,
    if (!hostOnly) 'hostOnly': false,
  };

  /// As Cookie-Editor exports it (the sign-in copied, or in a settings file).
  Map<String, Object?> toExport() => {
    'name': name,
    'value': value,
    'domain': hostOnly ? domain : '.$domain',
    'hostOnly': hostOnly,
    'path': path,
    'secure': secure,
    'httpOnly': httpOnly,
    if (expires != null) 'expirationDate': expires!.millisecondsSinceEpoch / 1000,
    'session': expires == null,
    'sameSite': switch (sameSite) {
      'Strict' => 'strict',
      'Lax' => 'lax',
      'None' => 'no_restriction',
      _ => 'unspecified',
    },
  };
}

/// What goes into the browser for one recipe's site.
class WebSession {
  const WebSession({
    this.cookies = const [],
    this.storage = const {},
    this.skipped = 0,
    this.refused = 0,
    this.origin = '',
  });

  /// The exact origin ([Uri.origin]) [storage] is of: written back only on a
  /// page of that origin. Empty: unknown (a sign-in pasted by hand).
  final String origin;

  final List<WebCookie> cookies;

  /// Local storage of the recipe's start page.
  final Map<String, String> storage;

  /// Cookies of other sites in what was pasted (left out).
  final int skipped;

  /// Protected cookies (HttpOnly) of the site: the program cannot put them
  /// in as the site set them, so it leaves them out.
  final int refused;

  bool get isEmpty => cookies.isEmpty && storage.isEmpty;

  /// The sign-in of [site] as text to keep or carry: the cookies as
  /// Cookie-Editor exports them, and the local storage ([parse] reads it
  /// back).
  String toExportText(String site, {String start = ''}) => const JsonEncoder.withIndent('  ').convert({
    'format': webSignInFormat,
    'site': site,
    if (origin.isNotEmpty) 'origin': origin,
    // The site's page as its recipe opens it: a sign-in brought to a device
    // without that recipe goes to this address, not to another site's.
    if (start.isNotEmpty) 'start': start,
    'cookies': [for (final c in cookies) c.toExport()],
    'localStorage': storage,
  });

  /// For the page agent.
  Map<String, Object?> toJson() => {
    'cookies': [for (final c in cookies) c.toJson()],
    'storage': storage,
  };

  /// Reads [input] for [recipe]: the export of a cookie extension (a JSON
  /// list, as Cookie-Editor or EditThisCookie write it), a `cookies.txt`
  /// (Netscape format), a JSON object of local-storage keys and cookie names
  /// to values, `name=value` lines, or the bare value of the one key the
  /// recipe's `session` names. Only cookies of the recipe's sites are taken.
  /// Throws a [FormatException] the user can act on.
  ///
  /// [protectedToo]: the browser takes protected (HttpOnly) cookies as they
  /// are (the program's window sets them itself, not the page), so they are
  /// kept, not refused.
  static WebSession parse(String input, WebRecipe recipe, {bool protectedToo = false}) {
    final text = input.trim();
    if (text.isEmpty) throw const FormatException('nothing was pasted');
    final keys = recipe.session;
    Object? json;
    if (text.startsWith('[') || text.startsWith('{')) {
      try {
        json = jsonDecode(text);
      } on FormatException {
        json = null;
      }
    }
    final cookies = <WebCookie>[];
    final storage = <String, String>{};
    // Pasted by hand: the storage is of the site's start page.
    var origin = recipe.start.origin;
    var skipped = 0;
    var refused = 0;
    // Only the cookies the browser sends to the site's own host (its start
    // page): not those of the other sites its recipe may work on.
    void cookie(WebCookie c) {
      final applies = c.domain.isEmpty || c.appliesTo(recipe.start.host);
      if (!applies) {
        skipped++;
      } else if (c.httpOnly && !protectedToo) {
        refused++;
      } else {
        cookies.add(c);
      }
    }

    void named(String name, String value) {
      final isCookie = keys != null && keys.cookies.contains(name) && !keys.localStorage.contains(name);
      if (isCookie) {
        cookie(WebCookie(name: name, value: value));
      } else {
        storage[name] = value;
      }
    }

    switch (json) {
      // The program's own sign-in text ([toExportText]): cookies and local
      // storage, of the exact origin it names, which must be the site's.
      case {'cookies': final List<Object?> list}:
        final m = json as Map;
        final from = '${m['origin'] ?? ''}';
        final site = '${m['site'] ?? ''}';
        if (from.isNotEmpty && from != recipe.start.origin) {
          throw FormatException('this sign-in is of $from, and the site chosen is ${recipe.start.origin}');
        }
        if (from.isEmpty && site.isNotEmpty && site != recipe.host) {
          throw FormatException('this sign-in is of $site, and the site chosen is ${recipe.host}');
        }
        origin = from.isNotEmpty ? from : recipe.start.origin;
        for (final item in list) {
          if (item is Map) cookie(_fromExport(item.cast<String, Object?>()));
        }
        final local = m['localStorage'];
        if (local is Map) {
          for (final e in local.entries) {
            if (e.key is String && e.value is String) storage[e.key as String] = e.value as String;
          }
        }
      case final List<Object?> list:
        for (final item in list) {
          if (item is! Map) throw const FormatException('a cookie export is a list of cookies');
          cookie(_fromExport(item.cast<String, Object?>()));
        }
      // Names and values, or (none of them a name the recipe lists) the
      // value itself: DeepSeek keeps a JSON object in `userToken`.
      case final Map<String, Object?> map
          when keys == null || map.keys.any((k) => keys.localStorage.contains(k) || keys.cookies.contains(k)):
        for (final e in map.entries) {
          named(e.key, e.value is String ? e.value! as String : jsonEncode(e.value));
        }
      case Map<String, Object?>():
        named(_onlyKey(keys!), text);
      default:
        final lines = [
          for (final l in const LineSplitter().convert(text))
            if (l.trim().isNotEmpty && !(l.startsWith('#') && !l.startsWith('#HttpOnly_'))) l,
        ];
        if (lines.isNotEmpty && lines.every((l) => l.split('\t').length >= 7)) {
          for (final l in lines) {
            cookie(_fromNetscape(l));
          }
        } else if (lines.every((l) => RegExp(r'^\s*[^=\s;]+\s*=').hasMatch(l)) &&
            (keys == null || lines.length > 1 || _namesKnown(lines, keys))) {
          for (final l in lines) {
            final i = l.indexOf('=');
            named(l.substring(0, i).trim(), l.substring(i + 1).trim());
          }
        } else {
          if (keys == null) {
            throw const FormatException(
              'the recipe does not say where the site keeps its sign-in: paste a cookie export or "name=value"',
            );
          }
          named(_onlyKey(keys), _unquote(text));
        }
    }
    final result = WebSession(cookies: cookies, storage: storage, skipped: skipped, refused: refused, origin: origin);
    if (result.isEmpty) {
      throw FormatException(
        refused > 0
            ? 'the sign-in of ${recipe.host} is in protected (HttpOnly) cookies, which the program cannot put in '
                  'safely: sign in to the site in its window instead'
            : 'nothing for ${recipe.host} in what was pasted ($skipped cookies of other sites)',
      );
    }
    return result;
  }

  /// The one key a bare value is for.
  static String _onlyKey(WebSessionKeys keys) {
    final all = [...keys.localStorage, ...keys.cookies];
    if (all.length != 1) throw FormatException('paste "name=value" for each of: ${all.join(', ')}, or a cookie export');
    return all.single;
  }

  static bool _namesKnown(List<String> lines, WebSessionKeys keys) {
    final name = lines.single.substring(0, lines.single.indexOf('=')).trim();
    return keys.localStorage.contains(name) || keys.cookies.contains(name);
  }

  static String _unquote(String s) =>
      s.length >= 2 && s.startsWith('"') && s.endsWith('"') && !s.substring(1, s.length - 1).contains('"')
      ? s.substring(1, s.length - 1)
      : s;

  /// Cookie-Editor / EditThisCookie: name, value, domain, path, secure,
  /// expirationDate (seconds), sameSite (`lax`, `strict`, `no_restriction`).
  static WebCookie _fromExport(Map<String, Object?> m) {
    final name = m['name'];
    final value = m['value'];
    if (name is! String || name.isEmpty || value is! String) {
      throw const FormatException('a cookie in the export has no name or value');
    }
    final expires = m['expirationDate'];
    final rawDomain = '${m['domain'] ?? ''}';
    return WebCookie(
      name: name,
      value: value,
      domain: _domain(rawDomain),
      // Cookie-Editor says it; else a ".domain" is one for the subdomains too.
      hostOnly: m['hostOnly'] is bool ? m['hostOnly']! as bool : !rawDomain.startsWith('.'),
      path: m['path'] is String && (m['path']! as String).isNotEmpty ? m['path']! as String : '/',
      expires: expires is num ? DateTime.fromMillisecondsSinceEpoch((expires * 1000).round(), isUtc: true) : null,
      secure: m['secure'] != false,
      httpOnly: m['httpOnly'] == true,
      sameSite: switch ('${m['sameSite'] ?? ''}'.toLowerCase()) {
        'strict' => 'Strict',
        'lax' => 'Lax',
        'no_restriction' || 'none' => 'None',
        _ => '',
      },
    );
  }

  /// `domain  flag  path  secure  expiry  name  value` (tabs).
  static WebCookie _fromNetscape(String line) {
    final f = line.split('\t');
    final httpOnly = f[0].startsWith('#HttpOnly_');
    final domain = httpOnly ? f[0].substring('#HttpOnly_'.length) : f[0];
    final expiry = int.tryParse(f[4]) ?? 0;
    return WebCookie(
      name: f[5],
      value: f.sublist(6).join('\t'),
      domain: _domain(domain),
      // The second field: TRUE when the subdomains get it too.
      hostOnly: f[1].toUpperCase() != 'TRUE',
      path: f[2].isEmpty ? '/' : f[2],
      secure: f[3].toUpperCase() == 'TRUE',
      expires: expiry > 0 ? DateTime.fromMillisecondsSinceEpoch(expiry * 1000, isUtc: true) : null,
      httpOnly: httpOnly,
    );
  }

  static String _domain(String d) => (d.startsWith('.') ? d.substring(1) : d).toLowerCase();
}

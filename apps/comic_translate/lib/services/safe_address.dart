/// Addresses made safe to give away (a settings file "to share", an error in a
/// bug report): an address keeps its scheme, host and path — no user, query
/// or fragment; a file path keeps the file's name. New in this project.
library;

final _urlPattern = RegExp(r'''[a-zA-Z][a-zA-Z0-9+.\-]*://[^\s"'<>(){}]+''');

/// Addresses without "//" that may carry anything: told by their kind only.
final _opaquePattern = RegExp(r'''\b(data|mailto|blob|javascript|about|tel|sms):[^\s"'<>]*''', caseSensitive: false);
final _queryPattern = RegExp(r'''([^\s?#"'<>]+)[?#][^\s"'<>]+''');
final _pathPattern = RegExp(r'''(?<![\w/])(?:[A-Za-z]:[\\/]|\\\\|/(?:home|Users|root|tmp|var|mnt|data)/)[^\s"'<>]*''');

/// What [text] (an error, a load failure) may show in an export: every
/// address cut to scheme, host and path, what follows a "?" or "#"
/// elsewhere left out, a file path cut to the file's name, at most [max]
/// characters.
String safeText(String text, {int max = 240}) {
  var t = text.replaceAllMapped(_urlPattern, (m) {
    final url = Uri.tryParse(m[0]!);
    return url == null || !url.hasScheme ? '[address]' : _plainUrl(url);
  });
  t = t.replaceAllMapped(_opaquePattern, (m) => '[${m[1]!.toLowerCase()} address]');
  t = t.replaceAllMapped(_queryPattern, (m) => m[1]!);
  t = t.replaceAllMapped(_pathPattern, (m) => m[0]!.split(RegExp(r'[\\/]')).last);
  t = t.replaceAll(RegExp(r'\s+'), ' ').trim();
  return t.length <= max ? t : '${t.substring(0, max)}…';
}

/// [json] (settings as read) with every address in its texts without user,
/// fragment or query.
Object? safeJson(Object? json) => switch (json) {
  final Map<Object?, Object?> m => {for (final e in m.entries) e.key: safeJson(e.value)},
  final List<Object?> l => [for (final v in l) safeJson(v)],
  final String s when _urlPattern.hasMatch(s) => s.replaceAllMapped(_urlPattern, (m) {
    final url = Uri.tryParse(m[0]!);
    return url == null ? '[address]' : _plainUrl(url);
  }),
  _ => json,
};

/// [url] without its query, fragment or user: `https://site/path`. Never
/// throws: an address of an unexpected kind becomes a placeholder.
String _plainUrl(Uri url) {
  try {
    final scheme = url.scheme.toLowerCase();
    if (scheme == 'http' || scheme == 'https') return url.hasAuthority ? '${url.origin}${url.path}' : scheme;
    // A file on someone's computer: its name only.
    if (scheme == 'file') return '[file ${url.pathSegments.where((s) => s.isNotEmpty).lastOrNull ?? ''}]';
    if (url.hasAuthority && url.host.isNotEmpty) return '$scheme://${url.host}${url.path}';
    return '[$scheme address]';
  } on Object {
    return '[address]';
  }
}

/// Recipes by a link (the owner's wish of 2026-12-05, as the repositories of
/// Mihon): the user gives one address — a list of recipes (`cts-recipes.json`)
/// or one recipe file — and its recipes go into the library; "Update" takes
/// what changed there. A recipe the user changed here is kept as it is (told);
/// one the user deleted is not brought back. A recipe still sends only where
/// the user allows (the program asks for each exact address).
///
/// The list: `{"name": "…", "recipes": ["deepseek.ctsrecipe.json",
/// {"url": "https://…/other.ctsrecipe.json"}]}` (or just the list), the
/// addresses relative to the list's. A GitHub page of a repository is read as
/// its `cts-recipes.json`.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import 'recipe_library.dart';

/// The name of the list of a repository (in the library: of the links).
const recipeRepoIndexName = 'cts-recipes.json';
const _reposName = 'my_repos.json';

/// At most this many recipes in a list, and bytes in one file.
const repoMaxRecipes = 100;
const repoMaxBytes = 1024 * 1024;

/// Why a link or a recipe of it was not taken.
class RepoException implements Exception {
  const RepoException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A recipe installed from a link: its entry, and the hashes of the text it
/// came as and of the file written (the file changed since: the user's).
class RepoInstalled {
  const RepoInstalled(this.id, this.remote, this.local);

  final String id;
  final String remote;
  final String local;

  Map<String, Object?> toJson() => {'id': id, 'remote': remote, 'local': local};

  static RepoInstalled? fromJson(Object? json) => json is Map && json['id'] is String
      ? RepoInstalled(json['id'] as String, '${json['remote'] ?? ''}', '${json['local'] ?? ''}')
      : null;
}

/// A link of the library.
class RecipeRepo {
  const RecipeRepo({required this.url, required this.name, this.installed = const {}, this.updated});

  /// As the user gave it.
  final String url;
  final String name;

  /// The address of each recipe → what it is here.
  final Map<String, RepoInstalled> installed;
  final DateTime? updated;

  Map<String, Object?> toJson() => {
    'url': url,
    'name': name,
    'installed': {for (final e in installed.entries) e.key: e.value.toJson()},
    if (updated != null) 'updated': updated!.toUtc().toIso8601String(),
  };

  static RecipeRepo? fromJson(Object? json) {
    if (json is! Map || json['url'] is! String) return null;
    final installed = <String, RepoInstalled>{};
    if (json['installed'] case final Map m) {
      for (final e in m.entries) {
        if (RepoInstalled.fromJson(e.value) case final i?) installed['${e.key}'] = i;
      }
    }
    return RecipeRepo(
      url: json['url'] as String,
      name: '${json['name'] ?? json['url']}',
      installed: installed,
      updated: DateTime.tryParse('${json['updated'] ?? ''}'),
    );
  }
}

/// What taking a link did.
class RepoResult {
  RepoResult(this.name);

  final String name;
  final added = <String>[];
  final updated = <String>[];

  /// Changed here by the user: kept as they are.
  final kept = <String>[];

  /// Recipe address → why it was not taken.
  final failed = <String, String>{};
}

/// The address to read for [link]: a GitHub page of a repository (or of a
/// file in it) as its raw file; only https (http for this computer, tests).
Uri repoAddress(String link) {
  final uri = Uri.tryParse(link.trim());
  if (uri == null || !uri.hasAuthority) throw const RepoException('not an address');
  final local = uri.host == 'localhost' || uri.host == '127.0.0.1';
  if (uri.scheme != 'https' && !(uri.scheme == 'http' && local)) {
    throw const RepoException('only https addresses');
  }
  if (uri.host == 'github.com') {
    final parts = uri.pathSegments.where((s) => s.isNotEmpty).toList();
    if (parts.length == 2) {
      return Uri.https('raw.githubusercontent.com', '/${parts[0]}/${parts[1]}/HEAD/$recipeRepoIndexName');
    }
    if (parts.length >= 5 && (parts[2] == 'blob' || parts[2] == 'tree')) {
      final rest = parts.sublist(4).join('/');
      final file = parts[2] == 'tree' ? '$rest/$recipeRepoIndexName' : rest;
      return Uri.https('raw.githubusercontent.com', '/${parts[0]}/${parts[1]}/${parts[3]}/$file');
    }
  }
  return uri;
}

/// The recipe addresses and the name of a list ([text], read at [base]); a
/// recipe file itself is a list of one.
({String name, List<Uri> recipes}) parseRepoIndex(String text, Uri base) {
  final check = RecipeCheck.of(text);
  final Object? json;
  try {
    json = jsonDecode(text.trim());
  } on FormatException {
    throw const RepoException('neither a list of recipes nor a recipe');
  }
  if (json is Map && json['steps'] != null && check.ok) {
    return (name: check.recipe!.name, recipes: [base]);
  }
  final list = json is Map ? json['recipes'] : json;
  if (list is! List) throw const RepoException('neither a list of recipes nor a recipe');
  final out = <Uri>[];
  for (final e in list) {
    final ref = e is String ? e : (e is Map ? '${e['url'] ?? e['file'] ?? ''}' : '');
    if (ref.trim().isEmpty) continue;
    final uri = base.resolve(ref.trim());
    if (!out.contains(uri)) out.add(uri);
  }
  if (out.length > repoMaxRecipes) throw const RepoException('more than $repoMaxRecipes recipes');
  final name = json is Map && '${json['name'] ?? ''}'.trim().isNotEmpty ? '${json['name']}'.trim() : base.host;
  return (name: name, recipes: out);
}

String _hash(String text) => sha256.convert(utf8.encode(text)).toString();

/// Reads [uri] as text (at most [repoMaxBytes]).
typedef RepoFetch = Future<String> Function(Uri uri);

Future<String> _fetch(Uri uri) async {
  final client = HttpClient()
    ..findProxy = HttpClient.findProxyFromEnvironment
    ..connectionTimeout = const Duration(seconds: 20)
    ..userAgent = 'ComicTranslateScreen-Recipes';
  try {
    final request = await client.getUrl(uri);
    final response = await request.close().timeout(const Duration(seconds: 30));
    if (response.statusCode != HttpStatus.ok) {
      await response.drain<void>();
      throw RepoException('HTTP ${response.statusCode}');
    }
    final bytes = <int>[];
    await for (final chunk in response.timeout(const Duration(seconds: 30))) {
      bytes.addAll(chunk);
      if (bytes.length > repoMaxBytes) throw const RepoException('the file is too large');
    }
    return utf8.decode(bytes, allowMalformed: true);
  } on SocketException catch (e) {
    throw RepoException('no connection: ${e.message}');
  } on HttpException catch (e) {
    throw RepoException('the connection broke: ${e.message}');
  } on TlsException catch (e) {
    throw RepoException('the secure connection broke: ${e.message}');
  } on TimeoutException {
    throw const RepoException('no answer in time');
  } finally {
    client.close(force: true);
  }
}

class RecipeRepos {
  RecipeRepos(this.library, {RepoFetch? fetch}) : _get = fetch ?? _fetch;

  final RecipeLibrary library;
  final RepoFetch _get;

  File get _file => File(p.join(library.dir.path, _reposName));

  List<RecipeRepo> list() {
    try {
      final json = jsonDecode(_file.readAsStringSync());
      return [for (final e in json is List ? json : const []) ?RecipeRepo.fromJson(e)];
    } on Object {
      return const [];
    }
  }

  void _save(List<RecipeRepo> repos) {
    library.dir.createSync(recursive: true);
    _file.writeAsStringSync(const JsonEncoder.withIndent('  ').convert([for (final r in repos) r.toJson()]));
  }

  /// One change of the links at a time (Codex's review of 60b1113: two
  /// links taken together, the one saved last dropped the other).
  Future<void> _queue = Future.value();

  Future<T> _one<T>(Future<T> Function() work) {
    final done = _queue.then((_) => work());
    _queue = done.then((_) {}, onError: (Object _) {});
    return done;
  }

  /// Takes the link [url] (anew, or updates it): its recipes into the library.
  Future<RepoResult> take(String url) => _one(() => _take(url));

  Future<RepoResult> _take(String url) async {
    final address = repoAddress(url);
    final index = parseRepoIndex(await _get(address), address);
    final old = list().where((r) => r.url == url.trim()).firstOrNull;
    final result = RepoResult(index.name);
    final installed = {...?old?.installed};
    for (final uri in index.recipes) {
      final key = uri.toString();
      try {
        final text = uri == address ? await _get(address) : await _get(repoAddress(key));
        final check = RecipeCheck.of(text);
        if (!check.ok) throw RepoException(check.error!);
        final remote = _hash(text);
        final was = installed[key];
        if (was != null) {
          final entry = library.byId(was.id);
          // Deleted here by the user: not brought back.
          if (entry == null) continue;
          if (was.remote == remote) continue;
          if (_hash(entry.file.readAsStringSync()) != was.local) {
            result.kept.add(entry.name);
            continue;
          }
          library.replace(was.id, text);
          installed[key] = RepoInstalled(was.id, remote, _hash(entry.file.readAsStringSync()));
          result.updated.add(entry.name);
          continue;
        }
        // The same recipe already here (pasted before): that entry.
        final same = library.list().where((r) => sameRecipeText(r.file.readAsStringSync(), text)).firstOrNull;
        final entry = same ?? library.add(text);
        installed[key] = RepoInstalled(entry.id, remote, _hash(entry.file.readAsStringSync()));
        if (same == null) result.added.add(entry.name);
      } on RepoException catch (e) {
        result.failed[key] = e.message;
      } on FormatException catch (e) {
        result.failed[key] = e.message;
      }
    }
    final repo = RecipeRepo(url: url.trim(), name: index.name, installed: installed, updated: DateTime.now());
    // The links as they are now (another instance may have changed them
    // meanwhile), this one put in.
    _save([
      for (final r in list())
        if (r.url != repo.url) r,
      repo,
    ]);
    return result;
  }

  /// Forgets the link [url]; its recipes stay in the library.
  Future<void> remove(String url) => _one(() async {
    _save([
      for (final r in list())
        if (r.url != url) r,
    ]);
  });
}

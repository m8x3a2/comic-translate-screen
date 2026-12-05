// Recipes by a link (the owner's wish of 2026-12-05, as Mihon's
// repositories): a list or one recipe file goes into the library; an update
// takes what changed there, keeps what the user changed here, does not bring
// back what the user deleted.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:comic_translate/web_chat/recipe_library.dart';
import 'package:comic_translate/web_chat/recipe_repos.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late RecipeLibrary library;
  final deepseek = File('test/fixtures/deepseek-webview-text-and-images.ctsrecipe.json').readAsStringSync();
  String named(String name, {String extra = ''}) {
    final json = (jsonDecode(deepseek) as Map).cast<String, Object?>();
    json['name'] = name;
    if (extra.isNotEmpty) json['notes'] = extra;
    return jsonEncode(json);
  }

  // What the "server" holds; what was asked of it.
  final files = <String, String>{};
  final asked = <String>[];
  RecipeRepos repos() => RecipeRepos(
    library,
    fetch: (uri) async {
      asked.add('$uri');
      final text = files['$uri'];
      if (text == null) throw const RepoException('HTTP 404');
      return text;
    },
  );

  setUp(() async {
    root = await Directory.systemTemp.createTemp('cts_repos');
    library = RecipeLibrary(Directory(p.join(root.path, 'web_chat', 'library')));
    files.clear();
    asked.clear();
  });
  tearDown(() => root.delete(recursive: true));

  test('addresses: https only (this computer by http, for tests); a GitHub page as its raw list', () {
    expect(() => repoAddress('http://example.com/cts-recipes.json'), throwsA(isA<RepoException>()));
    expect(() => repoAddress('file:///etc/passwd'), throwsA(isA<RepoException>()));
    expect(() => repoAddress('hello'), throwsA(isA<RepoException>()));
    expect(repoAddress('http://127.0.0.1:8080/r.json').toString(), 'http://127.0.0.1:8080/r.json');
    expect(
      repoAddress('https://github.com/someone/cts-recipes').toString(),
      'https://raw.githubusercontent.com/someone/cts-recipes/HEAD/cts-recipes.json',
    );
    expect(
      repoAddress('https://github.com/someone/r/tree/main/chats').toString(),
      'https://raw.githubusercontent.com/someone/r/main/chats/cts-recipes.json',
    );
    expect(
      repoAddress('https://github.com/someone/r/blob/main/a/x.ctsrecipe.json').toString(),
      'https://raw.githubusercontent.com/someone/r/main/a/x.ctsrecipe.json',
    );
  });

  test('a list: its recipes in, by addresses relative to it; a bad one told, the others taken', () async {
    files['https://example.com/chats/cts-recipes.json'] = jsonEncode({
      'name': 'Чаты Пети',
      'recipes': [
        'deepseek.ctsrecipe.json',
        {'url': 'https://cdn.example.com/other.ctsrecipe.json'},
        'broken.ctsrecipe.json',
        'missing.ctsrecipe.json',
      ],
    });
    files['https://example.com/chats/deepseek.ctsrecipe.json'] = named('DeepSeek Пети');
    files['https://cdn.example.com/other.ctsrecipe.json'] = named('Другой', extra: 'x');
    files['https://example.com/chats/broken.ctsrecipe.json'] = '{"name": "no steps"}';
    final r = await repos().take('https://example.com/chats/cts-recipes.json');
    expect(r.name, 'Чаты Пети');
    expect(r.added, ['DeepSeek Пети', 'Другой']);
    expect(r.failed.keys, [
      'https://example.com/chats/broken.ctsrecipe.json',
      'https://example.com/chats/missing.ctsrecipe.json',
    ]);
    expect(library.list().map((e) => e.name).toSet(), {'DeepSeek Пети', 'Другой'});
    final saved = repos().list().single;
    expect((saved.name, saved.installed.length), ('Чаты Пети', 2));
  });

  test(
    'update: a recipe changed there is replaced, one changed here kept, one deleted here not brought back',
    () async {
      const list = 'https://example.com/cts-recipes.json';
      files[list] = jsonEncode(['a.ctsrecipe.json', 'b.ctsrecipe.json', 'c.ctsrecipe.json']);
      files['https://example.com/a.ctsrecipe.json'] = named('A');
      files['https://example.com/b.ctsrecipe.json'] = named('B', extra: 'b');
      files['https://example.com/c.ctsrecipe.json'] = named('C', extra: 'c');
      await repos().take(list);
      final byName = {for (final e in library.list()) e.name: e};
      // Here: B renamed by the user (changed), C deleted.
      library.rename(byName['B']!.id, 'Моя B');
      library.delete(byName['C']!.id);
      // There: all three changed.
      files['https://example.com/a.ctsrecipe.json'] = named('A', extra: 'v2');
      files['https://example.com/b.ctsrecipe.json'] = named('B', extra: 'b v2');
      files['https://example.com/c.ctsrecipe.json'] = named('C', extra: 'c v2');
      final r = await repos().take(list);
      expect(r.updated, ['A']);
      expect(r.kept, ['Моя B']);
      expect(r.added, isEmpty);
      expect(library.list().map((e) => e.name).toSet(), {'A', 'Моя B'});
      expect(jsonDecode(library.byId(byName['A']!.id)!.file.readAsStringSync())['notes'], 'v2');
      expect(jsonDecode(library.byId(byName['B']!.id)!.file.readAsStringSync())['notes'], 'b');
      // Nothing changed there: nothing done.
      final again = await repos().take(list);
      expect(
        [again.added, again.updated, again.kept],
        [
          isEmpty,
          isEmpty,
          ['Моя B'],
        ],
      );
    },
  );

  test('a link to one recipe file; a recipe already here is not added twice; forgetting the link keeps them', () async {
    const one = 'https://example.com/deepseek.ctsrecipe.json';
    files[one] = named('Один');
    library.add(named('Один'));
    final r = await repos().take(one);
    expect(r.name, 'Один');
    expect(r.added, isEmpty, reason: 'the same recipe was pasted before');
    expect(library.list(), hasLength(1));
    expect(repos().list().single.installed, hasLength(1));
    await repos().remove(one);
    expect(repos().list(), isEmpty);
    expect(library.list(), hasLength(1));
  });

  test('two links taken at once: both kept, by one instance or two (Codex, 60b1113)', () async {
    files['https://a.example.com/r.ctsrecipe.json'] = named('A');
    files['https://b.example.com/r.ctsrecipe.json'] = named('B', extra: 'b');
    // The first link's file comes late: the second finishes first.
    final late = Completer<void>();
    final slow = RecipeRepos(
      library,
      fetch: (uri) async {
        if (uri.host == 'a.example.com') await late.future;
        return files['$uri']!;
      },
    );
    final first = slow.take('https://a.example.com/r.ctsrecipe.json');
    final second = repos().take('https://b.example.com/r.ctsrecipe.json');
    await second;
    late.complete();
    await first;
    expect(repos().list().map((r) => r.url).toSet(), {
      'https://a.example.com/r.ctsrecipe.json',
      'https://b.example.com/r.ctsrecipe.json',
    });
    // One instance: one change at a time, in order.
    final one = repos();
    files['https://c.example.com/r.ctsrecipe.json'] = named('C', extra: 'c');
    await Future.wait([
      one.take('https://c.example.com/r.ctsrecipe.json'),
      one.remove('https://a.example.com/r.ctsrecipe.json'),
    ]);
    expect(one.list().map((r) => r.url).toSet(), {
      'https://b.example.com/r.ctsrecipe.json',
      'https://c.example.com/r.ctsrecipe.json',
    });
  });

  test('neither a list nor a recipe; too many recipes', () async {
    files['https://example.com/x'] = '<html>hello</html>';
    await expectLater(repos().take('https://example.com/x'), throwsA(isA<RepoException>()));
    files['https://example.com/big'] = jsonEncode([for (var i = 0; i < repoMaxRecipes + 1; i++) 'r$i.json']);
    await expectLater(repos().take('https://example.com/big'), throwsA(isA<RepoException>()));
    expect(repos().list(), isEmpty);
  });
}

// The library of chat sites: a recipe added once (pasted, from a file, by a
// site's address) is there for the editor and the screen by the same entry;
// renamed, it keeps its file and id; a file chosen before the library is
// copied in; a data folder moved finds it again by the entry; a file gone is
// told, never replaced.

import 'dart:convert';
import 'dart:io';

import 'package:comic_translate/web_chat/recipe_library.dart';
import 'package:comic_translate/web_chat/sign_ins.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart' show webChatOcrId, webChatTranslatorId;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late RecipeLibrary library;
  final deepseek = File('test/fixtures/deepseek-webview-text-and-images.ctsrecipe.json').readAsStringSync();

  setUp(() async {
    root = await Directory.systemTemp.createTemp('cts_library');
    library = RecipeLibrary(Directory(p.join(root.path, 'web_chat', 'library')));
  });
  tearDown(() => root.delete(recursive: true));

  test('an AI\'s whole answer: the recipe found in it, checked, saved under the user\'s name', () {
    final answer = 'Here is the fixed recipe:\n\n```json\n$deepseek\n```\nTry it.';
    final check = RecipeCheck.of(answer);
    expect(check.ok, isTrue);
    expect(check.recipe!.images, isTrue);
    expect(check.recipe!.recipientLabel, 'https://chat.deepseek.com');
    final entry = library.add(answer, name: 'DeepSeek — перевод комиксов');
    expect(entry.name, 'DeepSeek — перевод комиксов');
    expect(entry.id, startsWith('my_'), reason: 'never the id of a recipe of the program');
    expect(entry.images, isTrue);
    expect(library.list().single.name, 'DeepSeek — перевод комиксов');
    // Not a recipe: the reason, nothing saved.
    expect(RecipeCheck.of('hello').ok, isFalse);
    expect(RecipeCheck.of('{"format": "cts-web-recipe"}').error, isNotEmpty);
    expect(() => library.add('{}'), throwsFormatException);
    expect(library.list(), hasLength(1));
  });

  test('two recipes of one site, renamed: the file and the id stay, the choice by id still finds it', () {
    final text = library.add(deepseek, name: 'Только перевод текста');
    final images = library.add(deepseek, name: 'Перевод с картинки');
    expect(text.id, isNot(images.id));
    library.rename(text.id, 'DeepSeek — текст');
    final renamed = library.byId(text.id)!;
    expect(renamed.name, 'DeepSeek — текст');
    expect(renamed.file.path, text.file.path);
    expect(library.byPath(images.file.path)!.name, 'Перевод с картинки');
    // A new recipe in its place (an AI fixed it): the name stays.
    library.replace(images.id, deepseek.replaceFirst('"images": true', '"images": false'));
    expect(library.byId(images.id)!.name, 'Перевод с картинки');
  });

  test('a site added by its address: a simple recipe of the agent\'s own finding, for that site only', () {
    final json = starterRecipe('Мой чат', Uri.parse('https://www.chat.example.com/new'));
    final recipe = WebRecipe.fromJson(json);
    expect(recipe.covers(Uri.parse('https://chat.example.com/c/1')), isTrue);
    expect(recipe.covers(Uri.parse('https://other.example.org/')), isFalse);
    expect(recipe.images, isFalse);
    final entry = library.add(jsonEncode(json), name: 'Мой чат');
    expect(entry.host, 'www.chat.example.com');
  });

  test('chosen before the library: copied in once for the editor and the screen, the same entry for both', () {
    final outside = File(p.join(root.path, 'Downloads', 'deepseek.ctsrecipe.json'))
      ..createSync(recursive: true)
      ..writeAsStringSync(deepseek);
    final s = AppSettings();
    s.plugins[webChatOcrId] = {'recipe_file': outside.path};
    s.screenTool = s.screenTool.copyWith(
      ocr: const ScreenOcrSettings().copyWith(
        values: {
          webChatOcrId: {'recipe_file': outside.path},
        },
      ),
      translatorValues: {
        webChatTranslatorId: {'recipe': 'deepseek'},
      },
    );
    expect(adoptRecipeFiles(s, library), isTrue);
    final entry = library.list().single;
    expect(entry.name, 'DeepSeek — текст и картинки');
    expect(s.plugins[webChatOcrId]!['recipe_file'], entry.file.path);
    expect(s.plugins[webChatOcrId]![libraryRecipeKey], entry.id);
    expect(s.screenTool.ocr!.values[webChatOcrId]![libraryRecipeKey], entry.id, reason: 'the same entry');
    expect(s.screenTool.translatorValues[webChatTranslatorId]!['recipe'], 'deepseek', reason: 'built-in untouched');
    // Nothing more to do the next time.
    expect(adoptRecipeFiles(s, library), isFalse);
    expect(library.list(), hasLength(1));
  });

  test('the data folder moved: the entry found by its id; a file gone told, not replaced', () {
    final entry = library.add(deepseek, name: 'DeepSeek');
    final s = AppSettings();
    s.plugins[webChatTranslatorId] = {
      'recipe_file': p.join(root.path, 'old', 'web_chat', 'library', '${entry.id}.ctsrecipe.json'),
      libraryRecipeKey: entry.id,
    };
    s.plugins[webChatOcrId] = {'recipe_file': p.join(root.path, 'gone.ctsrecipe.json')};
    final missing = <String>[];
    expect(adoptRecipeFiles(s, library, missing: missing.add), isTrue);
    expect(s.plugins[webChatTranslatorId]!['recipe_file'], entry.file.path);
    expect(missing, [p.join(root.path, 'gone.ctsrecipe.json')]);
    expect(s.plugins[webChatOcrId]!['recipe_file'], p.join(root.path, 'gone.ctsrecipe.json'), reason: 'kept as it was');
  });

  test('brought by an import: the same recipe linked to its entry; another one of the same id copied, not mixed', () {
    final entry = library.add(deepseek, name: 'DeepSeek — текст и картинки');
    final recipes = Directory(p.join(root.path, 'web_chat', 'recipes'))..createSync(recursive: true);
    // The export carried the library's copy (its name in the recipe itself).
    final same = File(p.join(recipes.path, p.basename(entry.file.path)))
      ..writeAsStringSync(entry.file.readAsStringSync());
    final s = AppSettings();
    s.plugins[webChatOcrId] = {'recipe_file': same.path, libraryRecipeKey: entry.id};
    expect(adoptRecipeFiles(s, library), isTrue);
    expect(s.plugins[webChatOcrId]!['recipe_file'], entry.file.path);
    expect(library.list(), hasLength(1));
    // Another device's recipe that happens to have this id: a copy of its own.
    final other = File(p.join(recipes.path, 'other.ctsrecipe.json'))
      ..writeAsStringSync(deepseek.replaceFirst('DeepSeek — текст и картинки', 'Чужой DeepSeek'));
    s.plugins[webChatTranslatorId] = {'recipe_file': other.path, libraryRecipeKey: entry.id};
    expect(adoptRecipeFiles(s, library), isTrue);
    expect(s.plugins[webChatTranslatorId]![libraryRecipeKey], isNot(entry.id));
    expect(library.list().map((r) => r.name), containsAll(['DeepSeek — текст и картинки', 'Чужой DeepSeek']));
  });

  test('Codex: an empty path never takes an entry by a local id; a missing file of another folder neither', () {
    final mine = library.add(deepseek, name: 'DeepSeek');
    final s = AppSettings();
    // Imported without the recipes: no file, the id of the other library.
    s.plugins[webChatOcrId] = {'recipe_file': '', libraryRecipeKey: mine.id};
    s.plugins[webChatTranslatorId] = {
      'recipe_file': p.join(root.path, 'elsewhere', 'deepseek.ctsrecipe.json'),
      libraryRecipeKey: mine.id,
    };
    expect(adoptRecipeFiles(s, library), isFalse);
    expect(s.plugins[webChatOcrId]!['recipe_file'], '');
    expect(s.plugins[webChatTranslatorId]!['recipe_file'], p.join(root.path, 'elsewhere', 'deepseek.ctsrecipe.json'));
  });

  test('every recipe of another library comes with an import, chosen or not, each once', () {
    final a = library.add(deepseek, name: 'Только перевод текста');
    final b = library.add(deepseek.replaceFirst('"images": true', '"images": false'), name: 'Перевод с картинки');
    final files = {
      for (final r in [a, b]) p.basename(r.file.path): r.file.readAsStringSync(),
    };
    final other = RecipeLibrary(Directory(p.join(root.path, 'other', 'web_chat', 'library')));
    expect(
      other.addAllFrom({...files, 'deepseek.ctsrecipe.json': deepseek}).values.map((r) => r.name),
      unorderedEquals(['Только перевод текста', 'Перевод с картинки']),
    );
    expect(other.byId(a.id)!.name, 'Только перевод текста', reason: 'the same id');
    // Again: nothing more, each file still tied to its entry.
    expect(other.addAllFrom(files).keys, unorderedEquals(files.keys));
    expect(other.list(), hasLength(2));
  });

  test('Codex: a chosen recipe whose id is taken here comes in once, and the choice goes to it', () {
    // This library already has an entry of that id, another recipe.
    final taken = library.add(deepseek, name: 'Мой DeepSeek');
    final theirs = deepseek.replaceFirst('DeepSeek — текст и картинки', 'Их DeepSeek');
    final recipesDir = Directory(p.join(root.path, 'web_chat', 'recipes'))..createSync(recursive: true);
    final name = '${taken.id}.ctsrecipe.json';
    // The import wrote the file and the settings point at it.
    final written = File(p.join(recipesDir.path, name))..writeAsStringSync(theirs);
    final s = AppSettings();
    s.plugins[webChatOcrId] = {'recipe_file': written.path, libraryRecipeKey: taken.id};
    for (var round = 0; round < 2; round++) {
      final imported = {
        for (final MapEntry(:key, :value) in library.addAllFrom({name: theirs}).entries)
          p.join(recipesDir.path, key): value,
      };
      adoptRecipeFiles(s, library, imported: imported);
      s.plugins[webChatOcrId] = {'recipe_file': written.path, libraryRecipeKey: taken.id};
    }
    expect(library.list().map((r) => r.name), unorderedEquals(['Мой DeepSeek', 'Их DeepSeek']), reason: 'once');
    final imported = {
      for (final MapEntry(:key, :value) in library.addAllFrom({name: theirs}).entries)
        p.join(recipesDir.path, key): value,
    };
    adoptRecipeFiles(s, library, imported: imported);
    expect(library.byId(s.plugins[webChatOcrId]![libraryRecipeKey]! as String)!.name, 'Их DeepSeek');
  });

  test('a sign-in brought from elsewhere: the site\'s recipe, else a simple one of its own', () {
    final mine = library.add(deepseek, name: 'DeepSeek');
    final text = const WebSession(storage: {'userToken': 't'}).toExportText('chat.deepseek.com');
    expect(signInSiteOf(text), 'chat.deepseek.com');
    expect(signInSiteOf('[]'), '');
    expect(recipeForSignIn('chat.deepseek.com', text, [mine.recipe]).name, 'DeepSeek');
    final otherText = const WebSession(storage: {'k': 'v'}).toExportText('chat.other.example');
    final other = recipeForSignIn('chat.other.example', otherText, [mine.recipe]);
    expect(other.covers(Uri.parse('https://chat.other.example/x')), isTrue);
    // Codex: a recipe whose domains cover the host is another site's: not taken;
    // the exact address the sign-in names is.
    final sub = const WebSession(origin: 'https://beta.deepseek.com')
        .toExportText('beta.deepseek.com', start: 'https://beta.deepseek.com/chat');
    final r = recipeForSignIn('beta.deepseek.com', sub, [mine.recipe]);
    expect(r.name, isNot('DeepSeek'));
    expect(r.start, Uri.parse('https://beta.deepseek.com/chat'));
    // Codex: the same host on another port is another site.
    final eight = WebRecipe.fromJson(starterRecipe('Port 8443', Uri.parse('https://chat.example.com:8443/')));
    final plain = WebRecipe.fromJson(starterRecipe('Port 443', Uri.parse('https://chat.example.com/')));
    final copy = const WebSession(origin: 'https://chat.example.com:8443')
        .toExportText('chat.example.com', start: 'https://chat.example.com:8443/c');
    expect(recipeForSignIn('chat.example.com', copy, [plain, eight]).name, 'Port 8443');
    expect(recipeForSignIn('chat.example.com', copy, [plain]).start, Uri.parse('https://chat.example.com:8443/c'));
  });

  test('sites: named with an address, their recipes under them, renamed, moved with them, deleted with them', () {
    final site = library.addSite('DeepSeek — перевод комиксов', Uri.parse('https://chat.deepseek.com/'));
    final text = library.add(deepseek, name: 'Только перевод текста');
    final pictures = library.add(deepseek, name: 'Перевод с картинки');
    expect(library.siteOf(text.recipe)!.name, 'DeepSeek — перевод комиксов');
    // The same origin added again: the one site, renamed.
    library.addSite('DeepSeek', Uri.parse('https://chat.deepseek.com/a'));
    expect(library.sites(), hasLength(1));
    library.renameSite(site.id, 'Мой DeepSeek');
    expect(library.sites().single.name, 'Мой DeepSeek');
    // Moved: its recipes follow the new address.
    library.moveSite(site.id, Uri.parse('https://beta.example.org/chat'));
    expect(library.byId(text.id)!.recipe.start, Uri.parse('https://beta.example.org/chat'));
    expect(library.byId(pictures.id)!.recipe.covers(Uri.parse('https://beta.example.org/x')), isTrue);
    expect(library.siteOf(library.byId(text.id)!.recipe)!.name, 'Мой DeepSeek');
    // Another library's sites come in when their origin is new here.
    library.mergeSites(
      jsonEncode([
        {'id': 'x', 'name': 'Другой', 'address': 'https://chat.other.example/'},
        {'id': 'y', 'name': 'Тот же', 'address': 'https://beta.example.org/'},
      ]),
    );
    expect(library.sites().map((s) => s.name), unorderedEquals(['Мой DeepSeek', 'Другой']));
    // Deleted with its recipes.
    library.deleteSite(site.id, recipes: true);
    expect(library.list(), isEmpty);
    expect(library.sites().map((s) => s.name), ['Другой']);
  });

  test('Codex: a site is not moved onto another\'s address: nothing written, each keeps its recipes', () {
    final a = library.addSite('А', Uri.parse('https://a.example.org/'));
    final b = library.addSite('Б', Uri.parse('https://b.example.org/chat'));
    final ra = library.add(jsonEncode(starterRecipe('А', a.address)), name: 'А');
    final rb = library.add(jsonEncode(starterRecipe('Б', b.address)), name: 'Б');
    expect(library.holderOf(Uri.parse('https://b.example.org/other'), origin: a.origin), 'Б');
    expect(library.moveSite(a.id, Uri.parse('https://b.example.org/other')), isFalse);
    expect(library.byId(ra.id)!.recipe.start, a.address, reason: 'its recipe untouched');
    expect({for (final s in library.sites()) s.name: s.address}, {'А': a.address, 'Б': b.address});
    // Deleting the first takes only its own recipe.
    library.deleteSite(a.id, recipes: true);
    expect(library.list().map((r) => r.id), [rb.id]);
    // Recipes of no site hold their address too; their own address is free.
    library.delete(rb.id);
    final loose = library.add(jsonEncode(starterRecipe('В', Uri.parse('https://c.example.org/'))), name: 'В');
    expect(library.holderOf(Uri.parse('https://c.example.org/x'), origin: b.origin), 'c.example.org');
    expect(library.moveSite(b.id, Uri.parse('https://c.example.org/x')), isFalse);
    expect(library.holderOf(Uri.parse('https://b.example.org/new'), origin: b.origin), isNull);
    expect(library.moveSite(b.id, Uri.parse('https://d.example.org/')), isTrue);
    expect(library.byId(loose.id)!.recipe.start, Uri.parse('https://c.example.org/'));
  });

  test('Codex: a move that would leave a recipe unreadable writes nothing; a site on this computer moves', () {
    final site = library.addSite('А', Uri.parse('https://a.example.org/chat'));
    final r = library.add(jsonEncode(starterRecipe('А', site.address)), name: 'А');
    final before = r.file.readAsStringSync();
    // Not a named site: no recipe starts there.
    expect(library.moveProblem(site.origin, Uri.parse('https://intranet/chat'))?.holder, isNull);
    expect(library.moveSite(site.id, Uri.parse('https://intranet/chat')), isFalse);
    // A name that covers a whole country: the recipe would not be read.
    expect(library.moveProblem(site.origin, Uri.parse('https://co.uk/chat'))?.error, contains('covers many sites'));
    expect(library.moveSite(site.id, Uri.parse('https://co.uk/chat')), isFalse);
    expect(r.file.readAsStringSync(), before, reason: 'the file untouched');
    expect(library.sites().single.address, site.address);
    expect(library.byId(r.id), isNotNull);
    // http:// on this computer is a recipe's address as the parser takes it.
    expect(library.moveSite(site.id, Uri.parse('http://localhost:3000/chat')), isTrue);
    expect(library.byId(r.id)!.recipe.start, Uri.parse('http://localhost:3000/chat'));
    expect(library.sites().single.address, Uri.parse('http://localhost:3000/chat'), reason: 'kept when read back');
  });

  test('Codex: an imported site named as one here, at another address, comes in under an id of its own', () {
    final here = library.addSite('Чат', Uri.parse('https://chat.one.example/'));
    library.mergeSites(
      jsonEncode([
        {'id': here.id, 'name': 'Чат', 'address': 'https://chat.two.example/'},
        {'id': here.id, 'name': 'Чат', 'address': 'https://chat.three.example/'},
        {'id': 'z', 'name': 'Тот же адрес', 'address': 'https://chat.one.example/x'},
      ]),
    );
    final sites = library.sites();
    expect(
      sites.map((s) => s.origin),
      unorderedEquals(['https://chat.one.example', 'https://chat.two.example', 'https://chat.three.example']),
    );
    expect(sites.map((s) => s.id).toSet(), hasLength(3), reason: 'every id its own');
    expect(sites.firstWhere((s) => s.origin == 'https://chat.one.example').name, 'Чат', reason: 'the one here kept');
  });

  test('Codex: steps that are not a list with "Accepts pictures" on: no throw, the check tells', () {
    final json = {...starterRecipe('Мой чат', Uri.parse('https://chat.example.com/')), 'steps': 'mistyped'};
    expect(setRecipeImages(json, true), isFalse);
    expect(RecipeCheck.of(jsonEncode(json)).ok, isFalse);
  });

  test('"Accepts pictures": images on, an attach step put before the typing once; off, images off', () {
    final json = starterRecipe('Мой чат', Uri.parse('https://chat.example.com/'));
    expect(setRecipeImages(json, true), isTrue);
    final steps = [for (final s in json['steps']! as List) (s as Map)['do']];
    expect(steps.indexOf('attach'), steps.indexOf('type') - 1);
    expect(json['images'], isTrue);
    expect(setRecipeImages(json, true), isFalse, reason: 'not twice');
    expect(WebRecipe.fromJson(json).images, isTrue);
    setRecipeImages(json, false);
    expect(WebRecipe.fromJson(json).images, isFalse);
  });
}

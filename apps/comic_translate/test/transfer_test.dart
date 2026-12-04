// "Export and import": parts chosen, keys only under a password, recipes
// carried, and an import applied all or nothing.

import 'dart:convert';
import 'dart:io';

import 'package:comic_translate/state/transfer.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

/// A store that refuses its second write.
class _FailingStore extends MemorySecretStore {
  _FailingStore(super.initial);

  var writes = 0;

  @override
  Future<void> write(String key, String value) async {
    if (++writes == 2) throw StateError('the store refused');
    await super.write(key, value);
  }
}

/// A store that writes once, then refuses every write (putting back too).
class _BrokenAfterFirst extends MemorySecretStore {
  _BrokenAfterFirst(super.initial);

  var writes = 0;

  @override
  Future<void> write(String key, String value) async {
    if (++writes > 1) throw StateError('the store broke');
    await super.write(key, value);
  }
}

void main() {
  final registry = builtInRegistry();
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('cts_transfer_'));
  tearDown(() => dir.deleteSync(recursive: true));

  AppSettings mine() {
    final s = AppSettings(translator: 'openrouter', theme: 'light', modelsDir: r'C:\models', useGpu: true)
      ..sourceLanguage = 'Japanese'
      ..uiScale = 0.7
      ..screenTool = const ScreenToolSettings(swipeToClose: true)
      ..plugins['${AppSettings.ownServerStoragePrefix}home'] = {'api_url': 'https://home.example.org/v1'}
      ..plugins['web_chat'] = {'recipe_file': p.join(dir.path, 'own', 'mine.ctsrecipe.json')};
    s.ownServerNames['home'] = 'Home';
    s.recentProjects.add(r'C:\a.ctsproj');
    return s;
  }

  test('only the chosen parts go; without keys nothing secret; an own recipe file goes by its name', () async {
    final text = await encodeTransfer(
      settings: mine(),
      parts: {TransferPart.screen, TransferPart.recipes, TransferPart.comic},
      registry: registry,
      secrets: const {'plugin.openrouter.api_key': 'fictional-key'},
      recipes: const {'mine.ctsrecipe.json': '{"id": "mine"}'},
    );
    expect(text, isNot(contains('fictional-key')));
    expect(text, isNot(contains('home.example.org')), reason: 'own servers not chosen');
    expect(text, isNot(contains('a.ctsproj')));
    final package = decodeTransfer(text);
    expect(package.parts, {TransferPart.comic, TransferPart.screen, TransferPart.recipes});
    expect(package.keys, isNull);
    expect(package.settings.translator, 'openrouter');
    expect(package.settings.screenTool.swipeToClose, isTrue);
    expect(package.settings.theme, AppSettings().theme, reason: 'the interface not chosen');
    expect(package.settings.plugins['web_chat']?['recipe_file'], 'mine.ctsrecipe.json');
    expect(package.recipes, {'mine.ctsrecipe.json': '{"id": "mine"}'});
  });

  test('the keys only under a password; the right one opens them', () async {
    await expectLater(
      encodeTransfer(settings: mine(), parts: {TransferPart.keys}, registry: registry, secrets: const {'k': 'v'}),
      throwsArgumentError,
    );
    final text = await encodeTransfer(
      settings: mine(),
      parts: {TransferPart.keys, TransferPart.servers},
      registry: registry,
      secrets: const {'plugin.openrouter.api_key': 'fictional-key'},
      password: 'right horse',
      iterations: 10000,
    );
    expect(text, isNot(contains('fictional-key')));
    final package = decodeTransfer(text);
    expect(package.settings.ownServerNames, {'home': 'Home'});
    expect(await openTransferKeys(package, 'right horse'), {'plugin.openrouter.api_key': 'fictional-key'});
    await expectLater(openTransferKeys(package, 'wrong horse'), throwsA(isA<TransferPasswordException>()));
  });

  test('applied to this device: the chosen parts only, its own things stay, the recipe file points here', () async {
    final package = decodeTransfer(
      await encodeTransfer(
        settings: mine(),
        parts: {TransferPart.comic, TransferPart.interface, TransferPart.recipes},
        registry: registry,
        recipes: const {'mine.ctsrecipe.json': '{}'},
      ),
    );
    final here = AppSettings(modelsDir: '/data/models', useGpu: false)
      ..uiScale = 1.1
      ..recentProjects.add('/b.ctsproj');
    final recipes = Directory(p.join(dir.path, 'recipes'));
    final next = settingsWithTransfer(here, package, {TransferPart.comic, TransferPart.recipes}, registry, recipes);
    expect((next.translator, next.sourceLanguage), ('openrouter', 'Japanese'));
    expect(next.theme, here.theme, reason: 'the interface was in the file but not ticked');
    expect((next.modelsDir, next.useGpu, next.uiScale), ('/data/models', false, 1.1));
    expect(next.recentProjects, ['/b.ctsproj']);
    expect(next.plugins['web_chat']?['recipe_file'], p.join(recipes.path, 'mine.ctsrecipe.json'));
  });

  test('Codex: without the recipes, neither the file nor the library entry of the other device is named', () async {
    final there = mine()
      ..plugins['web_chat'] = {
        'recipe_file': '/x/web_chat/library/my_deepseek.ctsrecipe.json',
        'library_recipe': 'my_deepseek',
      };
    final package = decodeTransfer(
      await encodeTransfer(settings: there, parts: {TransferPart.comic}, registry: registry),
    );
    final next = settingsWithTransfer(AppSettings(), package, {TransferPart.comic}, registry, Directory(dir.path));
    expect(next.plugins['web_chat']?['recipe_file'], '');
    expect(next.plugins['web_chat']?['library_recipe'], '', reason: 'another library\'s my_deepseek is another recipe');
  });

  test('sign-ins go only locked, only when chosen, never "to give to someone else"; the keys apart', () async {
    final secrets = {
      'plugin.openrouter.api_key': 'k',
      '${signInSecretPrefix}chat.example.com': '{"format":"cts-sign-in"}',
    };
    final onlySignIns = decodeTransfer(
      await encodeTransfer(
        settings: AppSettings(),
        parts: {TransferPart.signIns},
        registry: registry,
        secrets: secrets,
        password: 'right horse',
        iterations: 10000,
      ),
    );
    expect(onlySignIns.locked, isTrue);
    final opened = await openTransferKeys(onlySignIns, 'right horse');
    expect(opened.keys, ['${signInSecretPrefix}chat.example.com'], reason: 'no key without the keys part');
    final onlyKeys = await openTransferKeys(
      decodeTransfer(
        await encodeTransfer(
          settings: AppSettings(),
          parts: {TransferPart.keys},
          registry: registry,
          secrets: secrets,
          password: 'right horse',
          iterations: 10000,
        ),
      ),
      'right horse',
    );
    expect(onlyKeys.keys, ['plugin.openrouter.api_key']);
    await expectLater(
      encodeTransfer(
        settings: AppSettings(),
        parts: {TransferPart.signIns},
        registry: registry,
        share: true,
        password: 'x',
      ),
      throwsArgumentError,
    );
    await expectLater(
      encodeTransfer(settings: AppSettings(), parts: {TransferPart.signIns}, registry: registry),
      throwsArgumentError,
    );
  });

  test('every recipe of the library goes into the file, chosen or not', () async {
    final library = Directory(p.join(dir.path, 'web_chat', 'library'))..createSync(recursive: true);
    File(p.join(library.path, 'my_a.ctsrecipe.json')).writeAsStringSync('{"a": 1}');
    File(p.join(library.path, 'my_b.ctsrecipe.json')).writeAsStringSync('{"b": 1}');
    final recipes = await readRecipes(Directory(p.join(dir.path, 'none')), AppSettings(), library: library);
    expect(recipes.keys, unorderedEquals(['my_a.ctsrecipe.json', 'my_b.ctsrecipe.json']));
  });

  test('all or nothing: a key refused puts back the keys and recipes, the settings are not touched', () async {
    final store = _FailingStore({'a': 'old-a', 'b': 'old-b'});
    final recipes = Directory(p.join(dir.path, 'recipes'))..createSync();
    File(p.join(recipes.path, 'x.ctsrecipe.json')).writeAsStringSync('old x');
    var saved = 0;
    await expectLater(
      applyTransfer(
        next: AppSettings(theme: 'dark'),
        saveSettings: (_) async => saved++,
        store: store,
        recipesDir: recipes,
        secrets: const {'a': 'new-a', 'b': 'new-b'},
        recipes: const {'x.ctsrecipe.json': 'new x'},
      ),
      throwsStateError,
    );
    expect(saved, 0);
    expect(await store.read('a'), 'old-a');
    expect(await store.read('b'), 'old-b');
    expect(File(p.join(recipes.path, 'x.ctsrecipe.json')).readAsStringSync(), 'old x');
    // The settings refused at the end: the keys and recipes go back too
    // (a key that was not there before is taken away again).
    final store2 = MemorySecretStore({'a': 'old-a'});
    await expectLater(
      applyTransfer(
        next: AppSettings(theme: 'dark'),
        saveSettings: (_) async => throw const FileSystemException('disk full'),
        store: store2,
        recipesDir: recipes,
        secrets: const {'a': 'new-a', 'c': 'new-c'},
        recipes: const {'x.ctsrecipe.json': 'new x', 'y.ctsrecipe.json': 'new y'},
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(await store2.read('a'), 'old-a');
    expect(await store2.read('c'), isNull);
    expect(File(p.join(recipes.path, 'x.ctsrecipe.json')).readAsStringSync(), 'old x');
    expect(File(p.join(recipes.path, 'y.ctsrecipe.json')).existsSync(), isFalse);
  });

  test(
    'a backup of the build before (af5b37c, its own file): read with its password, this device keeps its own',
    () async {
      final package = decodeTransfer(File('test/fixtures/af5b37c.ctsbackup').readAsStringSync());
      expect(package.legacy, isNotNull);
      expect(package.locked, isTrue);
      await expectLater(unlockTransfer(package, 'wrong horse'), throwsA(isA<TransferPasswordException>()));
      final opened = await unlockTransfer(package, 'right horse');
      expect(opened.secrets.values, containsAll(['fictional-key-1', 'fictional-key-2']));
      expect(opened.package.settings.translator, 'openrouter');
      expect(opened.package.settings.ownServerNames, {'home': 'Home'});
      final here = AppSettings(modelsDir: '/data/models', useGpu: false)..recentProjects.add('/b.ctsproj');
      final next = settingsWithTransfer(here, opened.package, opened.package.parts, registry, dir);
      expect((next.translator, next.theme), ('openrouter', 'light'));
      expect(next.screenTool.swipeToClose, isTrue);
      expect(next.ownServerNames, {'home': 'Home'});
      expect((next.modelsDir, next.useGpu), ('/data/models', false), reason: 'this device\'s own');
      expect(next.recentProjects, ['/b.ctsproj']);
    },
  );

  test('one part imported changes no other: the comics\' recipe file, the screen\'s reading', () async {
    final from = AppSettings(translator: 'deepl')
      ..screenDetector = 'other_detector'
      ..screenTextPrep = 'other_prep'
      ..screenReadLevel = ReadLevel.high
      ..screenTool = const ScreenToolSettings(swipeToClose: true)
      ..plugins['web_chat'] = {'recipe_file': '/elsewhere/theirs.ctsrecipe.json'};
    final package = decodeTransfer(
      await encodeTransfer(settings: from, parts: {TransferPart.comic, TransferPart.screen}, registry: registry),
    );
    final here = mine();
    final ownFile = here.plugins['web_chat']!['recipe_file'];
    final recipes = Directory(p.join(dir.path, 'recipes'));
    // The screen alone: the comics' chat site keeps its own recipe file.
    final screenOnly = settingsWithTransfer(here, package, {TransferPart.screen}, registry, recipes);
    expect(screenOnly.screenTool.swipeToClose, isTrue);
    expect(screenOnly.screenDetector, 'other_detector');
    expect(screenOnly.translator, 'openrouter');
    expect(screenOnly.plugins['web_chat']?['recipe_file'], ownFile);
    // Nothing shared with the settings it was made from.
    screenOnly.plugins['web_chat']!['recipe_file'] = 'changed';
    expect(here.plugins['web_chat']!['recipe_file'], ownFile);
    // The comics alone: the screen's own reading stays.
    final comicOnly = settingsWithTransfer(here, package, {TransferPart.comic}, registry, recipes);
    expect(comicOnly.translator, 'deepl');
    expect(
      (comicOnly.screenDetector, comicOnly.screenTextPrep, comicOnly.screenReadLevel),
      (here.screenDetector, here.screenTextPrep, here.screenReadLevel),
    );
    // Their recipe file did not come (recipes not in the file): not pointed anywhere.
    expect(comicOnly.plugins['web_chat']?['recipe_file'], '');
  });

  test('the screen\'s OCR and translator recipe files go and point here too, apart from the comics\' one', () async {
    final own = Directory(p.join(dir.path, 'own'))..createSync();
    final comicFile = File(p.join(own.path, 'comic.ctsrecipe.json'))..writeAsStringSync('{"id": "comic"}');
    final ocrFile = File(p.join(own.path, 'screen_ocr.ctsrecipe.json'))..writeAsStringSync('{"id": "screen_ocr"}');
    final s = mine()
      ..plugins['web_chat'] = {'recipe_file': comicFile.path}
      ..screenTool = ScreenToolSettings(
        ocr: ScreenOcrSettings(
          engine: 'web_chat_ocr',
          values: {
            'web_chat_ocr': {'recipe_file': ocrFile.path},
          },
        ),
      );
    final recipes = await readRecipes(Directory(p.join(dir.path, 'none')), s);
    expect(recipes.keys, unorderedEquals(['comic.ctsrecipe.json', 'screen_ocr.ctsrecipe.json']));
    final package = decodeTransfer(
      await encodeTransfer(
        settings: s,
        parts: {TransferPart.comic, TransferPart.screen, TransferPart.recipes},
        registry: registry,
        recipes: recipes,
      ),
    );
    expect(package.settings.screenTool.ocr!.values['web_chat_ocr']!['recipe_file'], 'screen_ocr.ctsrecipe.json');
    final there = Directory(p.join(dir.path, 'there'));
    final next = settingsWithTransfer(AppSettings(), package, package.parts, registry, there);
    expect(next.plugins['web_chat']!['recipe_file'], p.join(there.path, 'comic.ctsrecipe.json'));
    expect(
      next.screenTool.ocr!.values['web_chat_ocr']!['recipe_file'],
      p.join(there.path, 'screen_ocr.ctsrecipe.json'),
    );
  });

  test('"to give to someone else": no login, query or fragment in any address', () async {
    final s = mine()
      ..plugins['${AppSettings.ownServerStoragePrefix}home'] = {
        'api_url': 'https://user:pass@home.example.org/v1?token=private&n=184239#frag',
      };
    final text = await encodeTransfer(settings: s, parts: {TransferPart.servers}, registry: registry, share: true);
    expect(text, contains('https://home.example.org/v1'));
    expect(text, isNot(contains('private')));
    expect(text, isNot(contains('pass@')));
    expect(text, isNot(contains('#frag')));
    expect(text, isNot(contains('184239')), reason: 'a number is no less private');
    // Kept as it is otherwise.
    final own = await encodeTransfer(settings: s, parts: {TransferPart.servers}, registry: registry);
    expect(own, contains('token=private'));
    // The recipes too, read as JSON (an escaped address as well); only a
    // parameter known to be public stays (Google's udm=50), a number does not.
    const recipe =
        '{"start": "https://www.google.com/search?udm=50&token=184239#x", '
        '"other": "https:\\/\\/example.invalid\\/chat?token=synthetic-fixture", "steps": []}';
    final shared = decodeTransfer(
      await encodeTransfer(
        settings: s,
        parts: {TransferPart.recipes},
        registry: registry,
        recipes: const {'mine.ctsrecipe.json': recipe},
        share: true,
      ),
    );
    final cleaned = jsonDecode(shared.recipes['mine.ctsrecipe.json']!) as Map;
    expect(cleaned['start'], 'https://www.google.com/search?udm=50');
    expect(cleaned['other'], 'https://example.invalid/chat');
    expect(shared.recipes['mine.ctsrecipe.json'], isNot(contains('184239')));
    // A recipe that does not read cannot be made safe: told, not given.
    await expectLater(
      encodeTransfer(
        settings: s,
        parts: {TransferPart.recipes},
        registry: registry,
        recipes: const {'broken.ctsrecipe.json': '{"start": "https://x.invalid/?token=1"'},
        share: true,
      ),
      throwsA(isA<TransferShareException>().having((e) => e.files, 'files', ['broken.ctsrecipe.json'])),
    );
    // For oneself: as it was.
    final kept = decodeTransfer(
      await encodeTransfer(
        settings: s,
        parts: {TransferPart.recipes},
        registry: registry,
        recipes: const {'mine.ctsrecipe.json': recipe},
      ),
    );
    expect(kept.recipes['mine.ctsrecipe.json'], recipe);
  });

  test('putting back fails too: told apart, with what stays changed', () async {
    // The settings refuse, and the store refuses every write after the first.
    final store = _BrokenAfterFirst({'a': 'old-a'});
    await expectLater(
      applyTransfer(
        next: AppSettings(),
        saveSettings: (_) async => throw const FileSystemException('disk full'),
        store: store,
        recipesDir: dir,
        secrets: const {'a': 'new-a'},
      ),
      throwsA(
        isA<TransferRollbackException>()
            .having((e) => e.keys, 'keys', ['a'])
            .having((e) => e.cause, 'cause', isA<FileSystemException>()),
      ),
    );
    expect(await store.read('a'), 'new-a', reason: 'what is left, as told');
  });

  test('not a file of these, or a recipe name with a folder in it: refused or left out', () async {
    for (final bad in ['', 'not json', '{"format": "other"}', '{"format": "cts-settings", "version": 1}']) {
      expect(() => decodeTransfer(bad), throwsA(isA<TransferFormatException>()), reason: bad);
    }
    final text = await encodeTransfer(
      settings: mine(),
      parts: {TransferPart.recipes},
      registry: registry,
      recipes: const {'ok.ctsrecipe.json': '{}', '../evil.ctsrecipe.json': '{}', r'..\evil2.json': '{}'},
    );
    expect(decodeTransfer(text).recipes.keys, ['ok.ctsrecipe.json']);
    final keysWithoutBox = (jsonDecode(text) as Map)..['parts'] = ['keys'];
    expect(() => decodeTransfer(jsonEncode(keysWithoutBox)), throwsA(isA<TransferFormatException>()));
  });
}

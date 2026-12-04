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

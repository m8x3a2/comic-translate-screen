// Translation profiles in use: taken from the editor or the screen as it
// works, put in place for the screen's own settings or the editor's, the
// one in use found, carried with the comics' part and merged by name.

import 'dart:io';

import 'package:comic_translate/state/transfer.dart';
import 'package:comic_translate/state/translation_profiles.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  const key = TranslationProfile(name: 'Мой ключ', translator: 'openrouter', ocr: 'default');
  const deepseek = TranslationProfile(
    name: 'DeepSeek',
    translator: 'web_chat',
    translatorValues: {'library_recipe': 'my_deepseek'},
    ocr: 'web_chat_ocr',
  );

  test('the screen "as in the editor": a profile changes the editor, and the screen follows', () {
    final s = AppSettings(translator: 'openrouter')..translationProfiles = [key, deepseek];
    expect(activeProfile(s, screen: false)?.name, 'Мой ключ');
    expect(activeProfile(s, screen: true)?.name, 'Мой ключ', reason: 'the screen reads as the editor');
    applyProfile(s, deepseek, screen: true);
    expect(s.translator, 'web_chat');
    expect(activeProfile(s, screen: false)?.name, 'DeepSeek');
    expect(activeProfile(s, screen: true)?.name, 'DeepSeek');
  });

  test('the screen with its own settings: a profile for it changes the screen alone', () {
    final s = AppSettings(
      translator: 'openrouter',
      screenTool: const ScreenToolSettings(profile: ScreenProfile.own),
    )..translationProfiles = [key, deepseek];
    applyProfile(s, deepseek, screen: true);
    expect(s.translator, 'openrouter', reason: "the editor's stays");
    expect(s.screenTool.translator, 'web_chat');
    expect(s.screenTool.ocr!.engine, 'web_chat_ocr');
    expect(activeProfile(s, screen: true)?.name, 'DeepSeek');
    expect(activeProfile(s, screen: false)?.name, 'Мой ключ');
    // Saved from the screen: as it works now.
    final now = profileNow(s, screen: true, name: 'С экрана');
    expect(now.sameAs(deepseek), isTrue);
    saveProfile(s, now);
    saveProfile(s, now.named('DeepSeek'));
    expect(s.translationProfiles.map((p) => p.name), [
      'Мой ключ',
      'DeepSeek',
      'С экрана',
    ], reason: 'same name replaced');
  });

  test('carried with the comics\' part; on import those of other names stay', () async {
    final registry = builtInRegistry();
    final there = AppSettings()..translationProfiles = [deepseek];
    final package = decodeTransfer(
      await encodeTransfer(settings: there, parts: {TransferPart.comic}, registry: registry),
    );
    final here = AppSettings()..translationProfiles = [key, deepseek.named('DeepSeek').copyWithName()];
    final next = settingsWithTransfer(here, package, {TransferPart.comic}, registry, Directory.systemTemp);
    expect(next.translationProfiles.map((p) => p.name), ['Мой ключ', 'DeepSeek']);
    expect(next.translationProfiles.last.sameAs(deepseek), isTrue);
  });

  test('a profile\'s recipe file: never this device\'s path in the file; pointing here after an import', () async {
    final registry = builtInRegistry();
    // This device's own path (its user's name in it).
    final local = p.join('/home', 'someone', '.local', 'cts', 'web_chat', 'library', 'my_deepseek.ctsrecipe.json');
    final there = AppSettings()
      ..translationProfiles = [
        deepseek.withValues(translator: {'library_recipe': 'my_deepseek', 'recipe_file': local}),
      ];
    for (final share in [false, true]) {
      final text = await encodeTransfer(
        settings: there,
        parts: {TransferPart.comic, TransferPart.recipes},
        registry: registry,
        recipes: const {'my_deepseek.ctsrecipe.json': '{}'},
        share: share,
      );
      expect(text, isNot(contains('someone')), reason: share ? 'to give away' : 'to myself');
      expect(text, contains('"recipe_file": "my_deepseek.ctsrecipe.json"'));
    }
    // Without the recipes: no file, no library entry named.
    final bare = decodeTransfer(await encodeTransfer(settings: there, parts: {TransferPart.comic}, registry: registry));
    expect(bare.settings.translationProfiles.single.translatorValues, {'library_recipe': '', 'recipe_file': ''});
    // Imported: the file is the one written here; this device's own profile keeps its file.
    final package = decodeTransfer(
      await encodeTransfer(
        settings: there,
        parts: {TransferPart.comic, TransferPart.recipes},
        registry: registry,
        recipes: const {'my_deepseek.ctsrecipe.json': '{}'},
      ),
    );
    final mine = key.named('Свой').withValues(translator: {'recipe_file': '/here/mine.ctsrecipe.json'});
    final here = AppSettings()..translationProfiles = [mine];
    final dir = Directory('/data/recipes');
    final next = settingsWithTransfer(here, package, {TransferPart.comic, TransferPart.recipes}, registry, dir);
    final came = next.translationProfiles.firstWhere((p) => p.name == 'DeepSeek');
    expect(came.translatorValues['recipe_file'], '${dir.path}${Platform.pathSeparator}my_deepseek.ctsrecipe.json');
    expect(
      next.translationProfiles.firstWhere((p) => p.name == 'Свой').translatorValues['recipe_file'],
      '/here/mine.ctsrecipe.json',
    );
  });

  test('Codex: a recipe file only a saved profile names goes with the recipes', () async {
    final tmp = Directory.systemTemp.createTempSync('cts_profile_recipe');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final outside = File(p.join(tmp.path, 'outside', 'my_chat.ctsrecipe.json'))..createSync(recursive: true);
    outside.writeAsStringSync(File('test/fixtures/deepseek-webview-text-and-images.ctsrecipe.json').readAsStringSync());
    final s = AppSettings()
      ..translationProfiles = [
        deepseek.withValues(translator: {'recipe_file': outside.path}),
      ];
    final recipes = await readRecipes(
      Directory(p.join(tmp.path, 'recipes')),
      s,
      library: Directory(p.join(tmp.path, 'library')),
    );
    expect(recipes.keys, ['my_chat.ctsrecipe.json']);
    expect(recipeFilesOf(s), [(TransferPart.comic, outside.path)]);
  });
}

extension on TranslationProfile {
  /// The same profile, its settings changed a little (a stale copy here).
  TranslationProfile copyWithName() => TranslationProfile(name: name, translator: translator, ocr: 'default');
}

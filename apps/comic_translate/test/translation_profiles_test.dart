// Translation profiles in use: taken from the editor or the screen as it
// works, put in place for the screen's own settings or the editor's, the
// one in use found, carried with the comics' part and merged by name.

import 'dart:io';

import 'package:comic_translate/state/transfer.dart';
import 'package:comic_translate/state/translation_profiles.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter_test/flutter_test.dart';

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
}

extension on TranslationProfile {
  /// The same profile, its settings changed a little (a stale copy here).
  TranslationProfile copyWithName() => TranslationProfile(name: name, translator: translator, ocr: 'default');
}

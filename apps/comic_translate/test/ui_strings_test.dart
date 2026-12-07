// The program's language (a wish of 2026-12-06): a file for a chat AI, a
// language of the user's own loaded back, and the phone's wording.

import 'dart:convert';
import 'dart:io';

import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/l10n/app_localizations_mapped.dart';
import 'package:comic_translate/state/ui_strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, String> _arb(String code) {
  final json = jsonDecode(File('lib/l10n/app_$code.arb').readAsStringSync()) as Map<String, Object?>;
  return {
    for (final e in json.entries)
      if (!e.key.startsWith('@') && e.value is String) e.key: e.value as String,
  };
}

void main() {
  final en = _arb('en'), ru = _arb('ru');

  test('the file to translate: every string with the other language beside it, and how to', () {
    final json = jsonDecode(languageTemplate(from: en, fromCode: 'en', other: ru)) as Map<String, Object?>;
    expect(json['format'], 'cts-language');
    expect(json['base'], 'en');
    expect(json['instructions'], contains('{placeholder}'));
    final strings = json['strings'] as Map;
    expect(strings['save'], 'Save');
    expect((json['reference'] as Map)['save'], 'Сохранить');
    expect(strings, isNot(contains('dictPos')), reason: 'ICU messages stay the base\'s');
  });

  test('a translated file: strings taken, the ones that lost a placeholder left to the base', () {
    final file = jsonEncode({
      'format': 'cts-language',
      'code': 'de',
      'name': 'Deutsch',
      'base': 'en',
      'strings': {
        'save': 'Speichern',
        'languageLoadFailed': 'Nicht geladen: {why}',
        'exportFailed': 'Export fehlgeschlagen', // lost {error}
        'cancel': '',
      },
    });
    final loaded = readLanguageFile(file, (_) => en);
    expect(loaded.language.code, 'de');
    expect(loaded.language.strings, {'save': 'Speichern', 'languageLoadFailed': 'Nicht geladen: {why}'});
    expect(loaded.taken, 2);
    final l = MappedLocalizations(lookupAppLocalizations(const Locale('en')), loaded.language.strings);
    expect(l.save, 'Speichern');
    expect(l.languageLoadFailed('kaputt'), 'Nicht geladen: kaputt');
    expect(l.cancel, 'Cancel', reason: 'missing: the base');
    expect(l.exportFailed('x'), lookupAppLocalizations(const Locale('en')).exportFailed('x'));
  });

  test('not a language file, a built-in code or no name: refused', () {
    expect(() => readLanguageFile('{', (_) => en), throwsA(isA<LanguageFileException>()));
    expect(
      () =>
          readLanguageFile(jsonEncode({'format': 'cts-language', 'code': 'ru', 'name': 'X', 'strings': {}}), (_) => en),
      throwsA(isA<LanguageFileException>()),
    );
    expect(
      () =>
          readLanguageFile(jsonEncode({'format': 'cts-language', 'code': 'de', 'name': '', 'strings': {}}), (_) => en),
      throwsA(isA<LanguageFileException>()),
    );
  });

  test('the phone\'s wording: tap and device, no keyboard hints; the comparisons with the computer kept', () {
    final ruTouch = touchWording(ru, 'ru');
    expect(ruTouch['saveProject'], 'Сохранить проект');
    expect(ruTouch['screenTapToClose'], 'Касание по переводу убирает его');
    expect(ruTouch['privacyLocal'], contains('этом устройстве'));
    expect(ruTouch['presetWeak'], 'Слабое устройство');
    expect(ruTouch, isNot(contains('phoneUiDesktop')), reason: '"as on the computer" stays');
    final enTouch = touchWording(en, 'en');
    expect(enTouch['saveProject'], 'Save project');
    expect(enTouch['privacyLocal'], contains('device'));
    for (final e in [...ruTouch.entries, ...enTouch.entries]) {
      final base = (ruTouch.containsKey(e.key) && ru[e.key] != null && ruTouch[e.key] == e.value ? ru : en)[e.key]!;
      expect(placeholdersOf(e.value), placeholdersOf(base), reason: e.key);
    }
  });

  test('a language made before new strings: only the missing are given, and their file adds to it', () {
    final old = OwnLanguage(code: 'de', name: 'Deutsch', base: 'en', strings: {'saveProject': 'Projekt speichern'});
    final missing = missingKeys(old, en);
    expect(missing, isNot(contains('saveProject')));
    expect(missing, contains('cancel'));
    final file = jsonDecode(
      languageTemplate(from: en, fromCode: 'en', other: ru, code: 'de', name: 'Deutsch', only: missing),
    ) as Map<String, Object?>;
    expect((file['strings'] as Map).keys.toSet(), missing);
    final partial = readLanguageFile(
      jsonEncode({
        'format': 'cts-language',
        'code': 'de',
        'name': 'Deutsch',
        'base': 'en',
        'strings': {'cancel': 'Abbrechen'},
      }),
      (_) => en,
    );
    final merged = mergeLanguage(old, partial, en);
    expect(merged.language.strings, {'saveProject': 'Projekt speichern', 'cancel': 'Abbrechen'});
    expect(merged.taken, 2);
  });

  test("the plugins' texts on a phone: device, not computer (2026-12-06)", () {
    expect(touchText('Распознаёт текст на компьютере моделями PP-OCR', 'ru'), 'Распознаёт текст на устройстве моделями PP-OCR');
    expect(touchText('Works on this computer', 'en'), contains('device'));
    expect(touchText('Ничего не менять', 'ru'), 'Ничего не менять');
  });
}

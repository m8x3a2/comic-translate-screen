/// The program's language (the owner's wish of 2026-12-06): English or
/// Russian built in; any other made by the user (with a chat AI) from a file
/// the program gives ("A file to translate": every string with the other
/// language beside it and what to keep) and loaded back ("Load a language").
/// A string the file lacks, or that lost a {placeholder}, is the base
/// language's.
///
/// On a phone the strings say "tap" and "device", not "click" and
/// "computer", and keyboard hints go ([touchWording]).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;

/// The languages built in.
const builtInLanguages = ['en', 'ru'];

/// Strings that are ICU messages (plural, select): always the base's.
const _icuKeys = {'languageReadBy', 'dictPos'};

/// A setting of the program's language for the user's own language [code].
String ownLanguageSetting(String code) => 'own:$code';

/// The code of an own language of [setting], or null.
String? ownLanguageCode(String setting) => setting.startsWith('own:') ? setting.substring(4) : null;

/// The built-in strings of [language] ('en' or 'ru'): key → text.
Future<Map<String, String>> builtInStrings(String language) async {
  final json = jsonDecode(await rootBundle.loadString('lib/l10n/app_$language.arb')) as Map<String, Object?>;
  return {
    for (final e in json.entries)
      if (!e.key.startsWith('@') && e.value is String) e.key: e.value as String,
  };
}

/// The {placeholders} of [text].
Set<String> placeholdersOf(String text) => {for (final m in RegExp(r'\{(\w+)\}').allMatches(text)) m.group(1)!};

/// An own language: its code, name, base and strings.
class OwnLanguage {
  const OwnLanguage({required this.code, required this.name, required this.base, required this.strings});

  final String code;
  final String name;

  /// The built-in language its missing strings come from.
  final String base;
  final Map<String, String> strings;

  Map<String, Object?> toJson() => {
    'format': 'cts-language',
    'version': 1,
    'code': code,
    'name': name,
    'base': base,
    'strings': strings,
  };
}

/// Why a language file was not taken, for the user.
class LanguageFileException implements Exception {
  const LanguageFileException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// What loading a language file took.
class LanguageLoaded {
  const LanguageLoaded(this.language, {required this.taken, required this.left});

  final OwnLanguage language;

  /// Strings taken; strings left to the base language (missing, empty or
  /// with a {placeholder} lost).
  final int taken;
  final int left;
}

/// The file a chat AI translates: every string of [from] ('en' or 'ru')
/// with [other]'s beside it, the {placeholders} each must keep, and how to
/// do it. [code] and [name]: the new language's, when known.
String languageTemplate({
  required Map<String, String> from,
  required String fromCode,
  required Map<String, String> other,
  String code = 'xx',
  String name = 'Language name',
  Set<String>? only,
}) {
  const encoder = JsonEncoder.withIndent('  ');
  final keys = [
    for (final k in from.keys)
      if (!_icuKeys.contains(k) && (only == null || only.contains(k))) k,
  ];
  return encoder.convert({
    'format': 'cts-language',
    'version': 1,
    'instructions':
        'Translate every value of "strings" into the language named in "name" (its ISO code in "code"). '
        'Keep the keys as they are. Keep every {placeholder} exactly as written (the same name in braces). '
        'Keep « » quoted names of buttons consistent: the same button is named the same everywhere. '
        'Keep line breaks (\\n), punctuation that ends a sentence, keyboard keys (Ctrl+S, Esc) and names of '
        'programs and sites. "reference" holds the same strings in another language, to help; do not return it. '
        'Answer with the whole file as JSON.',
    'code': code,
    'name': name,
    'base': fromCode,
    'strings': {for (final k in keys) k: from[k]},
    'reference': {
      for (final k in keys)
        if (other[k] != null) k: other[k],
    },
  });
}

/// The strings of [base] that [own] lacks (new in the program since it was
/// made): what "Missing strings" gives to translate.
Set<String> missingKeys(OwnLanguage own, Map<String, String> base) => {
  for (final k in base.keys)
    if (!_icuKeys.contains(k) && !own.strings.containsKey(k)) k,
};

/// [loaded] added to [earlier] (the same language loaded before): a file of
/// the missing strings adds to it, its strings win.
LanguageLoaded mergeLanguage(OwnLanguage earlier, LanguageLoaded loaded, Map<String, String> base) {
  final strings = {...earlier.strings, ...loaded.language.strings};
  final l = loaded.language;
  return LanguageLoaded(
    OwnLanguage(code: l.code, name: l.name, base: l.base, strings: strings),
    taken: strings.length,
    left: base.length - _icuKeys.length - strings.length,
  );
}

/// Reads a translated language file ([text]) against the [base] strings it
/// was made from. Throws [LanguageFileException] when it is not one.
LanguageLoaded readLanguageFile(String text, Map<String, String> Function(String base) baseOf) {
  final Object? json;
  try {
    json = jsonDecode(text);
  } on FormatException catch (e) {
    throw LanguageFileException('not JSON: ${e.message}');
  }
  if (json is! Map || json['format'] != 'cts-language') {
    throw const LanguageFileException('not a language file of the program');
  }
  final code = '${json['code'] ?? ''}'.trim().toLowerCase();
  if (!RegExp(r'^[a-z]{2,3}([_-][a-z0-9]{2,8})?$').hasMatch(code) || builtInLanguages.contains(code)) {
    throw LanguageFileException('the language code "$code" is not a code of another language (as "de", "pt-br")');
  }
  final name = '${json['name'] ?? ''}'.trim();
  if (name.isEmpty || name == 'Language name') throw const LanguageFileException('the language has no name');
  final baseCode = builtInLanguages.contains(json['base']) ? json['base'] as String : 'en';
  final base = baseOf(baseCode);
  final strings = json['strings'];
  if (strings is! Map) throw const LanguageFileException('no "strings" in it');
  final taken = <String, String>{};
  for (final e in base.entries) {
    if (_icuKeys.contains(e.key)) continue;
    final t = strings[e.key];
    // A string that lost or invented a {placeholder} would show wrong
    // values: the base's instead.
    if (t is String && t.trim().isNotEmpty && placeholdersOf(t).containsAll(placeholdersOf(e.value))) {
      taken[e.key] = t;
    }
  }
  if (taken.isEmpty) throw const LanguageFileException('none of its strings fits the program');
  return LanguageLoaded(
    OwnLanguage(code: code, name: name, base: baseCode, strings: taken),
    taken: taken.length,
    left: base.length - _icuKeys.length - taken.length,
  );
}

/// The own languages in [dir] (one `<code>.json` each).
List<OwnLanguage> ownLanguagesIn(Directory dir) {
  if (!dir.existsSync()) return const [];
  final out = <OwnLanguage>[];
  for (final f in dir.listSync().whereType<File>()) {
    if (p.extension(f.path) != '.json') continue;
    try {
      final json = jsonDecode(f.readAsStringSync()) as Map<String, Object?>;
      out.add(
        OwnLanguage(
          code: '${json['code']}',
          name: '${json['name']}',
          base: builtInLanguages.contains(json['base']) ? json['base'] as String : 'en',
          strings: {for (final e in (json['strings'] as Map).entries) '${e.key}': '${e.value}'},
        ),
      );
    } on Object {
      // Not a language file: skipped.
    }
  }
  return out..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

/// Strings that keep the computer's wording on a phone (they compare the
/// two, or name the computer's layout).
const _keepOnPhone = {
  'phoneUiDesktop',
  'phoneUiHelp',
  'orientationLandscape',
  'orientationHelp',
  'homeTagline',
  'screenMenuFitHelp',
  'screenPlateTouchHelp2',
  'importModelsHelp',
  'keysNote',
  'keysSettingsHelp',
  'keysCaptureBody',
  'screenKeyCaptureBody',
  'screenKeyNeedsModifier',
  'screenKeyReserved',
};

final _keyHint = RegExp(r'\s*\((?:[^()]*?)(?:Ctrl|Shift|Alt|Esc|F\d+)[^()]*\)');

/// [text] in the phone's wording ([language] 'ru' or another: English rules):
/// the plugins' own texts too (2026-12-06: their descriptions said "on this
/// computer" on a phone).
String touchText(String text, String language) {
  final rules = language == 'ru' ? _ruTouch : _enTouch;
  var t = text.replaceAll(_keyHint, '');
  for (final (from, to) in rules) {
    t = t.replaceAll(from, to);
  }
  return t.trim().isEmpty ? text : t;
}

/// [strings] with the phone's wording ([language] 'ru' or another: English
/// rules): only the strings that change.
Map<String, String> touchWording(Map<String, String> strings, String language) {
  final rules = language == 'ru' ? _ruTouch : _enTouch;
  final out = <String, String>{};
  for (final e in strings.entries) {
    if (_keepOnPhone.contains(e.key)) continue;
    var t = e.value.replaceAll(_keyHint, '');
    for (final (from, to) in rules) {
      t = t.replaceAll(from, to);
    }
    if (t != e.value && t.trim().isNotEmpty) out[e.key] = t;
  }
  return out;
}

const _ruTouch = [
  // The undo key: the button on a phone (2026-12-06).
  ('можно Ctrl+Z', 'можно кнопкой «Отменить»'),
  ('with Ctrl+Z', 'with "Undo"'),
  ('Ctrl+Z', '«Отменить»'),
  ('Двойной щелчок', 'Двойное касание'),
  ('двойной щелчок', 'двойное касание'),
  ('двойного щелчка', 'двойного касания'),
  ('Щелчок', 'Касание'),
  ('щелчок', 'касание'),
  ('щелчком', 'касанием'),
  ('щелчки', 'касания'),
  ('Щёлкните', 'Коснитесь'),
  ('щёлкните', 'коснитесь'),
  ('щёлкайте', 'касайтесь'),
  ('Слабый компьютер', 'Слабое устройство'),
  ('слабых компьютеров', 'слабых устройств'),
  ('компьютерах', 'устройствах'),
  ('компьютерами', 'устройствами'),
  ('компьютерам', 'устройствам'),
  ('компьютеров', 'устройств'),
  ('компьютером', 'устройством'),
  ('компьютеру', 'устройству'),
  ('компьютере', 'устройстве'),
  ('компьютера', 'устройства'),
  ('компьютер', 'устройство'),
];

const _enTouch = [
  ('with Ctrl+Z', 'with "Undo"'),
  ('Ctrl+Z', '"Undo"'),
  ('Double-click', 'Double tap'),
  ('double-click', 'double tap'),
  ('Double click', 'Double tap'),
  ('double click', 'double tap'),
  ('Click', 'Tap'),
  ('click', 'tap'),
  ('computers', 'devices'),
  ('Computer', 'Device'),
  ('computer', 'device'),
];

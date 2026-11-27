// The Screen Translator's own recognition (2026-11-27): what an older
// settings file gives it once, a first start, a restart, and that the
// comics' recognition no longer changes it.

import 'dart:convert';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:test/test.dart';

/// A settings file as an older version saved it: the screen had no
/// recognition of its own and read with the comics' one.
Map<String, Object?> oldFile({
  String ocr = 'openai_compatible_ocr',
  Map<String, Object?> values = const {'model': 'qwen2.5-vl-7b'},
  String? ocrProfile = '',
  Map<String, String> names = const {},
  String screenSource = '',
}) => {
  'schema_version': 2,
  'tools': {'ocr': ocr, 'translator': 'openai_compatible'},
  'languages': {'source': 'English', 'target': 'Russian'},
  'screen_tool': {'translator_choice': 'same', if (screenSource.isNotEmpty) 'source_language': screenSource},
  'plugins': {
    'openai_compatible': {'api_url': 'http://localhost:1234/v1', 'model': 'text'},
    'openai_compatible_ocr': values,
  },
  'own_servers': {'active': '', 'names': names, 'by_name': false, 'ocr_profile': ?ocrProfile},
};

void main() {
  test('an older file: the screen keeps what it read with, and the switches the user set', () {
    final s = AppSettings.fromJson(
      oldFile(values: {'model': 'qwen2.5-vl-7b', 'together': true, 'only_translation': false, 'max_tokens': 2048}),
    );
    final o = s.screenTool.ocr!;
    expect(o.engine, 'openai_compatible_ocr');
    expect(o.profile, '');
    expect(o.model, 'qwen2.5-vl-7b');
    expect(o.valuesOf('openai_compatible_ocr')['max_tokens'], 2048);
    expect(o.fromImage, isTrue);
    expect(o.onlyTranslation, isFalse, reason: 'chosen by the user');
    expect(o.valuesOf('openai_compatible_ocr'), isNot(contains('together')), reason: 'the mode is the screen’s own');
  });

  test('an older file with a model that sees pictures and nothing chosen: from the picture, translation only', () {
    final o = AppSettings.fromJson(oldFile()).screenOcr;
    expect(o.fromImage, isTrue);
    expect(o.onlyTranslation, isTrue);
    expect(o.together, isTrue);
  });

  test('"OCR + translation" chosen there stays so', () {
    final o = AppSettings.fromJson(oldFile(values: {'model': 'm', 'together': false})).screenOcr;
    expect(o.fromImage, isFalse);
    expect(o.together, isFalse);
  });

  test('a model without its model set, or a reader on this computer: OCR + translation', () {
    expect(AppSettings.fromJson(oldFile(values: const {})).screenOcr.fromImage, isFalse);
    final local = AppSettings.fromJson(oldFile(ocr: 'ppocr')).screenOcr;
    expect(local.engine, 'ppocr');
    expect(local.fromImage, isFalse);
    expect(local.together, isFalse);
    // The models chosen for the comics come along for a later choice.
    expect(local.valuesOf('openai_compatible_ocr')['model'], 'qwen2.5-vl-7b');
  });

  test('the exchange by hand cannot read the screen: the default reader instead', () {
    expect(AppSettings.fromJson(oldFile(ocr: 'chat_ocr')).screenOcr.engine, 'default');
  });

  test('the language "as in the program" becomes that language once', () {
    expect(AppSettings.fromJson(oldFile()).screenTool.sourceLanguage, 'English');
    expect(AppSettings.fromJson(oldFile(screenSource: 'Japanese')).screenTool.sourceLanguage, 'Japanese');
  });

  test('after the move the comics’ recognition no longer changes the screen’s, also after a restart', () {
    final s = AppSettings.fromJson(oldFile(values: {'model': 'vision', 'together': true}));
    s
      ..ocr = 'ppocr'
      ..plugins['openai_compatible_ocr'] = {'model': 'other', 'together': false, 'only_translation': true}
      ..ownServerOcrProfile = null
      ..sourceLanguage = 'Korean';
    final again = AppSettings.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>);
    final o = again.screenOcr;
    expect(o.engine, 'openai_compatible_ocr');
    expect(o.model, 'vision');
    expect(o.profile, '');
    expect(o.fromImage, isTrue);
    expect(again.screenTool.sourceLanguage, 'English');
    expect(again.screenTool.ocr, s.screenTool.ocr, reason: 'the same after a round trip');
  });

  test('loading a version 2 profile persists the screen configuration right away', () async {
    final dir = Directory.systemTemp.createTempSync('cts_screen_ocr_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/settings.json');
    await file.writeAsString(jsonEncode(oldFile()));

    final store = SettingsStore(file);
    final settings = await store.load();
    expect(store.upgradedFrom, 2);
    final saved = jsonDecode(await file.readAsString()) as Map;
    expect(saved['schema_version'], AppSettings.schemaVersion);
    expect((saved['screen_tool'] as Map)['ocr'], isA<Map>());
    expect((await SettingsStore(file).load()).screenOcr, settings.screenOcr);
  });

  test('a first start: the defaults, settled and saved so', () async {
    final dir = Directory.systemTemp.createTempSync('cts_screen_ocr_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = SettingsStore(File('${dir.path}/settings.json'));
    final s = await store.load();
    expect(s.screenTool.ocr, isNotNull);
    expect(s.screenOcr.engine, s.ocr);
    expect(s.screenOcr.fromImage, isFalse, reason: 'a reader on this computer by default');
    expect(s.screenTool.sourceLanguage, s.sourceLanguage);
    await store.save(s);
    final json = jsonDecode(File('${dir.path}/settings.json').readAsStringSync()) as Map;
    expect((json['screen_tool'] as Map)['ocr'], isA<Map>());
    // Restarted: read back the same.
    expect((await store.load()).screenTool.ocr, s.screenTool.ocr);
  });

  test('a connection that was deleted is told, and what read through it is kept', () {
    final s = AppSettings.fromJson(oldFile(ocrProfile: 'lab', names: const {}));
    expect(s.screenOcr.profile, 'lab');
    expect(s.screenOcrConnectionMissing, isTrue);
    s.ownServerNames['lab'] = 'Lab';
    expect(s.screenOcrConnectionMissing, isFalse);
    final first = AppSettings.fromJson(oldFile(ocrProfile: ''));
    expect(first.screenOcrConnectionMissing, isFalse, reason: 'the first connection is always there');
  });

  test('values set for the screen stay apart from the comics’', () {
    final s = AppSettings.fromJson(oldFile());
    s.screenTool = s.screenTool.copyWith(ocr: s.screenOcr.withValue('openai_compatible_ocr', 'model', 'screen-model'));
    expect(s.screenOcr.model, 'screen-model');
    expect(s.plugins['openai_compatible_ocr']!['model'], 'qwen2.5-vl-7b');
  });
}

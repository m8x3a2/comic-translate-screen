// Which source languages the local readers read (the language menus mark
// the others "needs another OCR"), which PaddleOCR model reads them, and the
// letters of the Cyrillic model.

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:test/test.dart';

void main() {
  test('PaddleOCR: each language to the model PaddleOCR names for it, when its letters hold the language', () {
    expect(ppocrLanguageFor('Ukrainian'), 'ru', reason: 'the East Slavic model');
    for (final l in ['Bulgarian', 'Serbian', 'Kazakh', 'Mongolian']) {
      expect(ppocrLanguageFor(l), 'cyrillic', reason: l);
      expect(ppocrModelsFor(l), ['ppocr-v5-rec-cyrillic'], reason: l);
    }
    for (final l in ['Portuguese', 'Polish', 'Turkish', 'Swedish', 'Indonesian', 'Filipino', 'Uzbek']) {
      expect(ppocrLanguageFor(l), 'latin', reason: l);
    }
    // Romanian and Vietnamese: letters the Latin dictionary lacks.
    for (final l in ['Arabic', 'Hindi', 'Thai', 'Greek', 'Hebrew', 'Persian', 'Romanian', 'Vietnamese']) {
      expect(ppocrReads(l), isFalse, reason: l);
      expect(ppocrInfo.reads(l), isFalse, reason: l);
      expect(defaultOcrInfo.reads(l), isFalse, reason: l);
    }
    expect(ppocrReads(Languages.auto), isTrue);
    expect(defaultOcrInfo.reads('Japanese'), isTrue);
    // Every source language the menus offer is either read here or marked.
    for (final l in Languages.sources) {
      expect(() => ppocrReads(l.name), returnsNormally);
    }
  });

  test('manga-ocr reads Japanese only; models that see pictures read anything', () {
    expect(mangaOcrInfo.reads('Japanese'), isTrue);
    expect(mangaOcrInfo.reads('Korean'), isFalse);
    // Another OCR of the program reads Korean: the menu names it.
    expect(ppocrInfo.reads('Korean'), isTrue);
    expect(openRouterOcrInfo.reads('Arabic'), isTrue);
    expect(chatOcrInfo.reads('Thai'), isTrue);
  });

  test('the letters of a PaddleX model: its .yml, plain and single-quoted items, in order', () {
    final yml = [
      'Global:',
      '  model_name: cyrillic_PP-OCRv5_mobile_rec',
      'PostProcess:',
      '  name: CTCLabelDecode',
      '  character_dict:',
      "  - '!'",
      "  - '#'",
      "  - ''''",
      "  - ':'",
      "  - '0'",
      '  - а',
      '  - ѝ',
      '  - Ѝ',
    ].join('\n');
    expect(paddleCharacterDict(yml), ['!', '#', "'", ':', '0', 'а', 'ѝ', 'Ѝ']);
    expect(ppocrDictionary('x.yml', yml), "!\n#\n'\n:\n0\nа\nѝ\nЍ");
    expect(ppocrDictionary('x.txt', 'a\nb\n'), 'a\nb\n', reason: 'a dictionary file is taken as it is');
    expect(() => paddleCharacterDict('PostProcess:\n  name: x\n'), throwsFormatException);
    expect(() => paddleCharacterDict('  character_dict:\n  - "a"\n'), throwsFormatException);
  });

  test('Bulgarian: a lone "й" (no Bulgarian word) is "ѝ", "her"; "й" inside a word stays', () {
    expect(bulgarianStandaloneI('Къщата й е на хълма'), 'Къщата ѝ е на хълма');
    expect(bulgarianStandaloneI('Тя й каза: „Ела!“'), 'Тя ѝ каза: „Ела!“');
    expect(bulgarianStandaloneI('КЪЩАТА Й'), 'КЪЩАТА Ѝ');
    expect(bulgarianStandaloneI('й,'), 'ѝ,');
    for (final word in ['край', 'майка', 'йод', 'Йордан', 'й2']) {
      expect(bulgarianStandaloneI(word), word);
    }
  });

  final models = ModelManager(AppPaths.resolve().models);
  const spec = ModelCatalog.ppocrRecCyrillic;
  final yml = models.fileOf(spec, ppocrRecModels['cyrillic']!.$3);
  test('the Cyrillic model has the letters of Bulgarian, Serbian, Kazakh and Mongolian', () {
    final letters = paddleCharacterDict(yml.readAsStringSync()).toSet();
    expect(letters, hasLength(paddleCharacterDict(yml.readAsStringSync()).length), reason: 'no letter twice');
    for (final c in 'ѝЍђЂљЉњЊћЋџЏјЈәӘғҒқҚңҢөӨұҰүҮһҺіІабвгдежзийклмнопрстуфхцчшщъьюя'.split('')) {
      expect(letters, contains(c));
    }
  }, skip: yml.existsSync() ? false : 'model ${spec.id} not downloaded');

  test('the catalog: the Cyrillic model from PaddlePaddle, pinned to one commit', () {
    expect(ModelCatalog.all, contains(spec));
    for (final f in spec.files) {
      expect(f.url, contains('/PaddlePaddle/cyrillic_PP-OCRv5_mobile_rec_onnx/resolve/2cef8814'));
      expect(f.sha256, matches(RegExp(r'^[0-9a-f]{64}$')));
    }
    expect(File(models.fileOf(spec, spec.files.first.name).path).path, endsWith('cyrillic_PP-OCRv5_mobile_rec.onnx'));
  });
}

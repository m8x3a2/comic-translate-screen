// The levels of the offline translator: Low is OPUS-MT tc-big (the small
// models, the former "Fast" and "Better", were dropped on 2026-11-19);
// Medium, High and Ultra are Index-Translate networks of llama.cpp.

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:test/test.dart';

void main() {
  // The levels as on Windows, wherever the tests run (nothing is loaded).
  setUpAll(() => offlineLlmAvailableForTests = true);
  tearDownAll(() => offlineLlmAvailableForTests = null);

  PluginConfig at(String level) => PluginConfig.resolve(opusMtInfo.settings, {'level': level});

  test('Low needs the big OPUS-MT model of the direction', () {
    expect(opusMtInfo.requiredModels('English', at('low')), [ModelCatalog.opusMtBigEnRu.id]);
    expect(opusMtInfo.requiredModels('Russian', at('low')), [ModelCatalog.opusMtBigRuEn.id]);
    // An old saved level changes nothing.
    final old = PluginConfig.resolve(opusMtInfo.settings, {'quality': 'fast', 'level': 'low'});
    expect(opusMtInfo.requiredModels('English', old), [ModelCatalog.opusMtBigEnRu.id]);
  });

  test('Medium, High and Ultra need one network for every direction', () {
    expect(opusMtInfo.requiredModels('English', at('medium')), [ModelCatalog.indexTranslate2b.id]);
    expect(opusMtInfo.requiredModels('Russian', at('high')), [ModelCatalog.indexTranslate9b.id]);
    expect(opusMtInfo.requiredModels('Japanese', at('ultra')), [ModelCatalog.indexTranslate35b.id]);
  });

  test('automatically: the highest level that fits with room for the other steps', () {
    String auto(int budget) => resolveOfflineLevel('auto', budgetMb: budget);
    expect(auto(2000), 'low');
    // The owner's laptop: 8 GB, budget 4 GB, of which the other steps take 2.7.
    expect(auto(4096), 'low');
    expect(auto(5200), 'medium');
    // 16 GB.
    expect(auto(memoryBudgetMb(16 * 1024, phone: false)), 'high');
    expect(auto(memoryBudgetMb(32 * 1024, phone: false)), 'high');
    // Ultra (a 21.7 GB file) only by hand, however much memory there is.
    expect(auto(memoryBudgetMb(128 * 1024, phone: false)), 'high');
    // The owner's phone (12 GB, 5.5 free): Medium (no llama.cpp there yet anyway).
    expect(auto(memoryBudgetMb(12 * 1024, phone: true)), 'medium');
    expect(resolveOfflineLevel('high'), 'high');
    expect(resolveOfflineLevel('nonsense'), 'low');
    expect(opusMtInfo.field('level')!.defaultValue, 'auto');
    expect(opusMtInfo.field('follow_notes')!.defaultValue, isTrue);
  });

  test('the models are in the catalog with their memory', () {
    expect(opusMtBigModels['English']!.$3, '>>rus<<');
    expect(opusMtBigModels['Russian']!.$3, isNull);
    for (final spec in [ModelCatalog.opusMtBigEnRu, ModelCatalog.opusMtBigRuEn]) {
      expect(ModelCatalog.byId(spec.id), same(spec));
      expect(spec.files.map((f) => f.name), [
        'source.spm',
        'vocab.json',
        'encoder_model_quantized.onnx',
        'decoder_model_merged_quantized.onnx',
      ]);
    }
    for (final spec in offlineLevelModels.values.whereType<ModelSpec>()) {
      expect(ModelCatalog.byId(spec.id), same(spec));
      expect(spec.memoryMb, greaterThan(spec.totalSize >> 20));
    }
    expect(ModelCatalog.all, isNot(contains(ModelCatalog.opusMtEnRu)));
    expect(ModelCatalog.all, isNot(contains(ModelCatalog.opusMtRuEn)));
  });

  test('the answer is cleaned: no reasoning, label or added quotes', () {
    expect(cleanOfflineLlmReply('<think>\n\n</think>\n\nПривет!', 'Hi!'), 'Привет!');
    expect(cleanOfflineLlmReply('Translation: Привет', 'Hi'), 'Привет');
    // What goes to the log when a letter may show as rubbish: codes, no text.
    // Letters of scripts neither in the bubble nor in the target are kept
    // out (the 9B model wrote "Komona" half in Thai on the phone).
    expect(foreignScripts('people of Komona!', 'Russian'), allOf(contains('Thai'), isNot(contains('Cyrillic'))));
    expect(foreignScripts('people of Komona!', 'Russian'), isNot(contains('Latin')));
    // A bubble of two languages keeps both.
    expect(foreignScripts('Hello, ありがとう!', 'Russian'), isNot(contains('Hiragana')));
    expect(foreignScripts('Hello', 'Japanese'), isNot(anyOf(contains('Han'), contains('Katakana'))));
    // An unknown target: nothing banned.
    expect(foreignScripts('Hello', 'Klingon'), isEmpty);
    expect(runeOfScripts('โ'.runes.first, {'Thai'}), isTrue);
    expect(runeOfScripts('о'.runes.first, {'Thai'}), isFalse);
    expect(oddCharacters('люди Комоны!'), isEmpty);
    expect(oddCharacters('Ко�у Ко�у'), ['U+FFFD']);
    expect(oddCharacters('Комо́ну'), ['U+0301']);
    expect(cleanOfflineLlmReply('«Привет»', 'Hi'), 'Привет');
    expect(cleanOfflineLlmReply('«Привет»', '"Hi"'), '«Привет»');
  });

  test('the prompt carries the notes and the block name only when asked', () {
    expect(offlineLlmPrompt('Hi', 'Russian'), contains('into Russian'));
    expect(offlineLlmPrompt('Hi', 'Russian'), isNot(contains('notes')));
    final withNotes = offlineLlmPrompt('Hi', 'Russian', notes: 'Glossary: Ash → Эш', key: 'block_2');
    expect(withNotes, contains('Glossary: Ash → Эш'));
    expect(withNotes, contains('block_2'));
  });

  test('without llama.cpp (the phone): only Automatically and Low, and no llama models', () {
    offlineLlmAvailableForTests = false;
    addTearDown(() => offlineLlmAvailableForTests = true);
    final options = (opusMtInfo.field('level')! as ChoiceSetting).options;
    expect(usableOptions('opus_mt', 'level', options).keys, ['auto', 'low']);
    expect(usableOptions('opus_mt', 'level', options, current: 'high').keys, ['auto', 'low', 'high']);
    expect(usableOptions('other', 'level', options), options);
    final ids = {for (final m in usableModels) m.id};
    expect(ids.intersection(llamaModelIds), isEmpty);
    expect(ids, contains(ModelCatalog.opusMtBigEnRu.id));
    offlineLlmAvailableForTests = true;
    expect(usableModels, ModelCatalog.all);
    expect(usableOptions('opus_mt', 'level', options), options);
  });

  // Taken back the same day (2026-12-08): Index-Translate with an instruction
  // translates better. A setting kept from then changes nothing; the models
  // stay known to llama.cpp (one downloaded can be used as an own model).
  test('"Without softening (18+)" is gone: a stored switch keeps Index-Translate', () {
    PluginConfig with18(String level) =>
        PluginConfig.resolve(opusMtInfo.settings, {'level': level, 'uncensored': true});
    expect(opusMtInfo.field('uncensored'), isNull);
    expect(opusMtInfo.requiredModels('English', with18('medium')), [ModelCatalog.indexTranslate2b.id]);
    expect(opusMtInfo.requiredModels('English', with18('low')), [ModelCatalog.opusMtBigEnRu.id]);
    expect(offlineLlmPrompt('Damn it', 'Russian'), isNot(contains('soften')));
    expect(llamaModelIds, containsAll([for (final m in retiredLlmModels) m.id]));
  });

  test('a level bigger than the device says so: "Ultra" on an 11 GB phone, not on 32 GB', () {
    expect(levelBiggerThanDevice('ultra', totalMb: 11400), isTrue);
    expect(levelBiggerThanDevice('ultra', totalMb: 32768), isFalse);
    expect(levelBiggerThanDevice('high', totalMb: 11400), isFalse);
    expect(levelBiggerThanDevice('low', totalMb: 1000), isFalse, reason: 'OPUS-MT has no network of llama.cpp');
  });
}

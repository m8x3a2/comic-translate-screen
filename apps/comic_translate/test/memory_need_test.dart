// How much memory the settings and the levels need, against the device.

import 'dart:math' as math;

import 'package:comic_translate/state/batch.dart' show chosenModelIds;
import 'package:comic_translate/state/memory_need.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every model but the dictionary has its memory measured', () {
    for (final spec in ModelCatalog.all) {
      if (spec.id == ModelCatalog.dictEnRu.id) continue;
      expect(spec.memoryMb, isNotNull, reason: spec.id);
    }
  });

  test('the models of all steps add up to the app', () {
    final registry = builtInRegistry();
    final s = AppSettings()
      ..translator = 'opus_mt'
      ..sourceLanguage = 'English';
    s.plugins['opus_mt'] = {'level': 'low'};
    final need = settingsMemoryMb(registry, s);
    final opus = modelsMemoryMb([ModelCatalog.opusMtBigEnRu.id]);
    expect(opus, (ModelCatalog.opusMtBigEnRu.memoryMb! * onnxShare).round());
    expect(need, greaterThan(appBaseMb + opus));
    // The translator by key needs no model, so less (rounding aside).
    expect(settingsMemoryMb(registry, s..translator = 'openrouter'), closeTo(need - opus, 1));
  });

  test('models unloaded before each step: the app and the biggest model alone', () {
    final registry = builtInRegistry();
    final s = AppSettings()
      ..translator = 'opus_mt'
      ..sourceLanguage = 'English';
    s.plugins['opus_mt'] = {'level': 'low'};
    final all = settingsMemoryMb(registry, s);
    final biggest = [for (final id in chosenModelIds(registry, s)) ModelCatalog.byId(id)?.memoryMb ?? 0]
        .reduce((a, b) => a > b ? a : b);
    s.unloadBetweenSteps = true;
    expect(settingsMemoryMb(registry, s), appBaseMb + biggest);
    expect(settingsMemoryMb(registry, s), lessThan(all));
  });

  test('a higher level needs more; "Ultra" reads with the slow reader alone, so less than "High"', () {
    final registry = builtInRegistry();
    final s = AppSettings();
    final [simple, medium, high, ultra] = [for (final level in ReadLevel.values) levelMemoryMb(registry, s, level)];
    expect(medium, greaterThan(simple));
    expect(high, greaterThan(medium));
    expect(ultra, greaterThan(medium));
    expect(ultra, lessThan(high));
  });

  test('fit: room, tight when more than free, short near all memory', () {
    expect(memoryFit(2000, 4000, 8000), MemoryFit.ok);
    expect(memoryFit(5000, 4000, 8000), MemoryFit.tight);
    expect(memoryFit(7500, 4000, 8000), MemoryFit.short);
    // A GGUF model file can stay on disk: slow (amber), not short (red).
    expect(memoryFit(7500, 4000, 8000, pageableMb: 4500), MemoryFit.tight);
    expect(memoryFit(12000, 4000, 8000, pageableMb: 4500), MemoryFit.short);
  });

  test('this device tells its memory', () {
    final m = SystemMemory.read();
    expect(m, isNotNull);
    expect(m!.totalMb, greaterThan(1000));
    expect(m.freeMb, inInclusiveRange(1, m.totalMb));
  });

  test('budget: a phone gives the networks 45 %, a computer all but 4 GB and at most 60 %', () {
    expect(memoryBudgetMb(12 * 1024, phone: true), 5530);
    expect(memoryBudgetMb(8 * 1024, phone: false), 4096);
    expect(memoryBudgetMb(32 * 1024, phone: false), (32 * 1024 * 0.6).round());
  });

  test('automatic level: the highest of Simple, Medium, High that fits, never Ultra', () {
    final registry = builtInRegistry();
    final s = AppSettings();
    final medium = levelMemoryMb(registry, s, ReadLevel.medium);
    final high = levelMemoryMb(registry, s, ReadLevel.high);
    expect(autoReadLevel(registry, s, medium - 1), ReadLevel.simple);
    expect(autoReadLevel(registry, s, medium), ReadLevel.medium);
    expect(autoReadLevel(registry, s, high), ReadLevel.high);
    expect(autoReadLevel(registry, s, 1 << 30), ReadLevel.high);
  });

  test('the automatic choice is saved with the settings', () {
    final s = AppSettings.fromJson((AppSettings()..levelAuto = true).toJson());
    expect(s.levelAuto, isTrue);
    expect(AppSettings().levelAuto, isFalse);
  });

  test('the offline translator counts the network of its level', () {
    final registry = builtInRegistry();
    final s = AppSettings()
      ..translator = 'opus_mt'
      ..sourceLanguage = 'English';
    s.plugins['opus_mt'] = {'level': 'low'};
    final low = settingsMemoryMb(registry, s);
    s.plugins['opus_mt'] = {'level': 'high'};
    // A llama.cpp network counts in full.
    expect(
      settingsMemoryMb(registry, s) - low,
      closeTo(ModelCatalog.indexTranslate9b.memoryMb! - modelsMemoryMb([ModelCatalog.opusMtBigEnRu.id]), 1),
    );
  });

  test('a GGUF model file counts as able to stay on disk, ONNX models do not', () {
    expect(pageableMemoryMb([ModelCatalog.indexTranslate9b.id]), ModelCatalog.indexTranslate9b.totalSize >> 20);
    expect(pageableMemoryMb([ModelCatalog.opusMtBigEnRu.id, 'unknown']), 0);
  });

  // Measured on the owner's phone (2026-12-09): the estimate counted models
  // that were never loaded.
  test('a reading model that translates too: the offline translator is not counted', () {
    final registry = builtInRegistry();
    final s = AppSettings()
      ..ocr = 'openai_compatible_ocr'
      ..translator = 'opus_mt'
      ..sourceLanguage = 'English';
    s.plugins['opus_mt'] = {'level': 'high'};
    s.plugins['openai_compatible_ocr'] = {'together': false};
    expect(loadedModelIds(registry, s), contains(ModelCatalog.indexTranslate9b.id));
    final apart = settingsMemoryMb(registry, s);
    s.plugins['openai_compatible_ocr'] = {'together': true};
    expect(loadedModelIds(registry, s), isNot(contains(ModelCatalog.indexTranslate9b.id)));
    expect(settingsMemoryMb(registry, s), apart - ModelCatalog.indexTranslate9b.memoryMb!);
  });

  test('"Auto": the reader of one script is counted, the heaviest, not one of every script', () {
    final registry = builtInRegistry();
    final s = AppSettings()
      ..translator = 'opus_mt'
      ..sourceLanguage = Languages.auto;
    s.plugins['opus_mt'] = {'level': 'low'};
    final chosen = chosenModelIds(registry, s).where(autoScriptReaderIds.contains);
    expect(chosen.length, greaterThan(1), reason: 'all of them can be needed, so all are downloaded');
    final loaded = loadedModelIds(registry, s).where(autoScriptReaderIds.contains).toList();
    expect(loaded, hasLength(1));
    final most = chosen.map((id) => ModelCatalog.byId(id)!.memoryMb!).reduce((a, b) => a > b ? a : b);
    expect(ModelCatalog.byId(loaded.single)!.memoryMb, most);
  });

  // The owner's idea of 2026-12-09: the estimate learns from the runs.
  test('a run remembers its peak for its models; other models get the estimate', () {
    final registry = builtInRegistry();
    final s = AppSettings()
      ..translator = 'opus_mt'
      ..sourceLanguage = 'English';
    expect(learnedMemoryMb(registry, s), isNull);
    s.putLearnedMemory(memoryRunKey(registry, s), 2345);
    expect(learnedMemoryMb(registry, s), 2345);
    // Loading step by step is another run.
    s.unloadBetweenSteps = true;
    expect(learnedMemoryMb(registry, s), isNull);
    s.unloadBetweenSteps = false;
    // Other models: the estimate again.
    s.plugins['opus_mt'] = {'level': 'high'};
    expect(learnedMemoryMb(registry, s), isNull);
  });

  test('the peak of a run is the highest reading, the last one included', () async {
    final readings = [300, 900, 500];
    var i = 0;
    final peak = MemoryPeak(every: const Duration(milliseconds: 5), read: () => readings[math.min(i++, 2)]);
    await Future<void>.delayed(const Duration(milliseconds: 40));
    expect(peak.stop(), 900);
    expect(processMemoryMb(), greaterThan(0));
  });
}

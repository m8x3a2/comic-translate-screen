/// How much memory (RAM) the chosen settings and each level need, next to
/// what the device has (the owner's wish of 2026-11-19). The numbers are
/// measured: the peak memory of a `cts` run with one model on a big comic
/// page on the processor, less the run without a model
/// (self/ram-measure, ModelSpec.memoryMb). The worker keeps the models of
/// all steps loaded at once, so they add up.
library;

import 'dart:async';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart' show autoScriptReaderIds;

import '../pipeline/pipeline_worker.dart' show PipelinePart;
import 'batch.dart';
import 'worker_pool.dart' show readingPlan;

/// The app itself with a page open, without models.
const appBaseMb = 400;

/// ONNX models of the steps share the runtime's buffers: a full run of the
/// default comic settings (detector, PaddleOCR, Fatality Comix, letter mask,
/// LaMa, OPUS-MT) peaked at 3148 MB on two pages (2026-11-19), where the sum
/// of the single measurements gives 4300. So their sum counts 70 %.
const onnxShare = 0.7;

/// Memory the models of [ids] take together (unknown ones count nothing):
/// llama.cpp networks (GGUF files) in full, ONNX models at [onnxShare].
int modelsMemoryMb(Iterable<String> ids) {
  var onnx = 0, llama = 0;
  for (final id in ids) {
    final spec = ModelCatalog.byId(id);
    final mb = spec?.memoryMb ?? 0;
    if (spec != null && spec.files.any((f) => f.name.endsWith('.gguf'))) {
      llama += mb;
    } else {
      onnx += mb;
    }
  }
  return llama + (onnx * onnxShare).round();
}

/// The models [settings] load (measured on the owner's phone, 2026-12-09):
/// - not the translator's when the reading model translates as it reads
///   (DeepSeek read and translated; the offline 9B was counted and never
///   loaded: 6.2 GB estimated, 1.7 GB at most);
/// - with the source language "Auto", the reader of one script, the
///   heaviest, not of all of them ([autoScriptReaderIds]): a page is read by
///   the reader of its script only (all counted: 9.4 GB estimated, 5.7 GB at
///   most, the Latin reader alone loaded). Pages of several scripts in one
///   run load one more each.
Set<String> loadedModelIds(PluginRegistry registry, AppSettings settings) {
  final ids = chosenModelIds(
    registry,
    settings,
    parts: {
      for (final part in PipelinePart.values)
        if (part != PipelinePart.translator || readingPlan(registry, settings)?.together != true) part,
    },
  );
  final readers = ids.where(autoScriptReaderIds.contains).toList();
  if (readers.length < 2) return ids;
  int mb(String id) => ModelCatalog.byId(id)?.memoryMb ?? 0;
  final heaviest = readers.reduce((a, b) => mb(b) > mb(a) ? b : a);
  return ids.difference(readers.toSet())..add(heaviest);
}

/// What [settings] need while a page is processed: the app and the models of
/// every step; with [AppSettings.unloadBetweenSteps] the biggest one alone
/// (each step loads its own after the one before is unloaded).
int settingsMemoryMb(PluginRegistry registry, AppSettings settings) {
  final ids = loadedModelIds(registry, settings);
  if (!settings.unloadBetweenSteps) return appBaseMb + modelsMemoryMb(ids);
  var biggest = 0;
  for (final id in ids) {
    final mb = ModelCatalog.byId(id)?.memoryMb ?? 0;
    if (mb > biggest) biggest = mb;
  }
  return appBaseMb + biggest;
}

/// Which models a run with [settings] loads, and how: the key of
/// [AppSettings.learnedMemoryMb].
String memoryRunKey(PluginRegistry registry, AppSettings settings) =>
    (loadedModelIds(registry, settings).toList()..sort()).join(',') + (settings.unloadBetweenSteps ? '|stepwise' : '');

/// The peak a run with these very models took on this device, if one ended
/// (the owner's idea of 2026-12-09: the estimate learns from the runs).
int? learnedMemoryMb(PluginRegistry registry, AppSettings settings) =>
    settings.learnedMemoryMb[memoryRunKey(registry, settings)];

/// The memory the program takes now, in MB: on Android and Linux what is in
/// memory and what went to swap (the phone pushes much of a run to zram:
/// 5.8 GB in memory and 1.1 GB swapped at a 6.9 GB peak, 2026-12-09), else
/// what is in memory.
int processMemoryMb() {
  if (Platform.isAndroid || Platform.isLinux) {
    try {
      var kb = 0;
      for (final line in File('/proc/self/status').readAsLinesSync()) {
        if (line.startsWith('VmRSS:') || line.startsWith('VmSwap:')) {
          kb += int.tryParse(line.split(RegExp(r'\s+'))[1]) ?? 0;
        }
      }
      if (kb > 0) return kb >> 10;
    } on FileSystemException {
      // read below
    }
  }
  return ProcessInfo.currentRss >> 20;
}

/// The highest [processMemoryMb] while a run goes, read every [every].
class MemoryPeak {
  MemoryPeak({Duration every = const Duration(seconds: 2), int Function()? read}) : _read = read ?? processMemoryMb {
    _take();
    _timer = Timer.periodic(every, (_) => _take());
  }

  final int Function() _read;
  late final Timer _timer;
  var _peak = 0;

  void _take() {
    final mb = _read();
    if (mb > _peak) _peak = mb;
  }

  /// The peak, the moment of stopping included; stops reading.
  int stop() {
    _take();
    _timer.cancel();
    return _peak;
  }
}

/// What working at [level] needs: the bigger of comics and screens.
int levelMemoryMb(PluginRegistry registry, AppSettings settings, ReadLevel level) =>
    [for (final kind in ContentKind.values) settingsMemoryMb(registry, levelSettings(settings, level, kind))]
        .reduce((a, b) => a > b ? a : b);

/// The part of the memory of [ids] that is a llama.cpp model file (GGUF):
/// llama.cpp maps it, so Windows reads it back from disk when memory runs
/// short. Slow, but it works: "High" (Index-Translate-9B, 4.5 GB) translated
/// a whole page on the 8 GB laptop with a 4.4 GB peak (night 2026-11-20).
int pageableMemoryMb(Iterable<String> ids) {
  var mb = 0;
  for (final id in ids) {
    final spec = ModelCatalog.byId(id);
    if (spec == null) continue;
    for (final f in spec.files) {
      if (f.name.endsWith('.gguf')) mb += f.size >> 20;
    }
  }
  return mb;
}

/// [pageableMemoryMb] of the models [settings] choose.
int settingsPageableMb(PluginRegistry registry, AppSettings settings) =>
    pageableMemoryMb(loadedModelIds(registry, settings));

/// [pageableMemoryMb] of working at [level] (the bigger of comics and screens).
int levelPageableMb(PluginRegistry registry, AppSettings settings, ReadLevel level) =>
    [for (final kind in ContentKind.values) settingsPageableMb(registry, levelSettings(settings, level, kind))]
        .reduce((a, b) => a > b ? a : b);

/// How [needMb] sits against [freeMb]: fits with room, fits tightly (other
/// programs may be pushed into the page file, model files read from disk),
/// or does not fit. [pageableMb] of the need can stay on disk
/// ([pageableMemoryMb]), so only the rest must fit the device.
enum MemoryFit { ok, tight, short }

MemoryFit memoryFit(int needMb, int freeMb, int totalMb, {int pageableMb = 0}) {
  if (needMb - pageableMb > totalMb * 0.85) return MemoryFit.short;
  if (needMb > freeMb) return MemoryFit.tight;
  return MemoryFit.ok;
}

/// [mb] megabytes as text ("1.4 GB").
String formatMb(int mb) => formatBytes(mb << 20);

/// The recognition level "Automatically by memory" picks: the highest of
/// "Simple", "Medium" and "High" that fits [budgetMb] ("Ultra" is slow on
/// purpose, so only by hand); "High" only where its slow reader exists.
ReadLevel autoReadLevel(PluginRegistry registry, AppSettings settings, int budgetMb) {
  var best = ReadLevel.simple;
  for (final level in const [ReadLevel.medium, ReadLevel.high]) {
    if (level == ReadLevel.high && !slowReaderHere(registry)) continue;
    if (levelMemoryMb(registry, settings, level) <= budgetMb) best = level;
  }
  return best;
}

/// With "Automatically by memory" on, sets both recognition levels to what
/// fits this device (at start and when it is switched on).
Future<void> applyAutoLevel(
  AppSettings settings,
  Future<void> Function(void Function(AppSettings)) change,
  PluginRegistry registry,
) async {
  if (!settings.levelAuto) return;
  final budget = deviceMemoryBudgetMb();
  if (budget == null) return;
  final level = autoReadLevel(registry, settings, budget);
  if (settings.readLevel == level && settings.screenReadLevel == level) return;
  await change(
    (s) => s
      ..readLevel = level
      ..screenReadLevel = level,
  );
}

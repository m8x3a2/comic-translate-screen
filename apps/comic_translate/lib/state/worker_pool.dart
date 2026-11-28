/// One background worker shared by "Translate all" and the editor's single
/// steps: models stay loaded between runs (a step after another costs no
/// loading time) and are released after a few idle minutes, since memory is
/// tight on small laptops.
library;

import 'dart:async';

import 'package:ct_core/ct_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../pipeline/page_pipeline.dart';
import '../pipeline/pipeline_worker.dart';
import 'app_state.dart';
import 'workspace.dart';

class WorkerPool {
  WorkerPool({this.idle = const Duration(minutes: 3), bool Function()? roomForSecond})
    : _roomForSecond = roomForSecond ?? _enoughMemoryForTwo;

  /// How long an unused worker keeps its models.
  final Duration idle;

  /// Whether a second worker may run beside one at work (another key: the
  /// Screen Translator while "Translate all" runs). Else the second waits.
  final bool Function() _roomForSecond;

  /// At most this many workers at once.
  static const maxWorkers = 2;

  /// Two sets of models fit: a budget of 12 GB and more (a 24 GB computer);
  /// unknown memory: one at a time.
  static bool _enoughMemoryForTwo() => (deviceMemoryBudgetMb() ?? 0) >= 12 * 1024;

  final _slots = <_Slot>[];
  Future<void> _lock = Future<void>.value();

  /// Released: the waiting ones look again.
  var _freed = Completer<void>();

  /// Whether a worker is running (models may be loaded).
  bool get isRunning => _slots.any((s) => !s.worker.isClosed);

  /// How many workers run now (tests).
  int get running => _slots.where((s) => !s.worker.isClosed).length;

  /// A worker for [setup]: a running one when its plugins and settings match
  /// [key], else a new one. A worker at work for another key is never
  /// stopped for it (before 2026-11-28 a reading of the screen stopped
  /// "Translate all" of the editor): a second one starts beside it when there
  /// is memory for both, else this waits until it is free. Workers no one
  /// uses go first. Call [release] with the worker when done.
  ///
  /// [onWait] is told once when it has to wait, and whether the worker it
  /// waits for is the editor's.
  Future<PipelineWorker> acquire(
    WorkerSetup setup,
    String key,
    EventLog log, {
    CancelToken? cancel,
    void Function(bool editor)? onWait,
  }) async {
    var told = false;
    while (true) {
      cancel?.throwIfCancelled();
      // Taken before looking: a release meanwhile is not missed.
      final freed = _freed.future;
      final worker = await _locked(() => _take(setup, key, log));
      if (worker != null) return worker;
      if (!told) {
        final editor = _slots.any((s) => s.users > 0 && s.label != 'screen');
        log.info('worker_wait', {'busy': _slots.length, 'editor': editor});
        onWait?.call(editor);
      }
      told = true;
      if (cancel == null) {
        await freed;
      } else {
        final stopped = Completer<void>();
        cancel.onCancel(() {
          if (!stopped.isCompleted) stopped.complete();
        });
        await Future.any([freed, stopped.future]);
      }
    }
  }

  Future<T> _locked<T>(Future<T> Function() action) {
    final result = _lock.then((_) => action());
    _lock = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// The worker of [key], one started for it, or null: no room now.
  Future<PipelineWorker?> _take(WorkerSetup setup, String key, EventLog log) async {
    _slots.removeWhere((s) => s.worker.isClosed);
    final same = _slots.where((s) => s.key == key).firstOrNull;
    if (same != null) {
      same.use();
      return same.worker;
    }
    // Nobody uses them: their memory is for the new one.
    for (final idle in [..._slots.where((s) => s.users == 0)]) {
      _slots.remove(idle);
      idle.timer?.cancel();
      await idle.worker.dispose();
    }
    if (_slots.isNotEmpty && (_slots.length >= maxWorkers || !_roomForSecond())) return null;
    final worker = await PipelineWorker.start(setup, log: log);
    _slots.add(_Slot(worker, key, setup.runLabel)..use());
    return worker;
  }

  /// [worker] is no longer used by the caller (null: the only one in use).
  void release([PipelineWorker? worker]) {
    final slot = worker == null
        ? _slots.where((s) => s.users > 0).singleOrNull
        : _slots.where((s) => identical(s.worker, worker)).firstOrNull;
    if (slot == null || slot.users == 0) return;
    slot.users--;
    if (slot.users == 0 && !slot.kept) {
      slot.timer?.cancel();
      slot.timer = Timer(idle, () {
        if (slot.users > 0) return;
        _slots.remove(slot);
        unawaited(slot.worker.dispose());
      });
    }
    final freed = _freed;
    _freed = Completer<void>();
    freed.complete();
  }

  /// [worker] stays loaded while nobody uses it ([keep] true: the Screen
  /// Translator is on and reads again soon), until another key needs its
  /// memory; false: it goes after [idle] as usual.
  void keep(PipelineWorker worker, bool keep) {
    final slot = _slots.where((s) => identical(s.worker, worker)).firstOrNull;
    if (slot == null) return;
    slot.kept = keep;
    if (keep) {
      slot.timer?.cancel();
      slot.timer = null;
    } else if (slot.users == 0) {
      slot.users++;
      release(worker);
    }
  }

  /// Stops the workers (their models are released; in test mode the run
  /// folder is finished).
  Future<void> close({bool success = true, Map<String, Object?>? summary}) async {
    final slots = [..._slots];
    _slots.clear();
    for (final s in slots) {
      s.timer?.cancel();
      await s.worker.dispose(success: success, summary: summary);
    }
  }

  /// Frees the models now ("Unload models"); false while a step uses them
  /// (they go as usual when it ends).
  Future<bool> unload() async {
    if (_slots.any((s) => s.users > 0)) return false;
    await close();
    return true;
  }

  /// Stops at once (the app is closing).
  void kill() {
    for (final s in _slots) {
      s.timer?.cancel();
      s.worker.kill();
    }
    _slots.clear();
  }
}

class _Slot {
  _Slot(this.worker, this.key, this.label);

  final PipelineWorker worker;
  final String key;

  /// Whose it is: `screen` (the Screen Translator), `gui` (the editor).
  final String? label;
  var users = 0;
  var kept = false;
  Timer? timer;

  void use() {
    users++;
    timer?.cancel();
    timer = null;
  }
}

final workerPoolProvider = Provider<WorkerPool>((ref) {
  final pool = WorkerPool();
  ref.onDispose(pool.kill);
  return pool;
});

/// How many pages the chosen translator takes in one request (its "Pages in
/// one request"); 1 for translators without it.
int pagesPerRequest(PluginRegistry registry, AppSettings settings) {
  final id = settings.translator;
  if (!registry.contains(id)) return 1;
  final info = registry.info(id);
  if (info.field('pages_per_request') == null) return 1;
  return PluginConfig.resolve(info.settings, settings.pluginValues(id)).value<int>('pages_per_request');
}

/// How reading by a model by key makes its requests (its settings): whether
/// it translates too, and how many bubbles go in one request; null when the
/// chosen reading is another one.
({bool together, int maxBlocks})? readingPlan(PluginRegistry registry, AppSettings settings) {
  final id = settings.ocr;
  if (!registry.readsWholePage(id)) return null;
  final info = registry.info(id);
  if (info.field('max_blocks') == null) return null;
  final config = PluginConfig.resolve(info.settings, settings.pluginValues(id));
  return (together: config.value<bool>('together'), maxBlocks: config.value<int>('max_blocks'));
}

/// [pages] in packs for one reading each: in order, each pack with at most
/// [maxBlocks] blocks ([blocksOf]; a page with more goes alone, the reading
/// cuts it), never across [together] (a chapter, the languages).
List<List<T>> packsByBlocks<T>(
  List<T> pages,
  int maxBlocks,
  int Function(T page) blocksOf,
  String Function(T page) together,
) {
  final packs = <List<T>>[];
  var count = 0;
  for (final page in pages) {
    final n = blocksOf(page);
    final last = packs.isEmpty ? null : packs.last;
    if (last != null && count + n <= maxBlocks && together(last.first) == together(page)) {
      last.add(page);
      count += n;
    } else {
      packs.add([page]);
      count = n;
    }
  }
  return packs;
}

/// [PipelineWorker.translatePack]; an answer cut off at the length limit
/// (a model that thinks first runs out of it on many pages): the pages again
/// in two halves, down to one page, before giving up. [onSplit] is told the
/// size of each pack that was split.
Future<List<List<TextBlock>>> translatePackSplitting(
  PipelineWorker worker,
  List<PackJob> pages, {
  required String sourceLanguage,
  required String targetLanguage,
  CancelToken? cancel,
  void Function(int pages)? onSplit,
}) async {
  try {
    return await worker.translatePack(
      pages,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      cancel: cancel,
    );
  } on TranslationException catch (e) {
    if (pages.length < 2 || e.kind != TranslationErrorKind.cutOff) rethrow;
    onSplit?.call(pages.length);
    final half = pages.length ~/ 2;
    Future<List<List<TextBlock>>> part(List<PackJob> some) => translatePackSplitting(
      worker,
      some,
      sourceLanguage: sourceLanguage,
      targetLanguage: targetLanguage,
      cancel: cancel,
      onSplit: onSplit,
    );
    return [...await part(pages.sublist(0, half)), ...await part(pages.sublist(half))];
  }
}

/// Pages that may go together in one request: in order, at most [size],
/// never across a chapter (another archive or folder, as [chapterOf] tells).
List<List<T>> packsOf<T>(List<T> pages, int size, String Function(T page) chapterOf) {
  final packs = <List<T>>[];
  for (final page in pages) {
    final last = packs.isEmpty ? null : packs.last;
    if (last != null && last.length < size && chapterOf(last.first) == chapterOf(page)) {
      last.add(page);
    } else {
      packs.add([page]);
    }
  }
  return packs;
}

/// [settings] for the worker: the chosen styles of translation and the
/// project's [glossary] go to translators over the network with the extra
/// context (as to a chat).
AppSettings settingsForTranslators(AppSettings settings, String glossary) {
  final extra = [
    settings.extraContext,
    promptStyleLine(settings.exchange.chosenStyles),
    Glossary.parse(glossary).forPrompt(),
  ].where((s) => s.trim().isNotEmpty).join('\n');
  if (extra == settings.extraContext) return settings;
  return AppSettings.fromJson(settings.toJson())..extraContext = extra;
}

/// The worker setup for the current settings (plugins load when first
/// needed) and the key that tells when a running worker no longer fits.
Future<(WorkerSetup, String)> currentWorkerSetup(Ref ref) async {
  final services = ref.read(servicesProvider);
  final settings = settingsForTranslators(ref.read(settingsProvider), ref.read(workspaceProvider).glossary);
  final spec = await PipelineSpec.resolve(
    services,
    settings,
    sourceLanguage: settings.sourceLanguage,
    targetLanguage: settings.targetLanguage,
  );
  final runs = settings.testMode ? services.paths.runs.path : null;
  final setup = WorkerSetup(
    spec: spec,
    modelsDir: services.models.root.path,
    runsDir: runs,
    environment: settings.testMode ? services.environment() : const {},
    runLabel: 'gui',
    homeDir: AppPaths.homeDir(),
    registry: ref.read(workerRegistryProvider),
    preload: const {},
    usageFile: services.paths.usageFile.path,
    historyFile: services.paths.historyFile.path,
  );
  return (setup, '${spec.fingerprint}|${services.models.root.path}|${runs ?? ''}');
}

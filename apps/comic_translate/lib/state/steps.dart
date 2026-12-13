/// Single steps on the current page (original `manual_workflow.py`): detect
/// boxes, recognize text, translate, make the mask, clean. A step does the
/// steps before it that are missing (translating a fresh page detects and
/// reads it first). Results are undo steps of the page.
///
/// In the webtoon mode a bubble cut by the edge between two pages belongs to
/// the upper page: its steps look at the top of the page below as well (see
/// `seams.dart` in ct_core).
library;

import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../pipeline/pipeline_worker.dart';
import '../render/mask_raster.dart';
import 'app_state.dart';
import 'background.dart';
import 'batch.dart';
import 'editor.dart';
import 'exchange.dart';
import 'export.dart';
import 'page_render.dart';
import 'worker_pool.dart';
import 'workspace.dart';

enum ManualStep { detect, recognize, translate, mask, clean }

bool canRetryTranslation(TextBlock block) =>
    block.untranslated && block.translation.trim().isEmpty && block.text.trim().isNotEmpty;

/// How long a finished run of a step took, for the line under the step buttons.
class StepResult {
  const StepResult({required this.step, required this.pages, required this.count, required this.ms, this.empty = 0});

  /// The step asked for (the steps before it it had to do are in [ms] too).
  final ManualStep step;

  /// Pages it ran on.
  final int pages;

  /// Blocks found, read or translated by [step] (all pages together).
  final int count;

  /// Time of each step that ran, all pages together (milliseconds).
  final Map<ManualStep, int> ms;

  /// Blocks read that came back without text (a model by key left them out,
  /// or there was nothing to read).
  final int empty;

  int get totalMs => ms.values.fold(0, (a, b) => a + b);
}

class StepState {
  const StepState({this.pageId, this.step, this.stage, this.download, this.page = 1, this.pages = 1, this.last});

  /// The page the step works on.
  final String? pageId;
  final ManualStep? step;

  /// Which of how many selected pages (1-based).
  final int page;
  final int pages;

  /// `loading`, `download` or a pipeline stage (`01_detect` …).
  final String? stage;

  /// Model download progress 0…1.
  final double? download;

  /// The run that finished last (null while a step runs, after a failure or
  /// when stopped).
  final StepResult? last;

  bool get running => step != null;

  StepState copyWith({String? stage, double? download, String? pageId, int? page}) => StepState(
    pageId: pageId ?? this.pageId,
    step: step,
    stage: stage ?? this.stage,
    download: download ?? this.download,
    page: page ?? this.page,
    pages: pages,
  );
}

final stepsProvider = NotifierProvider<StepsNotifier, StepState>(StepsNotifier.new);

/// One run of a step changes the page as one undo step, even when it takes
/// longer than the usual merge window.
const _stepMergeWindow = Duration(days: 1);

class StepsNotifier extends Notifier<StepState> {
  CancelToken? _cancel;
  var _runs = 0;

  @override
  StepState build() => const StepState();

  void cancel() {
    if (_cancel == null) return;
    ref.read(servicesProvider).appLog.info('step_cancel_asked', {'step': state.step?.name});
    _cancel!.cancel();
  }

  /// Forgets the line of the last run ("Translate all" started).
  void clearLast() {
    if (!state.running && state.last != null) state = const StepState();
  }

  /// The steps [step] needs on [page], in order; [readFirst]: translating
  /// reads every block again first ("Read and translate").
  static List<ManualStep> plan(ManualStep step, PageEntry page, {List<int>? only, bool readFirst = false}) {
    final noBlocks = page.blocks.isEmpty;
    return switch (step) {
      ManualStep.detect => [ManualStep.detect],
      ManualStep.recognize => [if (noBlocks) ManualStep.detect, ManualStep.recognize],
      ManualStep.translate => [
        if (noBlocks) ManualStep.detect,
        if (readFirst || noBlocks || _unread(page, only).isNotEmpty) ManualStep.recognize,
        ManualStep.translate,
      ],
      ManualStep.mask => [if (noBlocks) ManualStep.detect, ManualStep.mask],
      ManualStep.clean => [
        if (!page.hasMask) ...[if (noBlocks) ManualStep.detect, ManualStep.mask],
        ManualStep.clean,
      ],
    };
  }

  /// Blocks (or those of [only]) without recognized text.
  static List<int> _unread(PageEntry page, List<int>? only) => [
    for (final (i, b) in page.blocks.indexed)
      if ((only == null || only.contains(i)) && b.text.trim().isEmpty) i,
  ];

  static PipelinePart _part(ManualStep s) => switch (s) {
    ManualStep.detect => PipelinePart.detector,
    ManualStep.recognize => PipelinePart.ocr,
    ManualStep.translate => PipelinePart.translator,
    ManualStep.clean => PipelinePart.inpainter,
    ManualStep.mask => PipelinePart.textMask,
  };

  static String _stage(ManualStep s) => switch (s) {
    ManualStep.detect => '01_detect',
    ManualStep.recognize => '02_ocr',
    ManualStep.translate => '03_translate',
    ManualStep.mask => '04_mask',
    ManualStep.clean => '05_inpaint',
  };

  /// Runs [step] on the current page, or on every selected page (original:
  /// the selected pages of the list); [block] limits recognizing and
  /// translating to one block of the current page. Each page is one undo
  /// step. Errors are shown with [ui] and stop the run.
  ///
  /// Reading or translating through a chat (the chosen engines, or [chat]
  /// for the chat buttons whatever the engines): the steps before it run
  /// first, then the exchange window, then the steps after it.
  ///
  /// [readFirst] with [ManualStep.translate]: every block is read again
  /// before it is translated ("Read and translate"); a model by key that
  /// translates too does both in the same requests.
  Future<void> run(
    ManualStep step,
    BatchUi ui, {
    int? block,
    List<int>? blocks,
    ExchangeMode? chat,
    bool readFirst = false,
    bool retryOmissions = false,
  }) async {
    if (state.running || ref.read(batchProvider) is BatchRunning) return;
    final ws = ref.read(workspaceProvider);
    final only = blocks ?? (block == null ? null : [block]);
    final chapter = ws.currentPage == null ? null : chapterOf(ws.currentPage!);
    List<int>? onlyFor(PageEntry page) => retryOmissions
        ? [
            for (final (i, b) in page.blocks.indexed)
              if (canRetryTranslation(b)) i,
          ]
        : only;
    final targets = retryOmissions
        ? [
            for (final page in ws.pages)
              if (chapterOf(page) == chapter && onlyFor(page)!.isNotEmpty) page,
          ]
        : only == null
        ? ws.stepPages
        : [?ws.currentPage];
    if (targets.isEmpty) return;
    final start = targets.first;
    final plans = {
      for (final page in targets)
        page.id: retryOmissions ? [ManualStep.translate] : plan(step, page, only: only, readFirst: readFirst),
    };
    // Through a chat no text is searched for (the owner, 2026-12-07): the
    // frames are the user's — drawn, picked, found before; a page without
    // frames is left out, not searched (many pages have no text at all).
    if (chat != null) {
      for (final id in plans.keys) {
        plans[id] = [
          for (final s in plans[id]!)
            if (s != ManualStep.detect) s,
        ];
      }
      if (targets.every((p) => p.blocks.isEmpty)) {
        ui.showError(const ChatNoFramesException());
        return;
      }
    }
    final settings0 = ref.read(settingsProvider);
    // Frames found but not read: a frame may be left empty on purpose (a
    // sound, a picture), so they are read only when the user wants that.
    // Pages without frames are found and read as before; reading and
    // translating through the chat reads anyway.
    if (step == ManualStep.translate && !retryOmissions && chat != ExchangeMode.both && !readFirst) {
      final unread = [
        for (final page in targets)
          if (page.blocks.isNotEmpty && _unread(page, only).isNotEmpty) page,
      ];
      final count = unread.fold(0, (n, page) => n + _unread(page, only).length);
      if (count > 0) {
        var choice = settings0.emptyFrames;
        if (choice == EmptyFrames.ask) {
          final answer = await ui.confirmEmptyFrames(count);
          if (answer == null) return;
          choice = answer.choice;
          if (answer.remember) await ref.read(settingsProvider.notifier).change((s) => s.emptyFrames = choice);
        }
        if (choice == EmptyFrames.skip) {
          for (final page in unread) {
            plans[page.id] = [
              for (final s in plans[page.id]!)
                if (s != ManualStep.recognize) s,
            ];
          }
        }
      }
    }
    bool viaChat(ManualStep s) => switch (chat) {
      null =>
        (s == ManualStep.recognize && readsThroughChat(settings0)) ||
            (s == ManualStep.translate && translatesThroughChat(settings0)),
      ExchangeMode.recognize => s == ManualStep.recognize,
      ExchangeMode.translate => s == ManualStep.translate,
      ExchangeMode.both => s == ManualStep.recognize || s == ManualStep.translate,
    };
    final rounds = chat != null
        ? [chat]
        : chatRounds(
            settings0,
            read: plans.values.any((s) => s.contains(ManualStep.recognize)),
            translate: plans.values.any((s) => s.contains(ManualStep.translate)),
          );
    final parts = {for (final steps in plans.values) ...steps.where((s) => !viaChat(s)).map(_part).nonNulls};
    final services = ref.read(servicesProvider);
    final workspace = ref.read(workspaceProvider.notifier);
    final log = services.appLog.child(stage: 'edit');
    // "Allowed once": for this run, its pages included.
    final network = NetworkRun(ref.read(onceApprovalsProvider));
    if (plans.values.any((s) => s.any((x) => x == ManualStep.translate && !viaChat(x))) &&
        (!await checkTranslatorKey(ref, ui) || !await approveTranslatorNetwork(ref, ui, run: network))) {
      network.close();
      return;
    }
    if (plans.values.any((s) => s.any((x) => x == ManualStep.recognize && !viaChat(x))) &&
        !await checkReaderNetwork(ref, ui, run: network)) {
      network.close();
      return;
    }
    final cancel = _cancel = CancelToken();
    state = StepState(pageId: start.id, step: step, stage: 'loading', pages: targets.length);
    final pool = ref.read(workerPoolProvider);
    // What the run took, for the line under the step buttons (the wait for a
    // chat's answer is not counted).
    final times = <ManualStep, int>{};
    var count = 0, empty = 0;
    final timedPages = <String>{};
    StepResult? result;
    PipelineWorker? worker;
    try {
      final ready = await ensureModels(
        ref,
        ui,
        cancel,
        parts: parts,
        sourceLanguages: {for (final page in targets) page.sourceOf(ref.read(settingsProvider))},
        onProgress: (f) => state = state.copyWith(stage: 'download', download: f),
      );
      if (!ready) return;
      state = state.copyWith(stage: 'loading');
      final (setup, key) = await currentWorkerSetup(ref);
      worker = await pool.acquire(setup, key, log);
      await worker.load(parts, cancel: cancel);
      final settings = ref.read(settingsProvider);
      log.info('step_start', {'step': step.name, 'pages': targets.length});
      final active = worker;
      var cleaningReady = false;
      Future<int> commitOmissions(PageEntry page, Map<int, TextBlock> updates) async {
        if (updates.isEmpty) return 0;
        cancel.throwIfCancelled();
        PageEntry? belowPage(WorkspaceState ws) {
          final index = ws.pages.indexWhere((p) => p.id == page.id);
          return ws.webtoon && index >= 0 && index + 1 < ws.pages.length ? ws.pages[index + 1] : null;
        }

        final before = ref.read(workspaceProvider);
        final below = belowPage(before);
        var cleanPath = page.cleanPath;
        var overflowPath = page.overflowPath;
        if (cleanPath != null) {
          if (!cleaningReady) {
            const cleaning = {PipelinePart.textMask, PipelinePart.inpainter};
            if (!await ensureModels(
              ref,
              ui,
              cancel,
              parts: cleaning,
              onProgress: (f) => state = state.copyWith(stage: 'download', download: f),
            )) {
              throw const CancelledException();
            }
            state = state.copyWith(stage: 'loading');
            await active.load(cleaning, cancel: cancel);
            cleaningReady = true;
          }
          final blocks = updates.values.toList();
          state = state.copyWith(stage: _stage(ManualStep.mask), pageId: page.id);
          final mask = await active.makeMask(
            page.name,
            path: cleanPath,
            blocks: blocks,
            below: below?.basePath,
            cancel: cancel,
          );
          // The mask may include other text inside the same bubble.
          for (final (i, block) in page.blocks.indexed) {
            if (updates.containsKey(i)) continue;
            final box = block.xyxy.clampTo(mask.width, mask.height);
            if (box.isEmpty) continue;
            for (var y = box.y1; y < box.y2; y++) {
              final row = y * mask.width;
              mask.data.fillRange(row + box.x1, row + box.x2, 0);
            }
          }
          if (mask.countNonZero() > 0) {
            state = state.copyWith(stage: _stage(ManualStep.clean));
            final cleaned = await active.inpaint(
              page.name,
              path: cleanPath,
              mask: mask,
              blocks: blocks,
              below: below?.basePath,
              cancel: cancel,
            );
            final dir = workspace.pageDir(page.id).path;
            final stamp = _stamp();
            cleanPath = p.join(dir, 'clean_$stamp.png');
            final outputs = <WorkerOutput>[ImageOutput(cleanPath, cleaned.clean)];
            if (cleaned.overflow case final patch?) {
              final merged = overflowPath == null ? patch : await _mergeOverflow(overflowPath, patch);
              overflowPath = p.join(dir, 'overflow_$stamp.png');
              outputs.add(PatchOutput(overflowPath, merged));
            }
            await active.save(outputs);
          }
        }

        cancel.throwIfCancelled();
        final now = ref.read(workspaceProvider);
        final latest = now.byId(page.id);
        if (latest == null) return 0;
        final next = belowPage(now);
        if (latest.cleanPath != page.cleanPath ||
            latest.overflowPath != page.overflowPath ||
            (overflowPath != page.overflowPath && (next?.id != below?.id || next?.basePath != below?.basePath)) ||
            updates.keys.any((i) => i >= latest.blocks.length || !identical(latest.blocks[i], page.blocks[i]))) {
          throw StateError('Page changed while filling translations');
        }
        final blocks = [...latest.blocks];
        updates.forEach((i, block) => blocks[i] = block);
        workspace.edit(
          page.id,
          (p) => p.copyWith(blocks: blocks, cleanPath: cleanPath, overflowPath: overflowPath),
          byHand: false,
        );
        return updates.length;
      }

      Future<void> runSteps(Map<String, List<ManualStep>> plans) async {
        final worker = active;
        for (final (n, target) in targets.indexed) {
          final id = target.id;
          final steps = plans[id]!;
          if (steps.isEmpty) continue;
          final merge = 'step:${_runs++}';
          state = state.copyWith(pageId: id, page: n + 1);
          log.info('step_page', {
            'steps': [for (final s in steps) s.name],
            'page': target.name,
          });
          for (final s in steps) {
            cancel.throwIfCancelled();
            state = state.copyWith(stage: _stage(s));
            final page = ref.read(workspaceProvider).byId(id);
            // Removed meanwhile: on to the next page.
            if (page == null) break;
            void commit(PageEntry Function(PageEntry p) change) =>
                workspace.edit(id, change, mergeKey: merge, mergeWindow: _stepMergeWindow, byHand: false);
            final seams = await webtoonSeams(ref.read(workspaceProvider), page);
            final sw = Stopwatch()..start();
            void timed([int done = 0]) {
              times[s] = (times[s] ?? 0) + sw.elapsedMilliseconds;
              if (s == step) count += done;
              timedPages.add(id);
            }

            switch (s) {
              case ManualStep.detect:
                final found = await worker.detect(
                  page.name,
                  path: page.path,
                  sourceLanguage: page.sourceOf(settings),
                  below: seams.below,
                  covered: seams.covered,
                  cancel: cancel,
                );
                timed(found.length);
                commit((p) => p.copyWith(blocks: found));
                workspace.selectBlock(null);
              case ManualStep.recognize:
                final which = only != null
                    ? [
                        for (final i in only)
                          if (i < page.blocks.length) i,
                      ]
                    : step == ManualStep.translate && !readFirst
                    ? _unread(page, null)
                    : [for (var i = 0; i < page.blocks.length; i++) i];
                if (which.isEmpty) continue;
                final read = await worker.recognize(
                  page.name,
                  path: page.path,
                  blocks: [for (final i in which) page.blocks[i].copy()],
                  sourceLanguage: page.sourceOf(settings),
                  below: seams.below,
                  cancel: cancel,
                );
                empty += read.where((b) => b.text.trim().isEmpty).length;
                timed(which.length);
                commit(
                  (p) => p.copyWith(
                    blocks: _replace(
                      p.blocks,
                      which,
                      read,
                      (old, b) => old.copy()
                        ..text = b.text
                        ..ocrAlternative = b.ocrAlternative
                        ..linePx = b.linePx
                        ..sourceStyle = b.sourceStyle,
                    ),
                  ),
                );
              case ManualStep.translate:
                final selected = onlyFor(page);
                final which = [
                  for (final (i, b) in page.blocks.indexed)
                    if ((selected == null || selected.contains(i)) && b.text.trim().isNotEmpty) i,
                ];
                if (which.isEmpty) continue;
                final List<TextBlock> done;
                try {
                  done = await worker.translate(
                    page.name,
                    path: page.path,
                    blocks: [for (final i in which) page.blocks[i].copy()],
                    otherBlocks: [
                      if (settings.rememberPages > 0 && selected != null)
                        for (final (i, b) in page.blocks.indexed)
                          if (!which.contains(i) && b.translation.trim().isNotEmpty) b.copy(),
                    ],
                    sourceLanguage: page.sourceOf(settings),
                    targetLanguage: page.targetOf(settings),
                    cancel: cancel,
                  );
                } on NoTranslationsException {
                  if (!retryOmissions) rethrow;
                  timed();
                  continue;
                }
                if (retryOmissions) {
                  final latest = ref.read(workspaceProvider).byId(id);
                  if (latest == null) continue;
                  final updates = <int, TextBlock>{};
                  for (final (k, i) in which.indexed) {
                    if (i >= latest.blocks.length || !identical(latest.blocks[i], page.blocks[i]) || k >= done.length) {
                      continue;
                    }
                    final b = done[k];
                    if (b.untranslated || !hasTranslatableContent(b.translation)) continue;
                    updates[i] = latest.blocks[i].copy()
                      ..translation = b.translation
                      ..untranslated = false;
                  }
                  timed(await commitOmissions(latest, updates));
                  continue;
                }
                timed(which.length);
                commit(
                  (p) => p.copyWith(
                    // A new translation starts from the automatic look (the owner's
                    // choice): only where its text goes stays.
                    blocks: _replace(
                      p.blocks,
                      which,
                      done,
                      (old, b) => old.copy()
                        ..translation = b.translation
                        ..untranslated = b.untranslated
                        ..style = old.style?.placeOnly,
                    ),
                  ),
                );
              case ManualStep.mask:
                final mask = await worker.makeMask(
                  page.name,
                  path: page.path,
                  blocks: page.blocks,
                  below: seams.below,
                  cancel: cancel,
                );
                final file = p.join(workspace.pageDir(id).path, 'mask_${_stamp()}.png');
                await worker.save([MaskOutput(file, mask)]);
                timed();
                commit((p) => p.copyWith(maskPath: file));
                if (step == ManualStep.mask) ref.read(editorProvider.notifier).setTool(EditorTool.brush);
              case ManualStep.clean:
                final mask = await _currentMask(page);
                final cleaned = await worker.inpaint(
                  page.name,
                  path: page.basePath,
                  mask: mask,
                  blocks: page.blocks,
                  below: seams.below,
                  cancel: cancel,
                );
                final dir = workspace.pageDir(id).path;
                final file = p.join(dir, 'clean_${_stamp()}.png');
                final overflow = cleaned.overflow;
                final patch = overflow == null ? null : p.join(dir, 'overflow_${_stamp()}.png');
                await worker.save([ImageOutput(file, cleaned.clean), if (patch != null) PatchOutput(patch, overflow!)]);
                timed();
                // A mask within the page leaves what was cleaned below it.
                final reached = mask.height > cleaned.clean.height;
                commit(
                  (p) => p.copyWith(
                    cleanPath: file,
                    maskPath: null,
                    strokes: const [],
                    overflowPath: reached ? patch : p.overflowPath,
                  ),
                );
                ref.read(editorProvider.notifier).setView(ViewMode.result);
            }
          }
          workspace.updatePage(
            id,
            (p) => p.status == PageStatus.skipped ? p.copyWith(status: PageStatus.pending, reason: null) : p,
          );
        }
      }

      // Reading by a model by key: the pages are read together, as many
      // bubbles in one request as it takes (the owner's idea); translated in
      // the same requests when it translates too.
      final reading = only == null && rounds.isEmpty ? readingPlan(services.registry, settings) : null;
      final grouped = reading != null && plans.values.any((s) => s.contains(ManualStep.recognize));
      final size = only == null && !retryOmissions ? pagesPerRequest(services.registry, settings) : 1;

      /// Reads the pages whose plan reads; returns those translated with it.
      Future<Set<String>> readTogether(({bool together, int maxBlocks}) reading) async {
        final ws = ref.read(workspaceProvider);
        final jobs = <({PageEntry page, List<int> which, bool translate})>[];
        for (final target in targets) {
          if (!plans[target.id]!.contains(ManualStep.recognize)) continue;
          final page = ws.byId(target.id);
          if (page == null) continue;
          final which = step == ManualStep.translate && !readFirst
              ? _unread(page, null)
              : [for (var i = 0; i < page.blocks.length; i++) i];
          if (which.isEmpty) continue;
          // Translated with the reading only when every block is read:
          // others would need a translator anyway.
          final translate =
              reading.together &&
              plans[target.id]!.contains(ManualStep.translate) &&
              which.length == page.blocks.length;
          jobs.add((page: page, which: which, translate: translate));
        }
        final translated = <String>{};
        String together(({PageEntry page, List<int> which, bool translate}) j) =>
            '${chapterOf(j.page)}|${j.page.sourceOf(settings)}|${j.page.targetOf(settings)}|${j.translate}';
        for (final pack in packsByBlocks(jobs, reading.maxBlocks, (j) => j.which.length, together)) {
          cancel.throwIfCancelled();
          final first = pack.first.page;
          state = state.copyWith(pageId: first.id, stage: _stage(ManualStep.recognize));
          final pages = ref.read(workspaceProvider).pages;
          final packJobs = <PackJob>[];
          for (final j in pack) {
            final seams = await webtoonSeams(ref.read(workspaceProvider), j.page);
            packJobs.add(
              PackJob(j.page.name, j.page.path, pages.indexWhere((p) => p.id == j.page.id) + 1, [
                for (final i in j.which) j.page.blocks[i].copy(),
              ], below: seams.below),
            );
          }
          final sw = Stopwatch()..start();
          final read = await active.readPack(
            packJobs,
            sourceLanguage: first.sourceOf(settings),
            targetLanguage: first.targetOf(settings),
            translate: pack.first.translate,
            cancel: cancel,
          );
          times[ManualStep.recognize] = (times[ManualStep.recognize] ?? 0) + sw.elapsedMilliseconds;
          for (final (n, j) in pack.indexed) {
            empty += read[n].where((b) => b.text.trim().isEmpty).length;
            if (step == ManualStep.recognize) count += j.which.length;
            if (j.translate) {
              translated.add(j.page.id);
              if (step == ManualStep.translate) count += read[n].where((b) => b.text.trim().isNotEmpty).length;
            }
            timedPages.add(j.page.id);
            workspace.edit(
              j.page.id,
              (p) => p.copyWith(
                blocks: _replace(p.blocks, j.which, read[n], (old, b) {
                  final out = old.copy()
                    ..text = b.text
                    ..ocrAlternative = b.ocrAlternative
                    ..linePx = b.linePx
                    ..sourceStyle = b.sourceStyle;
                  if (j.translate) {
                    // As a new translation: it starts from the automatic look.
                    out
                      ..translation = b.translation
                      ..untranslated = b.untranslated
                      ..style = _freshStyle(old.style, b.style);
                  }
                  return out;
                }),
              ),
              mergeKey: 'step:${_runs++}',
              mergeWindow: _stepMergeWindow,
              byHand: false,
            );
          }
        }
        return translated;
      }

      /// Several pages in one request (the owner's idea): the translation of
      /// [ready] in packs.
      Future<void> translatePacks(List<PageEntry> ready) async {
        String together(PageEntry p) => '${chapterOf(p)}|${p.sourceOf(settings)}|${p.targetOf(settings)}';
        for (final pack in packsOf(ready, size, together)) {
          cancel.throwIfCancelled();
          state = state.copyWith(pageId: pack.first.id, stage: _stage(ManualStep.translate));
          final which = {
            for (final page in pack)
              page.id: [
                for (final (i, b) in page.blocks.indexed)
                  if (b.text.trim().isNotEmpty) i,
              ],
          };
          final pages = ref.read(workspaceProvider).pages;
          final sw = Stopwatch()..start();
          final done = await translatePackSplitting(
            active,
            [
              for (final page in pack)
                PackJob(page.name, page.path, pages.indexWhere((p) => p.id == page.id) + 1, [
                  for (final i in which[page.id]!) page.blocks[i].copy(),
                ]),
            ],
            sourceLanguage: pack.first.sourceOf(settings),
            targetLanguage: pack.first.targetOf(settings),
            cancel: cancel,
          );
          times[ManualStep.translate] = (times[ManualStep.translate] ?? 0) + sw.elapsedMilliseconds;
          for (final (n, page) in pack.indexed) {
            count += which[page.id]!.length;
            timedPages.add(page.id);
            workspace.edit(
              page.id,
              (p) => p.copyWith(
                // As one page: a new translation starts from the automatic look.
                blocks: _replace(
                  p.blocks,
                  which[page.id]!,
                  done[n],
                  (old, b) => old.copy()
                    ..translation = b.translation
                    ..untranslated = b.untranslated
                    ..style = old.style?.placeOnly,
                ),
              ),
              mergeKey: 'step:${_runs++}',
              mergeWindow: _stepMergeWindow,
              byHand: false,
            );
          }
        }
      }

      final packed =
          rounds.isEmpty && size > 1 && targets.length > 1 && plans.values.any((s) => s.contains(ManualStep.translate));
      if (grouped || packed) {
        // The steps before reading (or translating) on every page, then those
        // together, then the steps after them.
        bool shared(ManualStep s) => s == ManualStep.translate || (grouped && s == ManualStep.recognize);
        await runSteps({for (final e in plans.entries) e.key: e.value.takeWhile((s) => !shared(s)).toList()});
        final translated = grouped ? await readTogether(reading) : const <String>{};
        final ws = ref.read(workspaceProvider);
        final left = [
          for (final t in targets)
            if (plans[t.id]!.contains(ManualStep.translate) && !translated.contains(t.id))
              if (ws.byId(t.id) case final page? when page.blocks.any((b) => b.text.trim().isNotEmpty)) page,
        ];
        if (packed) {
          await translatePacks(left);
        } else {
          await runSteps({
            for (final t in targets) t.id: [if (left.any((p) => p.id == t.id)) ManualStep.translate],
          });
        }
        await runSteps({
          for (final e in plans.entries) e.key: e.value.skipWhile((s) => !shared(s)).where((s) => !shared(s)).toList(),
        });
      } else if (rounds.isEmpty) {
        await runSteps(plans);
      } else {
        await runSteps({for (final e in plans.entries) e.key: e.value.takeWhile((s) => !viaChat(s)).toList()});
        for (final mode in rounds) {
          cancel.throwIfCancelled();
          state = state.copyWith(stage: 'exchange');
          final ws = ref.read(workspaceProvider);
          final byPage = <String, List<int>>{
            for (final target in targets)
              if (ws.byId(target.id) case final page?)
                target.id: retryOmissions
                    ? onlyFor(page)!
                    : only != null
                    ? [
                        for (final i in only)
                          if (i < page.blocks.length) i,
                      ]
                    : mode == ExchangeMode.recognize && step == ManualStep.translate && !readFirst
                    ? _unread(page, null)
                    : [for (var i = 0; i < page.blocks.length; i++) i],
          };
          final request = ExchangeRequest(
            pageIds: [
              for (final t in targets)
                if (byPage[t.id]?.isNotEmpty ?? false) t.id,
            ],
            mode: mode,
            only: byPage,
            fromRun: true,
            modeFixed: retryOmissions,
            retryOmissions: retryOmissions,
            commitOmissions: retryOmissions ? commitOmissions : null,
          );
          if (request.pageIds.isEmpty) continue;
          if (!await ui.exchange(request)) throw const CancelledException();
        }
        await runSteps({
          for (final e in plans.entries)
            e.key: e.value.skipWhile((s) => !viaChat(s)).where((s) => !viaChat(s)).toList(),
        });
      }
      if (timedPages.isNotEmpty) {
        result = StepResult(step: step, pages: timedPages.length, count: count, ms: times, empty: empty);
      }
      log.info('step_done', {
        'step': step.name,
        'pages': targets.length,
        'ms': {for (final e in times.entries) e.key.name: e.value},
      });
    } on CancelledException {
      log.info('step_cancelled', {'step': step.name});
    } catch (e, st) {
      log.error('step_failed', e, st, {'step': step.name, 'page': start.name});
      ui.showError(e);
    } finally {
      network.close();
      if (worker != null) pool.release(worker);
      _cancel = null;
      state = StepState(last: result);
    }
  }

  /// "Fit to letters" on the current page: the pieces of its mask at [seeds]
  /// (none: every piece) shrink to the letters inside them plus [margin]
  /// pixels, as one undo step (the owner's idea). The letters are found in
  /// what is under the mask now (the cleaned image after a cleaning). Null
  /// when nothing ran (no mask, a step running, stopped, an error shown).
  Future<FitMaskResult?> fitMask(BatchUi ui, List<Point2> seeds, {int margin = fitMaskMargin}) async {
    if (state.running || ref.read(batchProvider) is BatchRunning) return null;
    final page = ref.read(workspaceProvider).currentPage;
    if (page == null || !page.hasMask) return null;
    final services = ref.read(servicesProvider);
    final log = services.appLog.child(stage: 'edit');
    final cancel = _cancel = CancelToken();
    state = StepState(pageId: page.id, step: ManualStep.mask, stage: 'loading');
    final pool = ref.read(workerPoolProvider);
    PipelineWorker? worker;
    try {
      const parts = {PipelinePart.textMask};
      final ready = await ensureModels(
        ref,
        ui,
        cancel,
        parts: parts,
        onProgress: (f) => state = state.copyWith(stage: 'download', download: f),
      );
      if (!ready) return null;
      final (setup, key) = await currentWorkerSetup(ref);
      worker = await pool.acquire(setup, key, log);
      await worker.load(parts, cancel: cancel);
      state = state.copyWith(stage: _stage(ManualStep.mask));
      final sw = Stopwatch()..start();
      final mask = await _currentMask(page);
      final result = await worker.fitMask(
        page.name,
        path: page.basePath,
        mask: mask,
        seeds: seeds,
        margin: margin,
        cancel: cancel,
      );
      log.info('fit_mask', {
        'pieces': seeds.isEmpty ? 'all' : seeds.length,
        'fitted': result.fitted,
        'empty': result.empty,
        'ms': sw.elapsedMilliseconds,
      });
      if (result.fitted == 0) return result;
      final file = p.join(ref.read(workspaceProvider.notifier).pageDir(page.id).path, 'mask_${_stamp()}.png');
      await worker.save([MaskOutput(file, result.mask)]);
      cancel.throwIfCancelled();
      // Painted on meanwhile: that is kept, nothing is fitted.
      final latest = ref.read(workspaceProvider).byId(page.id);
      if (latest == null ||
          latest.maskPath != page.maskPath ||
          latest.basePath != page.basePath ||
          !identical(latest.strokes, page.strokes)) {
        return null;
      }
      ref.read(workspaceProvider.notifier).edit(page.id, (p) => p.copyWith(maskPath: file, strokes: const []));
      return result;
    } on CancelledException {
      log.info('fit_mask_cancelled');
      return null;
    } catch (e, st) {
      log.error('fit_mask_failed', e, st, {'page': page.name});
      ui.showError(e);
      return null;
    } finally {
      if (worker != null) pool.release(worker);
      _cancel = null;
      state = const StepState();
    }
  }

  Future<GrayImage> _currentMask(PageEntry page) => currentPageMask(page);
}

/// The generated mask plus the strokes of [page], at the page's size (taller
/// on a webtoon page whose mask reaches into the page below).
Future<GrayImage> currentPageMask(PageEntry page) async {
  final maskPath = page.maskPath;
  final base = maskPath == null ? null : await readGrayInBackground(maskPath);
  final (w, h) = base == null ? await imageFileSize(page.path) : (base.width, base.height);
  return rasterizeMask(w, h, base: base, strokes: page.strokes);
}

/// The look of a new translation: only where its text goes stays, with the
/// bold words of [result] (stars in a model's answer).
BlockStyle? _freshStyle(BlockStyle? old, BlockStyle? result) {
  final place = old?.placeOnly;
  final runs = result?.runs;
  if (runs == null || runs.isEmpty) return place;
  final style = (place ?? const BlockStyle()).copyWith(runs: runs);
  return style.isEmpty ? null : style;
}

/// [blocks] with the blocks at [indexes] updated from [results] by [apply].
List<TextBlock> _replace(
  List<TextBlock> blocks,
  List<int> indexes,
  List<TextBlock> results,
  TextBlock Function(TextBlock old, TextBlock result) apply,
) {
  final out = [...blocks];
  for (final (k, i) in indexes.indexed) {
    if (i < out.length && k < results.length) out[i] = apply(out[i], results[k]);
  }
  return out;
}

String _stamp() => '${DateTime.now().microsecondsSinceEpoch}';

/// Keep earlier seam pixels wherever the new mask is transparent.
Future<SeamPatch> _mergeOverflow(String path, SeamPatch patch) async {
  final (oldImage, oldAlpha) = await readRgbaInBackground(path);
  final w = patch.alpha.width;
  final h = oldAlpha.height > patch.alpha.height ? oldAlpha.height : patch.alpha.height;
  final image = RgbImage.filled(w, h, 0, 0, 0);
  final alpha = GrayImage.zeros(w, h);
  for (final layer in [SeamPatch(oldImage, oldAlpha), patch]) {
    final width = layer.alpha.width < w ? layer.alpha.width : w;
    for (var y = 0; y < layer.alpha.height; y++) {
      for (var x = 0; x < width; x++) {
        final opacity = layer.alpha.at(x, y);
        if (opacity == 0) continue;
        alpha.data[y * w + x] = opacity;
        final dst = image.offset(x, y);
        final src = layer.image.offset(x, y);
        image.data.setRange(dst, dst + 3, layer.image.data, src);
      }
    }
  }
  return SeamPatch(image, alpha);
}

/// Through a chat, none of the pages has frames: nothing to send (no text is
/// searched for through a chat).
class ChatNoFramesException implements Exception {
  const ChatNoFramesException();
}

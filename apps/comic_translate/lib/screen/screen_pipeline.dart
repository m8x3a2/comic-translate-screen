/// Reading and translating pictures of the screen with the program's own
/// background worker, set up for "Sites and games" (the line detector, the
/// screen's recognition level) and the Screen Translator's translator
/// (offline by default). Translations are remembered: a line seen again is
/// not translated again (Translumo's cache).
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../pipeline/page_pipeline.dart';
import '../pipeline/pipeline_worker.dart';
import '../state/app_state.dart';
import '../state/batch.dart';
import '../state/worker_pool.dart';
import 'text_similarity.dart';

/// What the Screen Translator needs of the models.
const screenParts = {PipelinePart.detector, PipelinePart.ocr, PipelinePart.translator};

/// [settings] as the Screen Translator works: screens, its own translator.
AppSettings screenSettings(AppSettings settings) {
  final s = AppSettings.fromJson(settings.toJson())
    ..contentKind = ContentKind.screens
    ..translator = screenTranslatorId(settings);
  // Offline on the screen: always "Low" and quick (one variant per
  // sentence) — the screen wants speed, and no big model to download.
  s.plugins['opus_mt'] = {...?s.plugins['opus_mt'], 'level': 'low', 'quick': true};
  return s;
}

/// The translator the screen uses: its own choice or the program's.
String screenTranslatorId(AppSettings settings) {
  final choice = settings.screenTool.translator;
  return choice == ScreenToolSettings.sameTranslator ? settings.translator : choice;
}

/// Models the Screen Translator still needs to download.
Future<List<ModelSpec>> screenMissingModels(Ref ref) {
  final services = ref.read(servicesProvider);
  return missingModels(
    services.registry,
    services.models,
    screenSettings(ref.read(settingsProvider)),
    parts: screenParts,
  );
}

final _englishMark = RegExp(r'\s*\((англ|англ\.)\)', caseSensitive: false);

/// [translation] of [source] as shown over the screen: without OPUS-MT's
/// "(англ.)" (a word it could not translate), and empty when nothing was
/// translated (the same letters came back: a name, a number, or text in
/// another language read as this one) — the original stays visible there.
String cleanScreenTranslation(String source, String translation) {
  final t = translation.replaceAll(_englishMark, '').trim();
  final from = comparable(source), to = comparable(t);
  // Read with "translation only": no original to compare with.
  if (from.isEmpty) return to.isEmpty ? '' : t;
  if (from.length < 2 || to.isEmpty || to == from) return '';
  return t;
}

/// [blocks] (in reading order) as one block: the text of all of them, over
/// the box around them all (a frame "as one text").
List<TextBlock> wholeFrameBlock(List<TextBlock> blocks) {
  if (blocks.length < 2) return blocks;
  var x1 = blocks.first.xyxy.x1, y1 = blocks.first.xyxy.y1, x2 = blocks.first.xyxy.x2, y2 = blocks.first.xyxy.y2;
  for (final b in blocks) {
    if (b.xyxy.x1 < x1) x1 = b.xyxy.x1;
    if (b.xyxy.y1 < y1) y1 = b.xyxy.y1;
    if (b.xyxy.x2 > x2) x2 = b.xyxy.x2;
    if (b.xyxy.y2 > y2) y2 = b.xyxy.y2;
  }
  final one = blocks.first.copy()
    ..xyxy = BBox(x1, y1, x2, y2)
    ..lines = [for (final b in blocks) ...b.lines]
    ..text = blocks.map((b) => b.text.trim()).where((t) => t.isNotEmpty).join(' ')
    ..translation = '';
  return [one];
}

class ScreenPipeline {
  ScreenPipeline(this.ref);

  final Ref ref;
  PipelineWorker? _worker;
  var _acquired = false;
  final _translations = <String, String>{};

  Future<PipelineWorker> _ready() async {
    final current = _worker;
    if (current != null && !current.isClosed) return current;
    final services = ref.read(servicesProvider);
    final settings = settingsForTranslators(screenSettings(ref.read(settingsProvider)), '');
    final spec = await PipelineSpec.resolve(
      services,
      settings,
      sourceLanguage: settings.sourceLanguage,
      targetLanguage: settings.targetLanguage,
    );
    final setup = WorkerSetup(
      spec: spec,
      modelsDir: services.models.root.path,
      runLabel: 'screen',
      homeDir: AppPaths.homeDir(),
      registry: ref.read(workerRegistryProvider),
      preload: screenParts,
      usageFile: services.paths.usageFile.path,
      historyFile: services.paths.historyFile.path,
    );
    final pool = ref.read(workerPoolProvider);
    if (_acquired) pool.release();
    final worker = await pool.acquire(setup, 'screen|${spec.fingerprint}|${services.models.root.path}', _log);
    _acquired = true;
    return _worker = worker;
  }

  EventLog get _log => ref.read(servicesProvider).appLog.child(stage: 'screen');

  /// Blocks of [image] with their text and translation.
  Future<List<TextBlock>> read(RgbImage image, CancelToken cancel, [bool whole = false]) async {
    final worker = await _ready();
    final settings = ref.read(settingsProvider);
    final source = settings.sourceLanguage, target = settings.targetLanguage;
    final found = await worker.detect('screen', image: image, sourceLanguage: source, cancel: cancel);
    if (found.isEmpty) return const [];
    final plan = readingPlan(ref.read(servicesProvider).registry, screenSettings(settings));
    if (plan != null && plan.together) {
      // A model by key reads and translates at once (with "translation only"
      // it writes just the translation): no translator after it.
      final read = await worker.readPack(
        [PackJob('screen', '', 1, whole ? wholeFrameBlock(found) : found, image: image)],
        sourceLanguage: source,
        targetLanguage: target,
        translate: true,
        cancel: cancel,
      );
      return [
        for (final b in read.single)
          if ((b..translation = cleanScreenTranslation(b.text == onlyTranslationText ? '' : b.text, b.translation))
              .translation
              .isNotEmpty)
            b,
      ];
    }
    final read = await worker.recognize('screen', image: image, blocks: found, sourceLanguage: source, cancel: cancel);
    var texts = [
      for (final b in read)
        if (comparable(b.text).isNotEmpty) b,
    ];
    if (whole) texts = wholeFrameBlock(texts);
    final todo = [
      for (final b in texts)
        if (!_translations.containsKey(_key(b.text))) b,
    ];
    if (todo.isNotEmpty) {
      final done = await worker.translate(
        'screen',
        image: image,
        blocks: todo,
        sourceLanguage: source,
        targetLanguage: target,
        cancel: cancel,
      );
      for (final (i, b) in done.indexed) {
        if (b.translation.trim().isNotEmpty) _translations[_key(todo[i].text)] = b.translation;
      }
    }
    for (final b in texts) {
      b.translation = cleanScreenTranslation(b.text, _translations[_key(b.text)] ?? '');
    }
    return texts;
  }

  static String _key(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Another translator was chosen: a new worker and no remembered
  /// translations.
  void reset() {
    dispose();
    _translations.clear();
  }

  /// The models stay loaded a few minutes after, as for pages.
  void dispose() {
    if (_acquired) ref.read(workerPoolProvider).release();
    _acquired = false;
    _worker = null;
  }
}

/// Reading and translating pictures of the screen with the program's own
/// background worker, set up for "Sites and games" (the line detector, the
/// screen's recognition level) and the Screen Translator's translator
/// (offline by default), its language of the text and its connection of
/// "Own server", and its own recognition (engine, model, connection, "from
/// the picture" or "OCR + translation", 2026-11-27). Translations are
/// remembered: a line seen again is not translated again (Translumo's
/// cache), until the translator, its settings or the languages change.
/// Several frames can go in one request. What could not be shown is
/// counted, so the screen can tell why.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:ct_core/ct_core.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../pipeline/page_pipeline.dart';
import '../pipeline/pipeline_worker.dart';
import '../state/app_state.dart';
import '../state/batch.dart';
import '../state/worker_pool.dart';
import 'screen_session.dart';
import 'text_similarity.dart';

/// The models needed to start reading. Detection is loaded on demand if a
/// later frame needs it, and one-step vision OCR does its own translation.
Set<PipelinePart> screenParts(PluginRegistry registry, AppSettings settings) => {
  if (!settings.screenTool.whole || !registry.readsWholePage(settings.ocr)) PipelinePart.detector,
  PipelinePart.ocr,
  if (readingPlan(registry, settings)?.together != true) PipelinePart.translator,
};

/// Permission for the screen OCR endpoint for the current session.
final screenOcrApprovalProvider = Provider<Set<String>>((ref) => {});

/// [settings] as the Screen Translator works: screens (or comics, when it
/// is told so), its own translator (a connection of "Own server" too),
/// language of the text and recognition ([AppSettings.screenOcr]: its
/// engine, model and connection, and whether the model translates while it
/// reads).
AppSettings screenSettings(AppSettings settings) {
  final tool = settings.screenTool;
  final ocr = settings.screenOcr;
  final s = AppSettings.fromJson(settings.toJson())
    ..contentKind = tool.content == ScreenContent.comics ? ContentKind.comics : ContentKind.screens
    ..translator = screenTranslatorId(settings)
    ..sendPageImage = false
    ..ocr = ocr.engine;
  s.plugins[ocr.engine] = {
    ...ocr.valuesOf(ocr.engine),
    if (ocr.byModel) ...{'together': ocr.fromImage, 'only_translation': ocr.onlyTranslation, 'page_pictures': false},
  };
  if (ocr.engine == ScreenOcrSettings.ownServerOcrId) s.ownServerOcrProfile = ocr.profile;
  final profile = tool.ownServerProfile;
  // A connection that is gone: the first one.
  if (profile != null) s.ownServerProfile = settings.ownServerNames.containsKey(profile) ? profile : '';
  if (tool.sourceLanguage.isNotEmpty) s.sourceLanguage = tool.sourceLanguage;
  // Offline on the screen: always "Low" and quick (one variant per
  // sentence) — the screen wants speed, and no big model to download.
  s.plugins['opus_mt'] = {...?s.plugins['opus_mt'], 'level': 'low', 'quick': true};
  return s;
}

/// What reading on the screen depends on: the recognition and its model,
/// the translator and its settings, the languages. When it changes, the
/// next reading shows its result anew (nothing is read by itself).
String screenReadingKey(AppSettings settings) {
  final s = screenSettings(settings);
  return jsonEncode({
    'ocr': s.ocr,
    'ocr_values': s.pluginValues(s.ocr),
    'ocr_profile': s.ownServerOcrProfile,
    'translator': s.translator,
    'translator_values': s.pluginValues(s.translator),
    'profile': s.ownServerProfile,
    'source': s.sourceLanguage,
    'target': s.targetLanguage,
    'content': s.contentKind.name,
    'detector': s.activeDetector,
    'detector_values': s.pluginValues(s.activeDetector),
    'context': s.extraContext,
  }, toEncodable: (o) => '$o');
}

/// The translator plugin the screen uses: its own choice or the program's.
String screenTranslatorId(AppSettings settings) {
  final choice = settings.screenTool.translator;
  if (choice == ScreenToolSettings.sameTranslator) return settings.translator;
  if (settings.screenTool.ownServerProfile != null) return 'openai_compatible';
  return choice;
}

/// Models the Screen Translator still needs to download.
Future<List<ModelSpec>> screenMissingModels(PluginRegistry registry, ModelManager models, AppSettings settings) =>
    missingModels(registry, models, settings, parts: screenParts(registry, settings));

final _englishMark = RegExp(r'\s*\((англ|англ\.)\)', caseSensitive: false);

/// Han, kana and hangul: one of them alone is a word.
final _cjk = RegExp(r'[぀-ヿ㐀-䶿一-鿿가-힯]');

/// Whether [translation] is [source] again (the same letters and digits).
bool sameAsSource(String source, String translation) {
  final from = comparable(source), to = comparable(translation.replaceAll(_englishMark, ''));
  return from.isNotEmpty && from == to;
}

/// [translation] of [source] as shown over the screen: without OPUS-MT's
/// "(англ.)" (a word it could not translate), and empty when nothing was
/// translated (the same letters came back: a name, a number, or text in
/// another language read as this one) — the original stays visible there.
/// One Latin letter or digit read alone is not shown (more often a speck
/// than text); one Chinese, Japanese or Korean character is a word.
String cleanScreenTranslation(String source, String translation) {
  final t = translation.replaceAll(_englishMark, '').trim();
  final from = comparable(source), to = comparable(t);
  // Read with "translation only": no original to compare with.
  if (from.isEmpty) return to.isEmpty ? '' : t;
  if (to.isEmpty || to == from) return '';
  if (from.length < 2 && !_cjk.hasMatch(from)) return '';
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

/// The whole picture of a frame as one block: a model that sees pictures
/// reads what is in it by itself, the line finder is not needed (vertical
/// manga text across which it finds rows, the owner's case of 2026-11-26).
TextBlock frameBlock(int width, int height) {
  final m = math.min(2, math.min(width, height) ~/ 8);
  final box = BBox(m, m, math.max(m + 1, width - m), math.max(m + 1, height - m));
  return TextBlock(xyxy: box, textClass: TextClass.free, lines: [TextLine.box(box)])..fixedLines = true;
}

/// [blocks] in reading order for the screen: tall narrow ones are columns of
/// vertical text and go from right to left whatever the language set
/// (Japanese read with "English" set came out backwards).
List<TextBlock> screenOrder(List<TextBlock> blocks) {
  for (final b in blocks) {
    if (b.direction != TextDirection.vertical && b.xyxy.height > 1.5 * b.xyxy.width && b.xyxy.width > 0) {
      b.direction = TextDirection.vertical;
    }
  }
  return sortBlocks(blocks, rightToLeft: true);
}

bool _kana(int r) => r >= 0x3040 && r <= 0x30FF;
bool _han(int r) => (r >= 0x4E00 && r <= 0x9FFF) || (r >= 0x3400 && r <= 0x4DBF);
bool _hangul(int r) => (r >= 0xAC00 && r <= 0xD7AF) || (r >= 0x1100 && r <= 0x11FF);
bool _cyrillic(int r) => r >= 0x400 && r <= 0x4FF;
bool _latin(int r) => (r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A) || (r >= 0xC0 && r <= 0x24F);

/// The language to tell the translator for [text] read with [source] set:
/// the one its letters tell when they are not of [source]'s writing (kana:
/// Japanese, hangul: Korean, Chinese characters alone: Chinese, Cyrillic:
/// Russian), "Auto" for Latin letters read with a language of other letters
/// set (they do not tell which language), else [source].
String sourceByLetters(String text, String source) {
  var kana = 0, han = 0, hangul = 0, cyrillic = 0, latin = 0;
  for (final r in text.runes) {
    if (_kana(r)) {
      kana++;
    } else if (_han(r)) {
      han++;
    } else if (_hangul(r)) {
      hangul++;
    } else if (_cyrillic(r)) {
      cyrillic++;
    } else if (_latin(r)) {
      latin++;
    }
  }
  final total = kana + han + hangul + cyrillic + latin;
  if (total < 2) return source;
  final String? told;
  if (kana > 0 && kana + han >= total / 2) {
    told = 'Japanese';
  } else if (hangul >= total / 2) {
    told = 'Korean';
  } else if (han >= total / 2) {
    told = 'Chinese';
  } else if (cyrillic >= total / 2) {
    told = 'Russian';
  } else {
    told = null;
  }
  const otherLetters = {'Japanese', 'Chinese', 'Korean', 'Russian'};
  if (told == null) return latin >= total / 2 && otherLetters.contains(source) ? Languages.auto : source;
  if (told == source) return source;
  // Kanji alone are Japanese too.
  if (told == 'Chinese' && (source == 'Japanese' || source == 'Korean')) return source;
  return told;
}

/// The blocks a model read and translated at once, as the screen shows them
/// (see [cleanScreenTranslation]); [found]: the blocks found before,
/// [byFrame]: the frame went whole (no text looked for), [onlyTranslation]:
/// the model wrote the translation alone.
ScreenReading togetherReading(List<TextBlock> read, int found, {bool byFrame = false, bool onlyTranslation = false}) {
  final blocks = <TextBlock>[];
  var unchanged = 0;
  for (final b in read) {
    final source = b.text == onlyTranslationText ? '' : b.text;
    if (comparable(source).isEmpty && comparable(b.translation).isEmpty) continue;
    final raw = b.translation;
    b.translation = b.untranslated ? '' : cleanScreenTranslation(source, raw);
    if (b.translation.isEmpty && sameAsSource(source, raw)) unchanged++;
    blocks.add(b);
  }
  return ScreenReading(blocks, found: found, unchanged: unchanged, byFrame: byFrame, onlyTranslation: onlyTranslation);
}

/// The screen reads through a connection of "Own server" that was deleted:
/// nothing is sent until another is chosen (no other server gets the
/// pictures by itself).
class ScreenConnectionMissing extends TranslationException {
  ScreenConnectionMissing()
    : super(
        'the connection of "Own server" the screen reads through was deleted: choose another one in '
        'Settings → Screen → Recognition',
        kind: TranslationErrorKind.config,
      );
}

class ScreenPipeline {
  ScreenPipeline(this.ref);

  final Ref ref;
  PipelineWorker? _worker;

  /// The pool the worker was taken from, while it is held (released without
  /// [ref], which cannot be used while the provider is disposed).
  WorkerPool? _pool;
  var _translations = <String, String>{};

  /// What the worker was started with (its plugins and their settings) and
  /// what the remembered translations were made with (the translator, its
  /// settings, the languages): when either changes, a new worker or no
  /// remembered translations.
  String? _workerKey;
  String? _cacheKey;

  /// How many workers were started (tests).
  var workersStarted = 0;

  /// The settings of the screen now, as the worker gets them, and the keys
  /// above for them.
  Future<(AppSettings, PipelineSpec, String, String)> _config() async {
    final services = ref.read(servicesProvider);
    final app = ref.read(settingsProvider);
    if (app.screenOcrConnectionMissing) throw ScreenConnectionMissing();
    final screen = settingsForTranslators(screenSettings(app), '');
    // The worker has no use for the screen's own settings (the ball, the
    // windows, the look): they change often and must not restart it.
    final forWorker = AppSettings.fromJson(screen.toJson())..screenTool = const ScreenToolSettings();
    final spec = await PipelineSpec.resolve(
      services,
      forWorker,
      sourceLanguage: screen.sourceLanguage,
      targetLanguage: screen.targetLanguage,
    );
    final workerKey = 'screen|${spec.fingerprint}|${services.models.root.path}';
    final cacheKey = sha256
        .convert(
          utf8.encode(
            jsonEncode({
              'worker': workerKey,
              'source': screen.sourceLanguage,
              'target': screen.targetLanguage,
              'context': screen.extraContext,
            }),
          ),
        )
        .toString();
    return (screen, spec, workerKey, cacheKey);
  }

  /// The worker is made ready one call at a time: two first readings at once
  /// (frames not merged) would take it from the pool twice and hold it for
  /// ever.
  Future<void> _readyLock = Future.value();

  Future<(PipelineWorker, AppSettings, Map<String, String>)> _ready() {
    final result = _readyLock.then((_) => _readyNow());
    _readyLock = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<(PipelineWorker, AppSettings, Map<String, String>)> _readyNow() async {
    final services = ref.read(servicesProvider);
    final (settings, spec, workerKey, cacheKey) = await _config();
    if (_cacheKey != null && _cacheKey != cacheKey) {
      _log.info('screen_config_changed', {'translations_forgotten': _translations.length});
      _translations = {};
    }
    _cacheKey = cacheKey;
    final translations = _translations;
    final endpoint = services.registry.info(settings.ocr).endpointFor(spec.configs[settings.ocr]!);
    final approval = endpoint?.approvalKey(settings.ocr);
    if (approval != null &&
        !settings.approvedNetworkPlugins.contains(approval) &&
        !ref.read(screenOcrApprovalProvider).contains(approval)) {
      throw TranslationException(
        'Restart Screen Translator to approve sending screen images to its OCR service.',
        kind: TranslationErrorKind.config,
      );
    }
    final current = _worker;
    if (current != null && !current.isClosed && _workerKey == workerKey) return (current, settings, translations);
    final setup = WorkerSetup(
      spec: spec,
      modelsDir: services.models.root.path,
      runLabel: 'screen',
      homeDir: AppPaths.homeDir(),
      registry: ref.read(workerRegistryProvider),
      preload: screenParts(services.registry, settings),
      usageFile: services.paths.usageFile.path,
      historyFile: services.paths.historyFile.path,
    );
    final pool = ref.read(workerPoolProvider);
    _pool?.release();
    _pool = null;
    final worker = await pool.acquire(setup, workerKey, _log);
    _pool = pool;
    _workerKey = workerKey;
    workersStarted++;
    _worker = worker;
    return (worker, settings, translations);
  }

  EventLog get _log => ref.read(servicesProvider).appLog.child(stage: 'screen');

  /// The blocks of [image] with their text and translation.
  Future<ScreenReading> read(RgbImage image, CancelToken cancel, [bool whole = false]) async =>
      (await readMany([(image, whole)], cancel)).single;

  /// Several pictures (each with its "whole") read and translated with one
  /// request to the translator (or to a model that reads and translates at
  /// once); the readings in the same order.
  Future<List<ScreenReading>> readMany(List<(RgbImage, bool)> pictures, CancelToken cancel) async {
    if (pictures.isEmpty) return const [];
    // Keep the settings and cache of the worker chosen for this reading.
    final (worker, screen, translations) = await _ready();
    final source = screen.sourceLanguage, target = screen.targetLanguage;
    final registry = ref.read(servicesProvider).registry;
    // A model that sees pictures reads a frame by itself.
    final byModel = registry.contains(screen.ocr) && registry.readsWholePage(screen.ocr);
    final found = <List<TextBlock>>[];
    // The frame went whole to the model: a block of it is not text found.
    final byFrame = <bool>[];
    for (final (image, whole) in pictures) {
      if (byModel && whole) {
        found.add([frameBlock(image.width, image.height)]);
        byFrame.add(true);
        continue;
      }
      var blocks = screenOrder(await worker.detect('screen', image: image, sourceLanguage: source, cancel: cancel));
      final none = blocks.isEmpty && byModel;
      if (none) blocks = [frameBlock(image.width, image.height)];
      found.add(blocks);
      byFrame.add(none);
    }
    final some = [
      for (final (i, f) in found.indexed)
        if (f.isNotEmpty) i,
    ];
    final plan = readingPlan(registry, screen);
    if (plan != null && plan.together) {
      // A model by key reads and translates at once (with "translation only"
      // it writes just the translation): no translator after it.
      final only = screen.screenOcr.onlyTranslation;
      final read = some.isEmpty
          ? const <List<TextBlock>>[]
          : await worker.readPack(
              [
                for (final i in some)
                  PackJob(
                    'screen${i + 1}',
                    '',
                    i + 1,
                    pictures[i].$2 ? wholeFrameBlock(found[i]) : found[i],
                    image: pictures[i].$1,
                  ),
              ],
              sourceLanguage: source,
              targetLanguage: target,
              translate: true,
              cancel: cancel,
            );
      return _logReadings([
        for (final (i, f) in found.indexed)
          some.contains(i)
              ? togetherReading(
                  read[some.indexOf(i)],
                  byFrame[i] ? 1 : f.length,
                  byFrame: byFrame[i],
                  onlyTranslation: only,
                )
              : const ScreenReading([], found: 0),
      ]);
    }
    final texts = <List<TextBlock>>[];
    for (final (i, (image, whole)) in pictures.indexed) {
      if (found[i].isEmpty) {
        texts.add(const []);
        continue;
      }
      final read = await worker.recognize(
        'screen',
        image: image,
        blocks: found[i],
        sourceLanguage: source,
        cancel: cancel,
      );
      var t = [
        for (final b in read)
          if (comparable(b.text).isNotEmpty) b,
      ];
      if (whole) t = wholeFrameBlock(t);
      texts.add(t);
    }
    // Every line not translated before, of all the pictures, in one request.
    final todo = <TextBlock>[];
    final asked = <String>{};
    for (final t in texts) {
      for (final b in t) {
        final key = _key(b.text);
        if (!translations.containsKey(key) && asked.add(key)) todo.add(b);
      }
    }
    if (todo.isNotEmpty) {
      // The language the letters tell (Japanese read with "English" set: the
      // translator returned it as it was, and nothing was shown).
      final from = sourceByLetters(todo.map((b) => b.text).join(' '), source);
      if (from != source) _log.info('screen_source_by_letters', {'set': source, 'told': from});
      final done = await worker.translate(
        'screen',
        image: pictures[some.isEmpty ? 0 : some.first].$1,
        blocks: todo,
        sourceLanguage: from,
        targetLanguage: target,
        cancel: cancel,
      );
      for (final (i, b) in done.indexed) {
        if (b.translation.trim().isNotEmpty) translations[_key(todo[i].text)] = b.translation;
      }
    }
    return _logReadings([
      for (final (i, t) in texts.indexed) _shown(t, found[i].length, translations, byFrame: byFrame[i]),
    ]);
  }

  List<ScreenReading> _logReadings(List<ScreenReading> readings) {
    for (final r in readings) {
      _log.info('screen_reading', {
        'found': r.found,
        'read': r.blocks.length,
        'translated': r.blocks.where((b) => b.translation.isNotEmpty).length,
        'unchanged': r.unchanged,
        if (r.byFrame) 'by_frame': true,
        if (r.onlyTranslation) 'only_translation': true,
      });
    }
    return readings;
  }

  /// [texts] with the translations remembered for this reading's settings.
  ScreenReading _shown(List<TextBlock> texts, int found, Map<String, String> translations, {bool byFrame = false}) {
    var unchanged = 0;
    for (final b in texts) {
      final key = _key(b.text);
      final raw = translations[key] ?? '';
      b.translation = cleanScreenTranslation(b.text, raw);
      if (b.translation.isEmpty && sameAsSource(b.text, raw)) unchanged++;
    }
    return ScreenReading(texts, found: found, unchanged: unchanged, byFrame: byFrame);
  }

  static String _key(String text) => text.replaceAll(RegExp(r'\s+'), ' ').trim();

  /// Another translator was chosen: a new worker and no remembered
  /// translations.
  void reset() {
    dispose();
    _translations = {};
    _cacheKey = null;
  }

  /// The models stay loaded a few minutes after, as for pages.
  void dispose() {
    _pool?.release();
    _pool = null;
    _worker = null;
    _workerKey = null;
  }
}

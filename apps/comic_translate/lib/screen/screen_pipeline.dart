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
import 'package:ct_providers/ct_providers.dart'
    show defaultOcrEngineOf, offlineLevelModel, opusMtBigModels, resolveOfflineLevel;
import 'package:crypto/crypto.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../render/font_match.dart';
import '../ui/common/fonts.dart';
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

/// Permission for the screen translator's endpoint for the current session
/// (allowed "once" when the Screen Translator started or its translator was
/// changed).
final screenTranslatorApprovalProvider = Provider<Set<String>>((ref) => {});

/// [settings] as the Screen Translator works.
///
/// "As in the editor" ([ScreenProfile.editor], the default of a new profile):
/// the editor's settings as they are — content, detector, OCR with its
/// model, connection and way of reading, recognition level, preparation of
/// small text, check of lines, language of the text, translator with its
/// settings (the offline translator's level and "quicker" too). Apart from
/// the editor only what a frame of the screen cannot do otherwise: no
/// picture goes to a text translator, and a model reading the frame gets the
/// frame alone (no "whole page").
///
/// "Own settings" ([ScreenProfile.own]): screens (or comics, when it is told
/// so), the detector, level, preparation and check of lines chosen for the
/// screen (else the program's for that content), its own translator (a
/// connection of "Own server" too, an offline translator with its own level),
/// language of the text and recognition ([AppSettings.screenOcr]: its engine,
/// model and connection, and whether the model translates while it reads).
AppSettings screenSettings(AppSettings settings) {
  final tool = settings.screenTool;
  final s = AppSettings.fromJson(settings.toJson())..sendPageImage = false;
  if (tool.profile == ScreenProfile.editor) {
    if (ScreenOcrSettings.modelReaders.contains(s.ocr)) {
      s.plugins[s.ocr] = {...?s.plugins[s.ocr], 'page_pictures': false};
    }
    return s;
  }
  final ocr = settings.screenOcr;
  s
    ..contentKind = tool.content == ScreenContent.comics ? ContentKind.comics : ContentKind.screens
    ..translator = screenTranslatorId(settings)
    ..ocr = ocr.engine;
  // Chosen for the screen: the editor's own settings stay as they are.
  final comics = s.contentKind == ContentKind.comics;
  if (tool.detector case final d?) comics ? s.detector = d : s.screenDetector = d;
  if (ReadLevel.values.asNameMap()[tool.readLevel] case final level?) {
    comics ? s.readLevel = level : s.screenReadLevel = level;
  }
  if (tool.textPrep case final p?) comics ? s.textPrep = p : s.screenTextPrep = p;
  if (tool.checkLines case final c?) s.checkLines = c;
  s.plugins[ocr.engine] = {
    ...ocr.valuesOf(ocr.engine),
    if (ocr.canTogether) ...{
      'together': ocr.fromImage,
      'only_translation': ocr.onlyTranslation,
      'page_pictures': false,
    },
  };
  if (ocr.engine == ScreenOcrSettings.ownServerOcrId) s.ownServerOcrProfile = ocr.profile;
  final profile = tool.ownServerProfile;
  // A connection that is gone: the first one.
  if (profile != null) s.ownServerProfile = settings.ownServerNames.containsKey(profile) ? profile : '';
  if (tool.sourceLanguage.isNotEmpty) s.sourceLanguage = tool.sourceLanguage;
  // A translator chosen for the screen by name has its own settings over the
  // program's (the offline level and "quicker"); "as in the program" takes
  // the program's as they are (before 2026-11-28 the offline translator was
  // always "Low" and quick here, and Japanese failed with OPUS-MT).
  final own = tool.translatorValuesOf(s.translator);
  if (tool.translator != ScreenToolSettings.sameTranslator && own.isNotEmpty) {
    final storage = s.pluginStorageId(s.translator);
    s.plugins[storage] = {...?s.plugins[storage], ...own};
  }
  return s;
}

/// What reading on the screen depends on: the profile, how text is found
/// (detector, level, preparation, check of lines), the recognition and its
/// model, the translator and its settings (the offline level too), the
/// languages and the notes for the translator. When it changes, the next
/// reading shows its result anew (nothing is read by itself). The look of
/// the translations is not in it: it is drawn again at once.
String screenReadingKey(AppSettings settings) {
  final s = screenSettings(settings);
  final level = s.activeReadLevel;
  return jsonEncode({
    'profile': settings.screenTool.profile.name,
    'content': s.contentKind.name,
    'detector': s.activeDetector,
    'detector_values': s.pluginValues(s.activeDetector),
    'ocr': s.ocr,
    'ocr_values': s.pluginValues(s.ocr),
    'ocr_profile': s.ownServerOcrProfile,
    'level': level.name,
    'index_vision': s.indexVisionOcr,
    'readers': {for (final id in level.readers) id: s.pluginValues(id)},
    'text_prep': s.activeTextPrep,
    'text_prep_values': s.pluginValues(s.activeTextPrep),
    'text_prep_seconds': s.textPrepSeconds,
    'check_lines': s.checksLines,
    'line_checker': s.checksLines ? s.pluginValues(lineCheckerId) : null,
    'fix_cyrillic': s.fixCyrillicLookalikes,
    'split_glued': s.splitGluedWords,
    'translator': s.translator,
    'translator_values': s.pluginValues(s.translator),
    'connection': s.ownServerProfile,
    'source': s.sourceLanguage,
    'target': s.targetLanguage,
    'context': s.extraContext,
    'styles': promptStyleLine(s.exchange.chosenStyles),
    'use_gpu': s.useGpu,
  }, toEncodable: (o) => '$o');
}

/// The screen's own settings made from the editor's as they are now ("Copy
/// the editor's settings"): a starting point that no longer follows the
/// editor. What is found, read, prepared and checked, the OCR with its
/// model, connection and way, the language and the translator with the
/// offline level; the look, keys, frames and the rest stay the screen's.
/// No key is copied (keys stay in the protected storage, by connection).
ScreenToolSettings screenOwnFromEditor(PluginRegistry registry, AppSettings settings) {
  final s = screenSettings(
    AppSettings.fromJson(settings.toJson())..screenTool = settings.screenTool.copyWith(profile: ScreenProfile.editor),
  );
  final tool = settings.screenTool;
  final engine = ScreenOcrSettings.unfit.contains(s.ocr) ? 'default' : s.ocr;
  final byModel = ScreenOcrSettings.togetherReaders.contains(engine);
  final info = registry.contains(engine) ? registry.info(engine) : null;
  final config = info == null ? null : PluginConfig.resolve(info.settings, s.pluginValues(engine));
  bool flag(String key, bool fallback) => info?.field(key) == null ? fallback : config!.value<bool>(key);
  final ocr = ScreenOcrSettings(
    engine: engine,
    profile: engine == ScreenOcrSettings.ownServerOcrId ? s.ownServerOcrProfile : null,
    values: {
      ...?tool.ocr?.values,
      engine: {
        for (final e in (s.plugins[engine] ?? const <String, Object?>{}).entries)
          if (!ScreenOcrSettings.ownKeys.contains(e.key)) e.key: e.value,
      },
    },
    fromImage: byModel && flag('together', false),
    onlyTranslation: flag('only_translation', true),
  );
  final translator = s.translator == 'openai_compatible'
      ? '${ScreenToolSettings.ownServerPrefix}${s.ownServerProfile}'
      : s.translator;
  final offline = s.plugins['opus_mt'] ?? const <String, Object?>{};
  return tool.copyWith(
    profile: ScreenProfile.own,
    content: s.contentKind == ContentKind.comics ? ScreenContent.comics : ScreenContent.screens,
    detector: s.activeDetector,
    readLevel: s.activeReadLevel.name,
    textPrep: s.activeTextPrep,
    checkLines: s.checkLines,
    sourceLanguage: s.sourceLanguage,
    ocr: ocr,
    translator: translator,
    translatorValues: {
      ...tool.translatorValues,
      if (translator == 'opus_mt')
        'opus_mt': {
          for (final key in const ['level', 'quick', 'follow_notes'])
            if (offline.containsKey(key)) key: offline[key],
        },
    },
  );
}

/// The translator plugin the screen uses: the editor's ("as in the
/// editor"), its own choice or the program's.
String screenTranslatorId(AppSettings settings) {
  if (settings.screenTool.profile == ScreenProfile.editor) return settings.translator;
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

/// The offline translator at "Low" (OPUS-MT) translates only English ↔
/// Russian: another pair is told before anything is translated, with what
/// to do (a higher level; nothing else is chosen by itself).
class ScreenOfflinePairUnsupported extends TranslationException {
  ScreenOfflinePairUnsupported(this.source, this.target)
    : super(
        'the offline translator at "Low" (OPUS-MT) translates only English and Russian, not $source to $target: '
        'choose the level "Medium" or higher (Index-Translate) for the screen',
        kind: TranslationErrorKind.config,
      );

  final String source;
  final String target;
}

/// Sending to [host] was not allowed for the screen: nothing was sent
/// ([images]: pictures of the screen to a reading model, else text to the
/// translator).
class ScreenNotApproved extends TranslationException {
  ScreenNotApproved(this.host, {required this.images})
    : super(
        images
            ? 'sending pictures of the screen to $host is not allowed: turn the Screen Translator off and on to be asked'
            : 'sending the text of the screen to $host is not allowed: turn the Screen Translator off and on to be asked',
        kind: TranslationErrorKind.config,
      );

  final String host;
  final bool images;
}

/// Where a reading failed: reading the frame (finding, OCR, a model reading
/// it) or translating what was read.
enum ScreenStage { read, translate }

/// An error of [stage]; shown as [cause] is, with the stage told apart.
class ScreenStageException implements Exception {
  ScreenStageException(this.stage, this.cause);

  final ScreenStage stage;
  final Object cause;

  @override
  String toString() => '$cause';
}

/// [e] itself, out of a [ScreenStageException].
Object screenErrorCause(Object e) => switch (e) {
  ScreenStageException(:final cause) || ScreenPackFailed(:final cause) => screenErrorCause(cause),
  _ => e,
};

/// What the last reading used and gave (the menu's details; no text).
class ScreenReadingDetails {
  const ScreenReadingDetails({
    required this.editorProfile,
    required this.detector,
    required this.ocr,
    required this.level,
    required this.textPrep,
    required this.checkLines,
    required this.source,
    required this.translatedFrom,
    required this.translator,
    required this.translatorModel,
    this.engines = const {},
    this.found = 0,
    this.read = 0,
    this.translated = 0,
    this.remembered = 0,
    this.ms = 0,
    this.together = false,
  });

  final bool editorProfile;
  final String detector;
  final String ocr;
  final String level;
  final String textPrep;
  final bool checkLines;

  /// The language of the text as set, and as the translator was told (empty:
  /// nothing went to it).
  final String source;
  final String translatedFrom;
  final String translator;
  final String translatorModel;

  /// The OCR models that read the blocks, with how many each ("Default"
  /// chooses per block).
  final Map<String, int> engines;
  final int found;
  final int read;
  final int translated;

  /// Lines translated before, taken from memory.
  final int remembered;
  final int ms;

  /// A model read and translated in one request.
  final bool together;
}

/// The model the translator of [s] uses, as the user knows it: the offline
/// translator's level and model ("high · index-translate-9b-q4"), else the
/// model of its settings (empty: none).
String screenTranslatorModel(PluginRegistry registry, AppSettings s) {
  final id = s.translator;
  if (!registry.contains(id)) return '';
  final config = PluginConfig.resolve(registry.info(id).settings, s.pluginValues(id));
  if (id == 'opus_mt') {
    final chosen = config.value<String>('level');
    final level = resolveOfflineLevel(chosen);
    final model = offlineLevelModel(level)?.id ?? 'opus-mt-tc-big${config.value<bool>('quick') ? ' · quick' : ''}';
    return '${chosen == 'auto' ? 'auto → ' : ''}$level · $model';
  }
  return registry.info(id).field('model') == null ? '' : config.value<String>('model').trim();
}

/// The language the translator is told for [blocks] (all of one reading, so
/// a line remembered or not changes nothing) read with [source] set.
///
/// [asEditor] ("as in the editor"): as the editor tells it — "Auto" resolved
/// by the scripts the OCR found (`resolveAutoSourceLanguage`, "Auto" when
/// they do not tell), a language set as it is. Else the screen's own way:
/// the same, and then the letters ([sourceByLetters]) when the scripts do
/// not tell or the letters plainly are of another writing than the language
/// set (Japanese read with "English" set came back untranslated).
String translationSource(List<TextBlock> blocks, String source, {bool asEditor = false}) {
  final resolved = resolveAutoSourceLanguage(blocks, source);
  if (asEditor || resolved != source) return resolved;
  return sourceByLetters(blocks.map((b) => b.text).join(' '), source);
}

class ScreenPipeline {
  ScreenPipeline(this.ref);

  final Ref ref;
  PipelineWorker? _worker;

  var _translations = <String, String>{};

  /// At most this many remembered translations (the oldest used go first):
  /// a long session of watching does not grow without end.
  static const maxRemembered = 4000;

  /// What the worker was started with (its plugins and their settings) and
  /// what the remembered translations were made with (the translator, its
  /// settings, the languages): when either changes, a new worker or no
  /// remembered translations.
  String? _cacheKey;

  /// How many workers were started (tests).
  var workersStarted = 0;

  /// How many translations are remembered now (tests).
  int get rememberedCount => _translations.length;

  /// What the last reading used and gave.
  ScreenReadingDetails? lastDetails;

  /// The settings of the screen now, as the worker gets them, and the keys
  /// above for them.
  Future<(AppSettings, PipelineSpec, String, String)> _config() async {
    final services = ref.read(servicesProvider);
    final app = ref.read(settingsProvider);
    final screen = settingsForTranslators(screenSettings(app), '');
    if (screen.screenTool.profile == ScreenProfile.own && app.screenOcrConnectionMissing) {
      throw ScreenConnectionMissing();
    }
    // The worker has no use for the screen's own settings (the ball, the
    // windows, the look): they change often and must not restart it.
    final forWorker = AppSettings.fromJson(screen.toJson())..screenTool = const ScreenToolSettings();
    final spec = screenTokenCap(
      services.registry,
      await PipelineSpec.resolve(
        services,
        forWorker,
        sourceLanguage: screen.sourceLanguage,
        targetLanguage: screen.targetLanguage,
      ),
      app.screenTool.maxTokens,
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

  Future<(PipelineWorker, AppSettings, Map<String, String>, WorkerPool)> _ready(CancelToken cancel) {
    final result = _readyLock.then((_) => _readyNow(cancel));
    _readyLock = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<(PipelineWorker, AppSettings, Map<String, String>, WorkerPool)> _readyNow(CancelToken cancel) async {
    final services = ref.read(servicesProvider);
    // The pool and the registry before anything is waited for: [ref] cannot
    // be used once the provider is disposed. The pool the worker comes from
    // is taken for each reading and given back after it, so "Translate all"
    // of the editor is never stopped for the screen (2026-11-28); kept loaded
    // between readings while the screen is on ([WorkerPool.keep]).
    final pool = ref.read(workerPoolProvider);
    final registry = ref.read(workerRegistryProvider);
    final (settings, spec, workerKey, cacheKey) = await _config();
    if (_cacheKey != null && _cacheKey != cacheKey) {
      _log.info('screen_config_changed', {'translations_forgotten': _translations.length});
      _translations = {};
    }
    _cacheKey = cacheKey;
    final translations = _translations;
    _checkApproved(services.registry, settings, spec);
    final setup = WorkerSetup(
      spec: spec,
      modelsDir: services.models.root.path,
      runLabel: 'screen',
      homeDir: AppPaths.homeDir(),
      registry: registry,
      preload: screenParts(services.registry, settings),
      usageFile: services.paths.usageFile.path,
      historyFile: services.paths.historyFile.path,
    );
    // Waiting for the worker (taken by the editor, or by other settings of
    // the screen): the frames tell it until it is free.
    var waited = false;
    final PipelineWorker worker;
    try {
      worker = await pool.acquire(
        setup,
        workerKey,
        _log,
        cancel: cancel,
        onWait: (editor) {
          waited = true;
          _waits++;
          onWait?.call(editor ? ScreenWait.editor : ScreenWait.worker);
        },
      );
    } finally {
      if (waited && --_waits == 0) onWait?.call(null);
    }
    if (!identical(worker, _worker)) {
      workersStarted++;
      _worker = worker;
    }
    return (worker, settings, translations, pool);
  }

  /// Before anything is sent: pictures of the screen go only to a reading
  /// model allowed "always" or for this session of the screen, and text only
  /// to a translator allowed so (the address is the one of the settings now:
  /// a connection switched, deleted or followed from the editor included).
  void _checkApproved(PluginRegistry registry, AppSettings settings, PipelineSpec spec) {
    bool allowed(String key, Set<String> session) =>
        settings.approvedNetworkPlugins.contains(key) || session.contains(key);
    if (registry.contains(settings.ocr)) {
      final endpoint = registry.info(settings.ocr).endpointFor(spec.configs[settings.ocr]!);
      final key = endpoint?.approvalKey(settings.ocr);
      if (key != null && !allowed(key, ref.read(screenOcrApprovalProvider))) {
        throw ScreenNotApproved(endpoint!.host, images: true);
      }
    }
    final translator = spec.translatorId;
    if (readingPlan(registry, settings)?.together == true || !registry.contains(translator)) return;
    final endpoint = registry.info(translator).endpointFor(spec.configs[translator]!);
    final key = endpoint?.approvalKey(translator);
    if (key != null && !allowed(key, ref.read(screenTranslatorApprovalProvider))) {
      throw ScreenNotApproved(endpoint!.host, images: false);
    }
  }

  EventLog get _log => ref.read(servicesProvider).appLog.child(stage: 'screen');

  /// [run], its error marked with [stage] (a stop stays as it is).
  static Future<T> _stage<T>(ScreenStage stage, Future<T> Function() run) async {
    try {
      return await run();
    } on CancelledException {
      rethrow;
    } catch (e) {
      throw ScreenStageException(stage, e);
    }
  }

  /// The blocks of [image] with their text and translation.
  Future<ScreenReading> read(RgbImage image, CancelToken cancel, [bool whole = false]) async =>
      (await readMany([(image, whole)], cancel)).single;

  /// Several pictures (each with its "whole") read and translated with one
  /// request to the translator (or to a model that reads and translates at
  /// once); the readings in the same order.
  ///
  /// "As in the editor" the blocks come in the editor's order (its detection
  /// sorts right to left for Japanese; "Auto" is sorted again by the language
  /// the text turned out to be, as a page is); the screen's own settings
  /// also take tall narrow blocks for columns of vertical text.
  ///
  /// [each]: the stop of each picture's frame. A frame closed while the
  /// reading waits for the worker or goes on is left out from then on (its
  /// picture goes to no OCR and no translator, its job in the worker stops);
  /// the others go on. [cancel] stops all of it (every frame closed).
  Future<List<ScreenReading>> readMany(
    List<(RgbImage, bool)> pictures,
    CancelToken cancel, {
    List<CancelToken>? each,
  }) async {
    if (pictures.isEmpty) return const [];
    final stops = each ?? [for (final _ in pictures) cancel];
    final sw = Stopwatch()..start();
    // Keep the settings and cache of the worker chosen for this reading; the
    // worker is given back after it.
    // The pool comes with the worker (it was read from a field after this
    // wait, which [reset] emptied when the screen's settings changed meanwhile:
    // a null check failed); the worker goes back to the pool it came from.
    final (worker, screen, translations, pool) = await _ready(cancel);
    try {
      cancel.throwIfCancelled();
      final readings = await _readWith(worker, screen, translations, pictures, cancel, stops, sw);
      // "Match the original's font": each piece's text drawn in the fonts of
      // the chosen set and laid over its lettering on the frame; the most
      // like it draws its translation ([matchFonts]).
      if (screen.screenTool.autoFont) {
        final fonts = fontsOfSet(screen, screen.screenTool.fontSet, ref.read(addedFontsProvider));
        for (final (i, r) in readings.indexed) {
          for (final b in r.blocks) {
            cancel.throwIfCancelled();
            final m = await closestFontOf(pictures[i].$1, b, fonts);
            if (m != null) b.style = (b.style ?? const BlockStyle()).copyWith(fontFamily: m.family);
          }
        }
      }
      return readings;
    } finally {
      pool.release(worker);
    }
  }

  /// Readings wait for the worker (why), or no longer (null): the screen
  /// tells it on the frames being read.
  void Function(ScreenWait? wait)? onWait;
  var _waits = 0;

  Future<List<ScreenReading>> _readWith(
    PipelineWorker worker,
    AppSettings screen,
    Map<String, String> translations,
    List<(RgbImage, bool)> pictures,
    CancelToken cancel,
    List<CancelToken> stops,
    Stopwatch sw,
  ) async {
    final source = screen.sourceLanguage, target = screen.targetLanguage;
    // The frame of picture [i] was closed: nothing more is done for it.
    bool gone(int i) => stops[i].isCancelled;
    // [run] for picture [i] alone: a stop of its frame is not the others'.
    Future<T?> forFrame<T>(int i, Future<T> Function(CancelToken stop) run) async {
      if (gone(i)) return null;
      try {
        return await run(stops[i]);
      } on CancelledException {
        if (cancel.isCancelled || !gone(i)) rethrow;
        return null;
      }
    }

    final registry = ref.read(servicesProvider).registry;
    final editor = screen.screenTool.profile == ScreenProfile.editor;
    // A model that sees pictures reads a frame by itself.
    final byModel = registry.contains(screen.ocr) && registry.readsWholePage(screen.ocr);
    final found = <List<TextBlock>>[];
    // The frame went whole to the model: a block of it is not text found.
    final byFrame = <bool>[];
    // Frames of several whose picture could not be read (the others go on).
    final failedAt = <int, Object>{};
    for (final (i, (image, whole)) in pictures.indexed) {
      if (gone(i)) {
        found.add(const []);
        byFrame.add(false);
        continue;
      }
      if (byModel && whole) {
        found.add([frameBlock(image.width, image.height)]);
        byFrame.add(true);
        continue;
      }
      final List<TextBlock>? detected;
      try {
        detected = await forFrame(
          i,
          (stop) => _stage(
            ScreenStage.read,
            () => worker.detect('screen', image: image, sourceLanguage: source, cancel: stop),
          ),
        );
      } on ScreenStageException catch (e) {
        // One frame of several: the others go on.
        if (pictures.length < 2) rethrow;
        failedAt[found.length] = e;
        found.add(const []);
        byFrame.add(false);
        continue;
      }
      if (detected == null) {
        found.add(const []);
        byFrame.add(false);
        continue;
      }
      var blocks = editor ? detected : screenOrder(detected);
      final none = blocks.isEmpty && byModel;
      if (none) blocks = [frameBlock(image.width, image.height)];
      found.add(blocks);
      byFrame.add(none);
    }
    final some = [
      for (final (i, f) in found.indexed)
        if (f.isNotEmpty && !gone(i)) i,
    ];
    final plan = readingPlan(registry, screen);
    if (plan != null && plan.together) {
      // A model by key reads and translates at once (with "translation only"
      // it writes just the translation): no translator after it.
      final info = registry.info(screen.ocr);
      final only =
          info.field('only_translation') != null &&
          PluginConfig.resolve(info.settings, screen.pluginValues(screen.ocr)).value<bool>('only_translation');
      final read = some.isEmpty
          ? const <List<TextBlock>>[]
          : await _stage(
              ScreenStage.read,
              () => worker.readPack(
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
              ),
            );
      final readings = [
        for (final (i, f) in found.indexed)
          some.contains(i)
              ? togetherReading(
                  read[some.indexOf(i)],
                  byFrame[i] ? 1 : f.length,
                  byFrame: byFrame[i],
                  onlyTranslation: only,
                )
              : ScreenReading(const [], found: 0, error: failedAt[i]),
      ];
      _details(screen, registry, readings, sw, together: true);
      return _logReadings(readings);
    }
    final texts = <List<TextBlock>>[];
    final engines = <String, int>{};
    for (final (i, (image, whole)) in pictures.indexed) {
      if (found[i].isEmpty || gone(i)) {
        texts.add(const []);
        continue;
      }
      final List<TextBlock>? read;
      try {
        read = await forFrame(
          i,
          (stop) => _stage(
            ScreenStage.read,
            () => worker.recognize('screen', image: image, blocks: found[i], sourceLanguage: source, cancel: stop),
          ),
        );
      } on ScreenStageException catch (e) {
        if (pictures.length < 2) rethrow;
        failedAt[i] = e;
        texts.add(const []);
        continue;
      }
      if (read == null) {
        texts.add(const []);
        continue;
      }
      // "Auto": read right to left when the text turned out to be Japanese
      // (as `PagePipeline.prepare` orders a page).
      final ordered = editor
          ? sortBlocks(read, rightToLeft: resolveAutoSourceLanguage(read, source) == 'Japanese')
          : read;
      var t = [
        for (final b in ordered)
          if (comparable(b.text).isNotEmpty) b,
      ];
      if (screen.ocr == 'default') {
        for (final b in t) {
          final e = defaultOcrEngineOf(b, source, image.width, image.height);
          engines[e] = (engines[e] ?? 0) + 1;
        }
      }
      if (whole) t = wholeFrameBlock(t);
      texts.add(t);
    }
    // The language the translator is told: of all the lines of this reading.
    // A frame closed meanwhile: its lines go to no translator.
    final all = [
      for (final (i, t) in texts.indexed)
        if (!gone(i)) ...t,
    ];
    final from = translationSource(all, source, asEditor: editor);
    if (all.isNotEmpty && from != source) _log.info('screen_source_by_letters', {'set': source, 'told': from});
    // Every line not translated before, of all the pictures, in one request.
    final todo = <TextBlock>[];
    final asked = <String>{};
    for (final b in all) {
      final key = _key(from, b.text);
      if (!translations.containsKey(key) && asked.add(key)) todo.add(b);
    }
    if (todo.isNotEmpty) {
      _checkOfflinePair(registry, screen, from, target);
      final done = await _stage(
        ScreenStage.translate,
        () => worker.translate(
          'screen',
          image:
              pictures[[
                        for (var i = 0; i < pictures.length; i++)
                          if (!gone(i)) i,
                      ].firstOrNull ??
                      0]
                  .$1,
          blocks: todo,
          sourceLanguage: from,
          targetLanguage: target,
          cancel: cancel,
        ),
      );
      for (final (i, b) in done.indexed) {
        if (b.translation.trim().isNotEmpty) remember(translations, _key(from, todo[i].text), b.translation);
      }
    }
    final readings = [
      for (final (i, t) in texts.indexed)
        if (gone(i))
          const ScreenReading([], found: 0)
        else if (failedAt[i] case final error?)
          ScreenReading(const [], found: 0, error: error)
        else
          _shown(t, found[i].length, translations, from, byFrame: byFrame[i]),
    ];
    _details(
      screen,
      registry,
      readings,
      sw,
      engines: engines,
      translatedFrom: todo.isEmpty && all.isEmpty ? '' : from,
      remembered: all.length - todo.length,
    );
    return _logReadings(readings);
  }

  /// The offline translator at "Low" asked for a pair OPUS-MT has no model
  /// of: told at once (nothing is loaded or downloaded for it).
  void _checkOfflinePair(PluginRegistry registry, AppSettings s, String from, String target) {
    if (s.translator != 'opus_mt' || !registry.contains('opus_mt')) return;
    final config = PluginConfig.resolve(registry.info('opus_mt').settings, s.pluginValues('opus_mt'));
    if (resolveOfflineLevel(config.value<String>('level')) != 'low') return;
    final pair = opusMtBigModels[from];
    if (pair == null || pair.$2 != target) throw ScreenOfflinePairUnsupported(from, target);
  }

  void _details(
    AppSettings s,
    PluginRegistry registry,
    List<ScreenReading> readings,
    Stopwatch sw, {
    bool together = false,
    Map<String, int> engines = const {},
    String translatedFrom = '',
    int remembered = 0,
  }) {
    final details = lastDetails = ScreenReadingDetails(
      editorProfile: s.screenTool.profile == ScreenProfile.editor,
      detector: s.activeDetector,
      ocr: s.ocr,
      level: s.activeReadLevel.name,
      textPrep: registry.readsWholePage(s.ocr) ? '' : s.activeTextPrep,
      checkLines: s.checksLines && !registry.readsWholePage(s.ocr),
      source: s.sourceLanguage,
      translatedFrom: together ? '' : translatedFrom,
      translator: together ? s.ocr : s.translator,
      translatorModel: together ? '${s.pluginValues(s.ocr)['model'] ?? ''}'.trim() : screenTranslatorModel(registry, s),
      engines: engines,
      found: readings.fold(0, (a, r) => a + r.found),
      read: readings.fold(0, (a, r) => a + r.blocks.length),
      translated: readings.fold(0, (a, r) => a + r.blocks.where((b) => b.translation.isNotEmpty).length),
      remembered: remembered,
      ms: sw.elapsedMilliseconds,
      together: together,
    );
    // Names, models and counts only: no text, no picture.
    _log.info('screen_reading_details', {
      'profile': details.editorProfile ? 'editor' : 'own',
      'detector': details.detector,
      'ocr': details.ocr,
      'level': details.level,
      'text_prep': details.textPrep,
      'check_lines': details.checkLines,
      'source': details.source,
      'translated_from': details.translatedFrom,
      'translator': details.translator,
      'translator_model': details.translatorModel,
      if (engines.isNotEmpty) 'engines': engines,
      'remembered': remembered,
      'ms': details.ms,
    });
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
  ScreenReading _shown(
    List<TextBlock> texts,
    int found,
    Map<String, String> translations,
    String from, {
    bool byFrame = false,
  }) {
    var unchanged = 0;
    for (final b in texts) {
      final key = _key(from, b.text);
      final raw = translations[key] ?? '';
      // Used again: the last to be forgotten.
      if (raw.isNotEmpty) remember(translations, key, raw);
      b.translation = cleanScreenTranslation(b.text, raw);
      if (b.translation.isEmpty && sameAsSource(b.text, raw)) unchanged++;
    }
    return ScreenReading(texts, found: found, unchanged: unchanged, byFrame: byFrame);
  }

  /// [text] as remembered: with the language the translator was told (the
  /// same letters told another language are another request).
  static String _key(String from, String text) => '$from\n${text.replaceAll(RegExp(r'\s+'), ' ').trim()}';

  /// [value] remembered for [key] as the newest; the oldest go past [max].
  static void remember(Map<String, String> translations, String key, String value, {int max = maxRemembered}) {
    translations
      ..remove(key)
      ..[key] = value;
    while (translations.length > max) {
      translations.remove(translations.keys.first);
    }
  }

  /// Another translator was chosen: a new worker and no remembered
  /// translations.
  void reset() {
    dispose();
    _translations = {};
    _cacheKey = null;
  }

  /// The models stay loaded the idle time after, as for pages.
  void dispose() {
    _worker = null;
  }
}

/// [spec] with the answers of its models by key held to [cap] tokens
/// ([ScreenToolSettings.maxTokens]; 0: as they are): a plugin's own lower
/// limit stays. Part of the worker's key: a new cap starts a new worker.
PipelineSpec screenTokenCap(PluginRegistry registry, PipelineSpec spec, int cap) {
  if (cap <= 0) return spec;
  final configs = {
    for (final MapEntry(key: id, value: config) in spec.configs.entries)
      id: switch (config.values['max_tokens']) {
        final int now when now > cap && registry.contains(id) && registry.info(id).field('max_tokens') != null =>
          PluginConfig(values: {...config.values, 'max_tokens': cap}, secrets: config.secrets),
        _ => config,
      },
  };
  return PipelineSpec(
    settings: spec.settings,
    sourceLanguage: spec.sourceLanguage,
    targetLanguage: spec.targetLanguage,
    translatorId: spec.translatorId,
    useGpu: spec.useGpu,
    configs: configs,
  );
}

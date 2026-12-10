/// PaddleOCR (PP-OCRv5/v6 ONNX) — the default local OCR. Port of
/// `modules/ocr/ppocr/engine.py` and the language routing of
/// `modules/ocr/factory.py`.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ct_core/ct_core.dart';
import 'package:ct_onnx/ct_onnx.dart';

import 'script_id.dart';

const ppocrInfo = PluginInfo(
  id: 'ppocr',
  displayName: 'PaddleOCR',
  description: 'Recognizes text on your computer with PP-OCR models (one small model per script).',
  kind: PluginKind.ocr,
  privacy: Privacy.local,
  platforms: {PlatformId.windows, PlatformId.android, PlatformId.linux, PlatformId.macos},
  models: ['ppocr-v5-rec-en'],
  modelsForLanguage: ppocrModelsFor,
  readsLanguage: ppocrReads,
);

final ppocrFactory = PluginFactory<OcrEngine>(ppocrInfo, (config, env) async {
  return PpocrEngine(env.models, device: env.useGpu ? OrtDevice.directml : OrtDevice.cpu, log: env.log);
});

const ppocrV6SmallInfo = PluginInfo(
  id: secondReaderId,
  displayName: 'PP-OCRv6 small (second English reader)',
  description: 'Reads English blocks a second time for the recognition level "Medium" and higher.',
  kind: PluginKind.reader,
  privacy: Privacy.local,
  platforms: {PlatformId.windows, PlatformId.android, PlatformId.linux, PlatformId.macos},
  models: ['ppocr-v6-rec-small'],
);

final ppocrV6SmallFactory = PluginFactory<OcrEngine>(ppocrV6SmallInfo, (config, env) async {
  return PpocrV6SmallReader(
    PpocrEngine(env.models, device: env.useGpu ? OrtDevice.directml : OrtDevice.cpu, log: env.log),
  );
});

/// PP-OCRv6 small (the model of Chinese and Japanese) reading English: it
/// reads games and dense text better than PP-OCRv5 and tiny comic letters
/// worse, so the two together beat either (see `read_level.dart`).
class PpocrV6SmallReader implements OcrEngine {
  PpocrV6SmallReader(this._ppocr);

  final PpocrEngine _ppocr;

  @override
  PluginInfo get info => ppocrV6SmallInfo;

  @override
  Future<void> recognize(
    RgbImage image,
    List<TextBlock> blocks, {
    required String sourceLanguage,
    required PluginContext context,
  }) async {
    applySourceLanguage(blocks, sourceLanguage);
    await _ppocr.read(image, blocks, 'ch', context);
  }

  @override
  Future<void> dispose() => _ppocr.dispose();
}

/// Recognizer model per PP-OCR language (`LANG_TO_REC_MODEL`).
const ppocrRecModels = <String, (ModelSpec, String, String)>{
  'en': (ModelCatalog.ppocrRecEn, 'en_PP-OCRv5_rec_mobile_infer.onnx', 'ppocrv5_en_dict.txt'),
  'latin': (ModelCatalog.ppocrRecLatin, 'latin_PP-OCRv5_rec_mobile_infer.onnx', 'ppocrv5_latin_dict.txt'),
  'ru': (ModelCatalog.ppocrRecEslav, 'eslav_PP-OCRv5_rec_mobile_infer.onnx', 'ppocrv5_eslav_dict.txt'),
  'cyrillic': (ModelCatalog.ppocrRecCyrillic, 'cyrillic_PP-OCRv5_mobile_rec.onnx', 'cyrillic_PP-OCRv5_mobile_rec.yml'),
  'ko': (ModelCatalog.ppocrRecKorean, 'korean_PP-OCRv5_rec_mobile_infer.onnx', 'ppocrv5_korean_dict.txt'),
  'ch': (ModelCatalog.ppocrRecChinese, 'PP-OCRv6_small_rec.onnx', 'PP-OCRv6_small_rec.txt'),
  'ja': (ModelCatalog.ppocrRecChinese, 'PP-OCRv6_small_rec.onnx', 'PP-OCRv6_small_rec.txt'),
};

/// PP-OCR language for a source language (`OCRFactory._create_new_engine`).
/// "Auto" has none: its blocks are routed by script ([ppocrLanguageForBucket]).
///
/// Languages added in this project go to the model PaddleOCR names for them
/// (PP-OCRv5 multilingual table), when its letters hold the language's: the
/// East Slavic one ("ru") for Ukrainian; the Cyrillic one for Bulgarian
/// ("ѝ"), Serbian ("ђ љ њ ћ џ"), Kazakh ("ә ғ қ ң ө ұ ү һ") and Mongolian
/// ("ө ү"), letters the East Slavic one lacks; the Latin one for the
/// Latin-script languages whose letters its dictionary has. Not read here:
/// Romanian and Vietnamese (the Latin dictionary lacks "ă ș ț" and most
/// Vietnamese letters) and the scripts without a model in the program
/// (Arabic, Devanagari, Thai, Greek, Hebrew).
String ppocrLanguageFor(String sourceLanguage) => switch (sourceLanguage) {
  'English' => 'en',
  'Korean' => 'ko',
  'Chinese' => 'ch',
  'Russian' || 'Ukrainian' => 'ru',
  'Bulgarian' || 'Serbian' || 'Kazakh' || 'Mongolian' => 'cyrillic',
  'Japanese' => 'ja',
  'French' || 'Spanish' || 'Italian' || 'German' || 'Dutch' => 'latin',
  'Portuguese' || 'Polish' || 'Czech' || 'Croatian' || 'Hungarian' || 'Turkish' => 'latin',
  'Swedish' || 'Danish' || 'Norwegian' || 'Finnish' || 'Indonesian' || 'Malay' || 'Filipino' || 'Uzbek' => 'latin',
  _ => throw UnsupportedError('No OCR model for source language "$sourceLanguage".'),
};

/// Whether PaddleOCR reads [sourceLanguage] ("Auto" goes by script).
bool ppocrReads(String sourceLanguage) {
  if (sourceLanguage == Languages.auto) return true;
  try {
    ppocrLanguageFor(sourceLanguage);
    return true;
  } on UnsupportedError {
    return false;
  }
}

/// The letters of a recognizer, one per line: a dictionary file as it is,
/// or the `character_dict` of a PaddleX `inference.yml` ([name] ends with
/// `.yml`).
String ppocrDictionary(String name, String text) => name.endsWith('.yml') ? paddleCharacterDict(text).join('\n') : text;

/// The `character_dict` list of a PaddleX `inference.yml`, in order. PaddleX
/// writes its items plain or in single quotes (`'#'`, `''''` for `'`); any
/// other form is refused rather than misread.
List<String> paddleCharacterDict(String yml) {
  final lines = const LineSplitter().convert(yml);
  final start = lines.indexWhere((l) => l.trim() == 'character_dict:');
  if (start < 0) throw const FormatException('the model\'s .yml has no character_dict');
  final item = RegExp(r'^(\s*)- (.*)$');
  String? indent;
  final out = <String>[];
  for (final line in lines.skip(start + 1)) {
    final m = item.firstMatch(line);
    if (m == null || (indent != null && m[1] != indent)) break;
    indent ??= m[1];
    final v = m[2]!;
    if (v.startsWith("'")) {
      if (v.length < 3 || !v.endsWith("'")) throw FormatException('character_dict: $v');
      out.add(v.substring(1, v.length - 1).replaceAll("''", "'"));
    } else if (v.startsWith('"') || v.startsWith('[') || v.startsWith('{') || v.isEmpty) {
      throw FormatException('character_dict: $v');
    } else {
      out.add(v);
    }
  }
  if (out.isEmpty) throw const FormatException('the character_dict of the model\'s .yml is empty');
  return out;
}

/// Bulgarian "ѝ" ("her") as the models read it: "й" (PaddleOCR's Cyrillic
/// model has "ѝ" among its letters, yet gave it under 1 % on test lines).
/// No Bulgarian word is a lone "й", and "ѝ" is always one on its own: a lone
/// "й" becomes "ѝ" ("Й" becomes "Ѝ").
String bulgarianStandaloneI(String text) => text.replaceAllMapped(
  RegExp(r'(?<![\p{L}\p{M}\p{N}])[йЙ](?![\p{L}\p{M}\p{N}])', unicode: true),
  (m) => m[0] == 'й' ? 'ѝ' : 'Ѝ',
);

/// PP-OCR language for an "Auto" OCR bucket (`script_factories`).
String ppocrLanguageForBucket(String bucket) => switch (bucket) {
  'latin' => 'latin',
  'cyrillic' => 'ru',
  'japanese' => 'ja',
  'korean' => 'ko',
  _ => 'ch',
};

/// The recognizer model for [sourceLanguage]; for "Auto", the script model
/// and a recognizer for every script.
List<String> ppocrModelsFor(String sourceLanguage) {
  if (sourceLanguage == Languages.auto) {
    return {
      scriptModelId,
      for (final bucket in scriptOcrBuckets.values) ppocrRecModels[ppocrLanguageForBucket(bucket)]!.$1.id,
    }.toList();
  }
  return [ppocrRecModels[ppocrLanguageFor(sourceLanguage)]!.$1.id];
}

/// The readers of one script each that "Auto" chooses from, page by page
/// (PaddleOCR's of every script, manga-ocr for Japanese): a run loads the
/// one of the script found, not all (the memory estimate counts one).
final Set<String> autoScriptReaderIds = {
  for (final bucket in scriptOcrBuckets.values) ppocrRecModels[ppocrLanguageForBucket(bucket)]!.$1.id,
  'manga-ocr-mobile',
};

/// Sets every block's source language code, as the original OCR processor
/// does before recognition.
void applySourceLanguage(List<TextBlock> blocks, String sourceLanguage) {
  final code = Languages.byName(sourceLanguage)?.code ?? 'en';
  for (final b in blocks) {
    b.sourceLang = code;
  }
}

class PpocrEngine implements OcrEngine, CjkOcrRetry {
  PpocrEngine(this._models, {this.device = OrtDevice.cpu, this.log});

  final ModelManager _models;
  final OrtDevice device;
  final EventLog? log;
  final _recognizers = <String, PpocrRecognizer>{};
  final _confidence = Expando<double>();

  /// Script model for the "Auto" source language.
  late final scripts = ScriptIdentifier(_models, log: log);

  @override
  PluginInfo get info => ppocrInfo;

  /// Loads (once) the recognizer for a PP-OCR language.
  Future<PpocrRecognizer> recognizer(String lang) async {
    final existing = _recognizers[lang];
    if (existing != null) return existing;
    final (spec, model, dict) = ppocrRecModels[lang]!;
    final modelPath = await _models.ensureFile(spec, model);
    final dictPath = await _models.ensureFile(spec, dict);
    final r = PpocrRecognizer.open(
      modelPath,
      ppocrDictionary(dict, File(dictPath).readAsStringSync()),
      lang: lang,
      device: device,
    );
    log?.info('ocr_session', {
      'engine': 'ppocr',
      'lang': lang,
      'model': spec.id,
      'device': r.device.name,
      if (r.fallbackReason != null) 'fallback': r.fallbackReason,
    });
    return _recognizers[lang] = r;
  }

  @override
  Future<void> recognize(
    RgbImage image,
    List<TextBlock> blocks, {
    required String sourceLanguage,
    required PluginContext context,
  }) async {
    if (sourceLanguage == Languages.auto) {
      return recognizeAuto(
        scripts,
        image,
        blocks,
        context,
        (bucket, group) => read(image, group, ppocrLanguageForBucket(bucket), context),
      );
    }
    applySourceLanguage(blocks, sourceLanguage);
    await read(image, blocks, ppocrLanguageFor(sourceLanguage), context);
    if (sourceLanguage == 'Bulgarian') {
      for (final b in blocks) {
        b
          ..texts = [for (final t in b.texts) bulgarianStandaloneI(t)]
          ..text = bulgarianStandaloneI(b.text);
      }
    }
  }

  Future<void> read(RgbImage image, List<TextBlock> blocks, String lang, PluginContext context) async {
    if (blocks.isEmpty) return;
    final rec = await recognizer(lang);
    await context.cancel.checkpoint();
    final confidence = rec.recognizeBlocks(image, blocks);
    for (final (i, block) in blocks.indexed) {
      _confidence[block] = confidence[i];
    }
    context.log.info('ocr_model_used', {'model': ppocrRecModels[lang]!.$1.id, 'blocks': blocks.length});
  }

  void forgetConfidence(List<TextBlock> blocks) {
    for (final block in blocks) {
      _confidence[block] = null;
    }
  }

  @override
  Future<Set<TextBlock>> retryCjk(
    RgbImage image,
    List<TextBlock> blocks,
    String sourceLanguage,
    PluginContext context,
  ) async {
    final doubtful = <TextBlock>{};
    final lang = ppocrLanguageFor(sourceLanguage);
    final code = Languages.byName(sourceLanguage)!.code;
    for (final contrast in const [false, true]) {
      // No PP-OCR confidence on a Japanese block means it came from manga-ocr.
      // Read that crop as-is with PP-OCR, and vary the contrast on PP-OCR retries.
      final todo = [
        for (final b in blocks)
          if ((_confidence[b] != null) == contrast &&
              ((_confidence[b] ?? 0) < _cjkConfidence || looksLikeJunk(b.text, code)))
            b,
      ];
      if (todo.isEmpty) continue;
      final rec = await recognizer(lang);
      await context.cancel.checkpoint();
      final copies = [for (final b in todo) b.copy()];
      final scores = rec.recognizeBlocks(image, copies, contrast: contrast);
      context.log.info('ocr_model_used', {'model': ppocrRecModels[lang]!.$1.id, 'blocks': todo.length});
      for (final (i, b) in todo.indexed) {
        final candidate = copies[i];
        final score = scores[i];
        final original = _confidence[b];
        final empty = b.text.trim().isEmpty;
        final agrees = _cjkContent(b.text) == _cjkContent(candidate.text);
        final usable = candidate.text.trim().isNotEmpty && !looksLikeJunk(candidate.text, code);
        // Confidence is comparable across two readings by the same model.
        // Keep a nonempty manga-ocr result when the two engines disagree.
        if (usable &&
            (empty
                ? score >= _cjkConfidence
                : original != null &&
                      score >= _cjkConfidence &&
                      score - original >= 0.03 &&
                      candidate.texts.length >= b.texts.length)) {
          b
            ..text = candidate.text
            ..texts = candidate.texts
            ..skippedSmallTexts = candidate.skippedSmallTexts;
        }
        if (!usable || (!empty && !agrees) || score < _cjkConfidence) doubtful.add(b);
      }
    }
    return doubtful;
  }

  @override
  Future<void> dispose() async {
    for (final r in _recognizers.values) {
      r.dispose();
    }
    _recognizers.clear();
    scripts.dispose();
  }
}

// Provisional threshold for the minimum confidence among a block's lines.
const _cjkConfidence = 0.9;
final _cjkSpacingAndPunctuation = RegExp(r'[^\p{L}\p{M}\p{N}]', unicode: true);
String _cjkContent(String text) => text.replaceAll(_cjkSpacingAndPunctuation, '');

/// Grayscale with stretched contrast for a second reading of a difficult crop.
RgbImage _contrastCrop(RgbImage crop) {
  final data = Uint8List(crop.data.length);
  var lo = 255, hi = 0;
  for (var i = 0; i < data.length; i += 3) {
    final gray = (77 * crop.data[i] + 150 * crop.data[i + 1] + 29 * crop.data[i + 2]) >> 8;
    data[i] = gray;
    lo = math.min(lo, gray);
    hi = math.max(hi, gray);
  }
  // Avoid amplifying the noise of an essentially flat crop.
  if (hi - lo < 16) return crop;
  for (var i = 0; i < data.length; i += 3) {
    final value = ((data[i] - lo) * 255) ~/ (hi - lo);
    data[i] = data[i + 1] = data[i + 2] = value;
  }
  return RgbImage(crop.width, crop.height, data);
}

/// One PP-OCR recognition model with its dictionary.
class PpocrRecognizer {
  PpocrRecognizer._(this._session, this.decoder);

  factory PpocrRecognizer.open(
    String modelPath,
    String dictionary, {
    required String lang,
    OrtDevice device = OrtDevice.cpu,
  }) {
    final threads = switch (lang) {
      'latin' => 3,
      'ko' => 6,
      _ => 4,
    };
    final session = OrtSession.open(
      modelPath,
      device: device,
      config: OrtSessionConfig(
        intraOpThreads: threads,
        interOpThreads: 1,
        sequential: true,
        optimizationLevel: 99,
        cpuArena: true,
        memPattern: true,
      ),
    );
    return PpocrRecognizer._(session, CtcDecoder.fromDictionary(dictionary));
  }

  final OrtSession _session;
  final CtcDecoder decoder;

  OrtDevice get device => _session.device;
  String? get fallbackReason => _session.fallbackReason;

  /// `process_image` with text lines: recognizes every line of every block in
  /// one pass (crops batched by padded width across the page) and fills the
  /// blocks' texts. Blocks without lines are read as a whole.
  List<double> recognizeBlocks(RgbImage image, List<TextBlock> blocks, {bool contrast = false}) {
    final perBlock = [for (final b in blocks) blockLineCrops(image, b)];
    final results = recognize([
      for (final p in perBlock)
        for (final crop in p.crops) contrast ? _contrastCrop(crop) : crop,
    ]);
    final confidence = <double>[];
    var offset = 0;
    for (var i = 0; i < blocks.length; i++) {
      final n = perBlock[i].crops.length;
      final lines = results.sublist(offset, offset + n);
      assignBlockTexts(blocks[i], perBlock[i].lines, [for (final line in lines) line.text]);
      confidence.add(n == 0 ? 0 : lines.fold(1.0, (min, line) => math.min(min, line.confidence)));
      offset += n;
    }
    return confidence;
  }

  /// `_rec_infer`: text and confidence for each crop.
  List<({String text, double confidence})> recognize(List<RgbImage> crops) {
    final results = List<({String text, double confidence})>.filled(crops.length, (text: '', confidence: 0.0));
    final buckets = <int, List<int>>{};
    for (final (i, crop) in crops.indexed) {
      buckets.putIfAbsent(recTargetWidth(crop), () => []).add(i);
    }
    for (final MapEntry(key: targetW, value: idxs) in buckets.entries) {
      final maxRatio = targetW / ppocrRecHeight.toDouble();
      final inputs = [for (final i in idxs) recResizeNorm(crops[i], maxRatio)];
      final width = inputs.first.width;
      final per = 3 * ppocrRecHeight * width;
      final batch = Float32List(per * inputs.length);
      for (final (k, input) in inputs.indexed) {
        batch.setRange(k * per, (k + 1) * per, input.data);
      }
      final out = _session.run({
        _session.inputs.first.name: OrtTensor.float32(batch, [inputs.length, 3, ppocrRecHeight, width]),
      })[_session.outputs.first.name]!;
      var logits = out.asFloat32;
      var [n, t, c] = out.shape;
      if (t > c) {
        // (N, C, T) -> (N, T, C)
        final transposed = Float32List(logits.length);
        for (var b = 0; b < n; b++) {
          for (var x = 0; x < t; x++) {
            for (var y = 0; y < c; y++) {
              transposed[(b * c + y) * t + x] = logits[(b * t + x) * c + y];
            }
          }
        }
        logits = transposed;
        (t, c) = (c, t);
      }
      final decoded = decoder.decode(logits, n, t, c);
      for (final (k, i) in idxs.indexed) {
        results[i] = decoded[k];
      }
    }
    return results;
  }

  void dispose() => _session.dispose();
}

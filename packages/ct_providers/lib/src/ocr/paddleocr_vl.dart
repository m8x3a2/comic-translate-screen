/// PaddleOCR-VL 1.6: a vision-language model (llama.cpp) that reads a whole
/// block at once. The slow reader of the recognition levels "High" and
/// "Ultra" (see `read_level.dart`); chosen by the night experiment of
/// 2026-10-25, where it read the most words right on every kind of page.
library;

import 'dart:io';
import 'dart:math' as math;

import 'package:ct_core/ct_core.dart';
import 'package:ct_llama/ct_llama.dart';

const paddleOcrVlInfo = PluginInfo(
  id: vlmReaderId,
  displayName: 'PaddleOCR-VL 1.6 (slow multilingual reader)',
  description: 'Rereads English, Japanese, Korean and Chinese blocks for "High" and "Ultra".',
  kind: PluginKind.reader,
  privacy: Privacy.local,
  platforms: {PlatformId.windows, PlatformId.android},
  models: ['paddleocr-vl-1.6'],
);

final paddleOcrVlFactory = PluginFactory<OcrEngine>(paddleOcrVlInfo, (config, env) async {
  final spec = ModelCatalog.paddleOcrVl;
  final vlm = await openOcrVisionModel(env, spec, spec, projectorIndex: 1);
  return PaddleOcrVlReader(vlm);
});

Future<VisionModel> openOcrVisionModel(
  PluginEnvironment env,
  ModelSpec weights,
  ModelSpec projector, {
  int projectorIndex = 0,
  int contextSize = 8192,
}) async {
  final model = await env.models.ensureFile(weights, weights.files.first.name);
  final mmproj = await env.models.ensureFile(projector, projector.files[projectorIndex].name);
  final log = env.log;
  VisionModel.onError = (line) => log.warn('llama_error', {'line': line});
  final sw = Stopwatch()..start();
  final threads = math.max(1, math.min(8, Platform.numberOfProcessors ~/ 2));
  final (modelFile, mmprojFile) = await vlmFilesForThisProcessor(File(model), File(mmproj), log: log);
  final vlm = VisionModel.open(modelFile.path, mmprojFile.path, threads: threads, contextSize: contextSize);
  log.info('vlm_session', {
    'model': weights.id,
    'threads': threads,
    'ms': sw.elapsedMilliseconds,
    'backends': VisionModel.backends(),
  });
  return vlm;
}

/// Where a piece of 2-16 characters without a space starts being written
/// again and again ([minReps] times, [minLength] characters at least), or -1:
/// "PCIAPCIAPCIA…" for a wide "Clap" block on the phone (1024 tokens, 2026-12-09),
/// which [cutRepeats] (words) does not see. A scream of one letter or a short
/// "HAHAHA" is not one.
int letterLoopAt(String s, {int minReps = 8, int minLength = 48}) {
  for (var i = 0; i + minLength <= s.length; i++) {
    for (var p = 2; p <= 16; p++) {
      var j = i + p;
      while (j < s.length && s.codeUnitAt(j) == s.codeUnitAt(j - p)) {
        j++;
      }
      final run = j - i;
      if (run < minLength || run ~/ p < minReps) continue;
      final piece = s.substring(i, i + p);
      if (!piece.contains(' ') && !_ofShorter(piece)) return i;
    }
  }
  return -1;
}

/// Whether [piece] is a shorter piece repeated ("AAAA", "HAHA").
bool _ofShorter(String piece) {
  for (var d = 1; d < piece.length; d++) {
    if (piece.length % d == 0 && piece.substring(0, d) * (piece.length ~/ d) == piece) return true;
  }
  return false;
}

/// The F16 copy of a BF16 model file, beside it (deleted with the model).
File f16CopyOf(File file) => File('${file.path.substring(0, file.path.length - '.gguf'.length)}.f16.gguf');

/// The model files to open here: on Android without BF16 instructions, their
/// F16 copies, made once (about half a minute; the phone read a block in
/// 70-90 s from BF16, 2026-12-09). Elsewhere the files as they are: on the
/// PC BF16 has a vectorized path, and nothing was measured there yet.
Future<(File, File)> vlmFilesForThisProcessor(File model, File mmproj, {EventLog? log}) async {
  if (!Platform.isAndroid || VisionModel.hasBf16()) return (model, mmproj);
  final out = <File>[];
  for (final f in [model, mmproj]) {
    final copy = f16CopyOf(f);
    if (copy.existsSync() && copy.lengthSync() == f.lengthSync()) {
      out.add(copy);
      continue;
    }
    if (!ggufHasBf16(f)) {
      out.add(f);
      continue;
    }
    final sw = Stopwatch()..start();
    await convertGgufBf16ToF16(f, copy);
    log?.info('vlm_f16_copy', {'file': f.uri.pathSegments.last, 'ms': sw.elapsedMilliseconds});
    out.add(copy);
  }
  return (out[0], out[1]);
}

/// The prompt of PaddleOCR-VL's chat template for plain text recognition.
String paddleOcrVlPrompt(String marker) => '<|begin_of_sentence|>User: ${marker}OCR:\nAssistant:\n';

/// How long one block may be read; the huge blocks of a wall of text took
/// up to 3.5 min on the owner's laptop.
const vlmBlockLimit = Duration(minutes: 5);

class PaddleOcrVlReader extends VlmOcrReader {
  PaddleOcrVlReader(VisionModel model)
    : super(model, paddleOcrVlInfo, ModelCatalog.paddleOcrVl.id, paddleOcrVlPrompt);
}

class VlmOcrReader implements OcrEngine {
  VlmOcrReader(this._vlm, this.info, this._modelId, this._prompt, {this.clean = cleanVlmText, this.keepPartial = true});

  final VisionModel _vlm;
  final String _modelId;
  final String Function(String marker) _prompt;
  final String Function(String answer) clean;
  final bool keepPartial;
  @override
  final PluginInfo info;

  @override
  Future<void> recognize(
    RgbImage image,
    List<TextBlock> blocks, {
    required String sourceLanguage,
    required PluginContext context,
  }) async {
    final prompt = _prompt(VisionModel.marker);
    const sampling = VisionSampling();
    var read = 0;
    for (final b in blocks) {
      await context.cancel.checkpoint();
      final box = b.xyxy.clampTo(image.width, image.height);
      if (box.width < 8 || box.height < 8) {
        b
          ..text = ''
          ..texts = [];
        continue;
      }
      final crop = image.crop(box);
      final sw = Stopwatch()..start();
      var looped = false, letters = false;
      final r = await _vlm.read(
        crop.data,
        crop.width,
        crop.height,
        prompt,
        sampling: sampling,
        onToken: (n) async {
          await context.cancel.checkpoint();
          if (sw.elapsed > vlmBlockLimit) return false;
          return true;
        },
        onText: (text) {
          // A model caught in a loop ("Clap Clap Clap ...") stops early.
          final reading = clean(text);
          letters = letterLoopAt(reading) >= 0;
          looped = letters || cutRepeats(reading) != reading;
          return !looped;
        },
      );
      read++;
      final reading = clean(r.text);
      if (letterLoopAt(reading) >= 0) letters = true;
      // Letters over and over with no space are not a reading: the fast
      // readers' text stays (an empty reading is not taken).
      final text = letters || (!keepPartial && (r.stopped || r.tokens >= sampling.maxTokens))
          ? ''
          : cutRepeats(reading);
      b
        ..text = text
        ..texts = text.isEmpty ? [] : [text];
      context.log.info('vlm_block', {
        'crop': '${crop.width}x${crop.height}',
        // Not "tokens" in the names: the log masks those as secrets.
        'picture_len': r.pictureTokens,
        'prompt_len': r.promptTokens,
        'encode_ms': r.encodeMs,
        'prompt_ms': r.promptMs,
        'written': r.tokens,
        'ms': sw.elapsedMilliseconds,
        if (letters) 'stopped': 'letters' else if (r.stopped) 'stopped': looped ? 'loop' : 'time',
      });
    }
    if (read > 0) context.log.info('ocr_model_used', {'model': _modelId, 'blocks': read});
  }

  @override
  Future<void> dispose() async => _vlm.dispose();
}

/// The reading as one line: markdown and thinking dropped (as the
/// experiment's readers did).
String cleanVlmText(String text) {
  var t = text.replaceAll(RegExp(r'<think>.*?</think>', dotAll: true), '');
  t = t.replaceAll(RegExp(r'```\w*'), '').replaceAll(RegExp(r'[#*_]{1,3}'), ' ');
  return [
    for (final l in t.split('\n'))
      if (l.trim().isNotEmpty) l.trim(),
  ].join(' ');
}

/// A reading that ends in a long run of a few repeated words (the model
/// looping on "Clap Clap Clap ...") cut where the run starts, keeping
/// [keep] words of it: a run is [window] or more words with at most
/// [distinct] different ones up to the end.
String cutRepeats(String text, {int window = 24, int distinct = 4, int keep = 4}) {
  final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.length < window) return text;
  String key(String w) {
    var s = w.toLowerCase();
    var a = 0, b = s.length;
    while (a < b && '.,!?'.contains(s[a])) {
      a++;
    }
    while (b > a && '.,!?'.contains(s[b - 1])) {
      b--;
    }
    return s.substring(a, b);
  }

  // Distinct words of each tail, from the end.
  final seen = <String>{};
  final tailDistinct = List<int>.filled(words.length, 0);
  for (var i = words.length - 1; i >= 0; i--) {
    seen.add(key(words[i]));
    tailDistinct[i] = seen.length;
  }
  for (var i = 0; i <= words.length - window; i++) {
    if (tailDistinct[i] <= distinct) return words.take(math.min(words.length, i + keep)).join(' ');
  }
  return text;
}

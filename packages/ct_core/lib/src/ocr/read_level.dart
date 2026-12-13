/// Recognition levels of the settings (new in this project): how many
/// readers look at each block. The English strategy comes from the experiment of
/// 2026-10-25 (`self\rec-experiment`): PP-OCRv5 and PP-OCRv6 small make
/// different mistakes, and the reading with more dictionary words is the
/// right one far more often; PaddleOCR-VL reads best of all but slowly, so
/// "High" lets it read only the blocks the fast readers are unsure of.
library;

import 'dart:io';
import 'dart:math' as math;

import '../cancel.dart';
import '../image/raster.dart';
import '../model/language.dart';
import '../model/text_block.dart';
import '../models/model_manager.dart';
import 'auto_language.dart';
import 'line_check.dart';
import '../plugins/engines.dart';
import '../plugins/plugin.dart';
import '../plugins/registry.dart';
import '../plugins/settings_schema.dart';
import '../settings/app_settings.dart';

/// PP-OCRv6 small reading English: the second reader.
const secondReaderId = 'ppocr_v6_small';

/// PaddleOCR-VL: the slow reader of "High" and "Ultra".
const vlmReaderId = 'paddleocr_vl';
const indexVisionHighId = 'index_vision_9b';
const indexVisionUltraId = 'index_vision_35b';

/// Whether the slow reader ([vlmReaderId]) reads on this system: registered
/// and made for it. Elsewhere "High" can use the "Medium" readers and
/// "Ultra" uses the base reader. The owner's phone was on "High" without knowing it
/// (2026-12-09), because being registered was taken for working.
bool slowReaderHere(PluginRegistry registry, {String? os}) {
  if (!registry.contains(vlmReaderId)) return false;
  final here = PlatformId.fromOperatingSystem(os ?? Platform.operatingSystem);
  return here != null && registry.info(vlmReaderId).platforms.contains(here);
}

/// The OCR plugins the levels add readers to (both read English with
/// PP-OCRv5).
const leveledOcrIds = {'default', 'ppocr'};

const _cjkLanguages = {'Japanese': 'ja', 'Korean': 'ko', 'Chinese': 'zh'};

bool hasReadLevels(String sourceLanguage) => sourceLanguage == 'English' || _cjkLanguages.containsKey(sourceLanguage);

/// A fast second pass for Chinese, Japanese and Korean. Updates the blocks
/// whose reading improved and returns the blocks still worth checking.
abstract interface class CjkOcrRetry {
  Future<Set<TextBlock>> retryCjk(RgbImage image, List<TextBlock> blocks, String sourceLanguage, PluginContext context);
}

enum ReadLevel {
  /// The chosen OCR alone.
  simple,

  /// A fast second pass, with a reader and scoring suited to the language.
  medium,

  /// "Medium", then PaddleOCR-VL rereads doubtful blocks.
  high,

  /// PaddleOCR-VL reads every block.
  ultra;

  /// The reader plugins this level adds.
  List<String> get readers => switch (this) {
    simple => const [],
    medium => const [secondReaderId],
    high => const [secondReaderId, vlmReaderId],
    ultra => const [vlmReaderId],
  };

  String? get indexVisionReader => switch (this) {
    high => indexVisionHighId,
    ultra => indexVisionUltraId,
    _ => null,
  };

  List<String> readersFor(PluginRegistry registry, {required bool indexVision}) {
    final id = indexVision ? indexVisionReader : null;
    if (id == null || !registry.contains(id)) return readers;
    return [for (final reader in readers) reader == vlmReaderId ? id : reader];
  }
}

/// Contractions as dictionaries list them without the apostrophe.
const _contractions = {
  'arent', 'isnt', 'wasnt', 'werent', 'dont', 'doesnt', 'didnt', 'wont', 'wouldnt', 'couldnt', 'shouldnt', //
  'havent', 'hasnt', 'hadnt', 'mustnt', 'neednt', 'aint', 'cant', 'im', 'ive', 'youre', 'youve', 'youll', 'youd',
  'theyre', 'theyve', 'theyll', 'theyd', 'weve', 'thats', 'theres', 'heres', 'whos', 'whats', 'wheres', 'lets',
};

/// What may follow the apostrophe of a word in the dictionary ("DAD'S",
/// "IT'LL").
const _suffixes = {'s', 't', 'll', 're', 've', 'm', 'd'};

/// Stripped from both ends of a word before it is looked up.
const _punctuation = '.,!?;:"()[]…-—–~*';

final _letters = RegExp(r"^[A-Za-z']+$");
final _digits = RegExp(r'^[0-9]+$');

/// Common English words (word frequency, as `wordfreq` with a Zipf value of
/// at least 2.5 in the experiment): tells a right reading from a wrong one.
class EnglishWords {
  EnglishWords._(this._common);

  final Set<String> _common;

  int get length => _common.length;

  /// A list of `word count` lines (the SymSpell frequency dictionary of
  /// `assets/dict`); words at least [minZipf] common (log10 of the
  /// occurrences per billion words) are kept.
  factory EnglishWords.parse(String text, {double minZipf = 2.5}) {
    final words = <(String, int)>[];
    var total = 0;
    for (final line in text.split('\n')) {
      final space = line.indexOf(' ');
      if (space <= 0) continue;
      final count = int.tryParse(line.substring(space + 1).trim());
      if (count == null || count <= 0) continue;
      words.add((line.substring(0, space).toLowerCase(), count));
      total += count;
    }
    final least = total * math.pow(10, minZipf - 9);
    return EnglishWords._({
      for (final (w, count) in words)
        if (count >= least) w,
    });
  }

  /// A real English word or a plain number; letters mixed with digits
  /// ("T2E") are not.
  bool isWord(String word) {
    if (_digits.hasMatch(word)) return true;
    if (!_letters.hasMatch(word)) return false;
    final w = _stripChars(word, "'").toLowerCase();
    if (w.length == 1) return w == 'a' || w == 'i';
    if (w.isEmpty) return false;
    if (_common.contains(w)) return true;
    final apostrophe = w.indexOf("'");
    if (apostrophe < 0) return false;
    if (_contractions.contains(w.replaceAll("'", ''))) return true;
    final head = w.substring(0, apostrophe);
    return _suffixes.contains(w.substring(apostrophe + 1)) && _common.contains(head);
  }

  /// The share of dictionary words in [text] (0 when it has none).
  double share(String text) {
    final s = score(text);
    return s == 0 ? 0 : s - 0.001 * _words(text).length;
  }

  static List<String> _words(String text) => [
    for (final w in text.split(RegExp(r'\s+')))
      if (_stripChars(w, _punctuation) case final s when s.isNotEmpty) s,
  ];

  /// The share of dictionary words in [text], plus a thousandth per word:
  /// of two readings with the same share, the one with more words wins.
  double score(String text) {
    final words = _words(text);
    if (words.isEmpty) return 0;
    var ok = 0;
    for (final w in words) {
      if (isWord(w) || w.split('-').where((p) => p.isNotEmpty).every(isWord)) ok++;
    }
    return ok / words.length + 0.001 * words.length;
  }

  /// Nothing read, or a word missing from the dictionary (in a short block):
  /// worth a second look by the slow reader.
  bool doubtful(String text) => text.trim().isEmpty || score(text) < 0.999;

  static String _stripChars(String s, String chars) {
    var a = 0, b = s.length;
    while (a < b && chars.contains(s[a])) {
      a++;
    }
    while (b > a && chars.contains(s[b - 1])) {
      b--;
    }
    return s.substring(a, b);
  }
}

/// The least share of dictionary words in the Latin blocks of an "Auto"
/// page for it to be read as English (an English page reads at 0.8-0.95
/// with the fast reader's mistakes; French or Spanish far lower).
const autoEnglishShare = 0.7;

/// The blocks of an "Auto" page the levels read as English: those of Latin
/// script (`TextBlock.sourceLang` 'en', set by the automatic OCR), when
/// their words together are mostly English ones.
List<TextBlock> englishOfAuto(List<TextBlock> blocks, EnglishWords words) {
  final latin = [
    for (final b in blocks)
      if (b.sourceLang == languageCodeForScript('Latin')) b,
  ];
  final text = latin.map((b) => b.text).join(' ');
  if (text.trim().isEmpty || words.share(text) < autoEnglishShare) return const [];
  return latin;
}

/// The chosen OCR with fast and slow rereading for supported languages.
class LeveledOcr implements OcrEngine {
  LeveledOcr(this.base, this.level, this.words, {this.second, this.vlm, this.reviewIndexVision = false});

  final OcrEngine base;
  final ReadLevel level;
  final EnglishWords? words;
  final OcrEngine? second;
  final OcrEngine? vlm;
  final bool reviewIndexVision;

  @override
  PluginInfo get info => base.info;

  @override
  Future<void> recognize(
    RgbImage image,
    List<TextBlock> blocks, {
    required String sourceLanguage,
    required PluginContext context,
  }) async {
    for (final block in blocks) {
      block.ocrAlternative = null;
    }
    await base.recognize(image, blocks, sourceLanguage: sourceLanguage, context: context);
    final english = words;
    final languages = switch (sourceLanguage) {
      Languages.auto => {
        if (english != null) 'English': englishOfAuto(blocks, english),
        for (final entry in _cjkLanguages.entries)
          entry.key: [
            for (final b in blocks)
              // The base OCR can fall back to Chinese for an unknown script.
              if (b.sourceLang == entry.value && isSupportedScript(b.script)) b,
          ],
      },
      _ when hasReadLevels(sourceLanguage) => {sourceLanguage: blocks},
      _ => <String, List<TextBlock>>{},
    };
    var untouched = blocks.length;
    for (final MapEntry(key: language, value: group) in languages.entries) {
      if (group.isEmpty) continue;
      untouched -= group.length;
      await _readGroup(image, group, language, context);
    }
    if (untouched > 0) _reportLevel(context, ReadLevel.simple.name, untouched);
  }

  Future<void> _readGroup(RgbImage image, List<TextBlock> blocks, String sourceLanguage, PluginContext context) async {
    final english = sourceLanguage == 'English';
    final words = this.words;
    final second = english && words != null ? this.second : null;
    final retry = !english && level != ReadLevel.ultra && base is CjkOcrRetry ? base as CjkOcrRetry : null;
    final vlm = english && words == null ? null : this.vlm;
    final sw = Stopwatch()..start();
    var secondWon = 0;
    var fastPass = false;
    // Blocks either reader is unsure of: the slow reader looks at them again.
    final unsure = <TextBlock>{};
    if (second != null && words != null) {
      await context.cancel.checkpoint();
      final other = [for (final b in blocks) b.copy()];
      await second.recognize(image, other, sourceLanguage: sourceLanguage, context: context);
      fastPass = true;
      for (final (i, b) in blocks.indexed) {
        if (words.doubtful(b.text) || words.doubtful(other[i].text)) unsure.add(b);
        if (words.score(other[i].text) > words.score(b.text)) {
          _take(b, other[i]);
          secondWon++;
        }
      }
    }
    if (retry != null) {
      try {
        unsure.addAll(await retry.retryCjk(image, blocks, sourceLanguage, context));
        fastPass = true;
      } on CancelledException {
        rethrow;
      } catch (e, st) {
        // The base reading remains available if an additional pass fails.
        context.log.error('ocr_retry_failed', e, st);
      }
    }
    var vlmRead = 0;
    var vlmWanted = 0;
    var review = 0;
    if (vlm != null) {
      final todo = [
        for (final b in blocks)
          if (level == ReadLevel.ultra ||
              unsure.contains(b) ||
              (english
                  ? words!.doubtful(b.text)
                  : b.text.trim().isEmpty || looksLikeJunk(b.text, _cjkLanguages[sourceLanguage]!)))
            b,
      ];
      vlmWanted = todo.length;
      if (todo.isNotEmpty) {
        await context.cancel.checkpoint();
        final copies = [for (final b in todo) b.copy()];
        try {
          await vlm.recognize(image, copies, sourceLanguage: sourceLanguage, context: context);
          final compare = reviewIndexVision && vlm.info.id == level.indexVisionReader;
          for (final (i, b) in todo.indexed) {
            final reading = copies[i].text.trim();
            if (reading.isEmpty) continue;
            final current = b.text.trim();
            if (compare && current.isNotEmpty) {
              if (reading != current) {
                b.ocrAlternative = reading;
                review++;
                continue;
              }
            } else {
              _take(b, copies[i]);
            }
            vlmRead++;
          }
        } on CancelledException {
          rethrow;
        } catch (e, st) {
          // The fast readings stay.
          context.log.error('vlm_failed', e, st);
        }
      }
    }
    if (review > 0) context.log.info('ocr_alternatives_saved', {'blocks': review});
    final enhanced = switch (level) {
      ReadLevel.ultra => vlmRead,
      ReadLevel.high when fastPass && vlm != null => blocks.length - vlmWanted + vlmRead,
      ReadLevel.high => vlmRead,
      _ => 0,
    };
    final medium = fastPass ? blocks.length - enhanced : 0;
    final levels = {
      if (enhanced > 0) (level == ReadLevel.high && !fastPass ? 'high_partial' : level.name): enhanced,
      ReadLevel.medium.name: medium,
      ReadLevel.simple.name: blocks.length - enhanced - medium,
    };
    for (final entry in levels.entries) {
      if (entry.value > 0) _reportLevel(context, entry.key, entry.value, sourceLanguage: sourceLanguage);
    }
    context.log.info('read_level', {
      'level': level.name,
      'language': sourceLanguage,
      'blocks': blocks.length,
      if (second != null) 'second_won': secondWon,
      if (vlm != null) 'vlm_read': vlmRead,
      'ms': sw.elapsedMilliseconds,
    });
  }

  static void _reportLevel(PluginContext context, String level, int blocks, {String? sourceLanguage}) =>
      context.log.info('ocr_level_used', {'level': level, 'blocks': blocks, 'language': ?sourceLanguage});

  static void _take(TextBlock to, TextBlock from) {
    to
      ..texts = from.texts
      ..text = from.text
      ..skippedSmallTexts = from.skippedSmallTexts;
  }

  /// The readers belong to the registry, which releases them.
  @override
  Future<void> dispose() async {}
}

/// [base] with the readers of recognition [level], or [base] itself: level
/// "Simple" or an OCR the levels do not apply to. A reader
/// whose model is not downloaded is left out.
Future<OcrEngine> withReadLevel(
  PluginRegistry registry,
  ReadLevel level,
  OcrEngine base,
  EnglishWords? words,
  PluginEnvironment env, {
  Map<String, PluginConfig> configs = const {},
  String sourceLanguage = Languages.auto,
  bool indexVision = false,
  bool reviewIndexVision = false,
}) async {
  final auto = sourceLanguage == Languages.auto;
  if (level == ReadLevel.simple || !leveledOcrIds.contains(base.info.id) || (!auto && !hasReadLevels(sourceLanguage))) {
    return base;
  }
  Future<OcrEngine?> reader(String id) async {
    if (!registry.contains(id)) return null;
    try {
      return await registry.instance<OcrEngine>(id, configs[id] ?? PluginConfig(), env);
    } on ModelNotInstalledException catch (e) {
      env.log.warn('reader_model_missing', {'id': id, 'error': e.toString()});
      return null;
    } catch (e, st) {
      // A reader is an improvement: one that cannot start (no memory, no
      // library on this system) leaves the reading to the others.
      env.log.error('reader_failed', e, st);
      return null;
    }
  }

  final readers = level.readersFor(registry, indexVision: indexVision);
  final second = readers.contains(secondReaderId) && words != null && (auto || sourceLanguage == 'English')
      ? await reader(secondReaderId)
      : null;
  final vision = readers.where((id) => id != secondReaderId).firstOrNull;
  final vlm = vision == null
      ? null
      : await reader(vision) ?? (vision == vlmReaderId ? null : await reader(vlmReaderId));
  if (second == null && vlm == null && (base is! CjkOcrRetry || level == ReadLevel.ultra)) return base;
  return LeveledOcr(base, level, words, second: second, vlm: vlm, reviewIndexVision: reviewIndexVision);
}

/// The reader plugins the recognition level of [settings] needs for
/// [sourceLanguage] (their models are downloaded with the OCR's).
List<String> readLevelPlugins(AppSettings settings, String sourceLanguage, {PluginRegistry? registry}) {
  final level = settings.activeReadLevel;
  final readers = registry == null ? level.readers : level.readersFor(registry, indexVision: settings.indexVisionOcr);
  final auto = sourceLanguage == Languages.auto && readers.any((id) => id == level.indexVisionReader);
  if (!leveledOcrIds.contains(settings.ocr) || (!auto && !hasReadLevels(sourceLanguage))) return const [];
  return [
    for (final id in readers)
      if (auto || sourceLanguage == 'English' || id != secondReaderId) id,
  ];
}

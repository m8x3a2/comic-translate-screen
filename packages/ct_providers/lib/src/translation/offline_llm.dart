/// The levels of the offline translator above "Low" (OPUS-MT tc-big): a
/// translation model of llama.cpp (Index-Translate) on this computer.
/// Chosen on 2026-11-19 (self/Koharu — отчёт.md, self/Решения — 2026-11-19.md):
/// live speech reads more naturally than with OPUS-MT, and the model
/// follows notes (glossary, who speaks). New in this project.
library;

import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:math' as math;

import 'package:ct_core/ct_core.dart';
import 'package:ct_llama/ct_llama.dart';
import 'package:path/path.dart' as p;

import 'opus_mt.dart' show prepareComicText;

/// The model of each level; "low" is OPUS-MT tc-big.
const offlineLevelModels = <String, ModelSpec?>{
  'low': null,
  'medium': ModelCatalog.indexTranslate2b,
  'high': ModelCatalog.indexTranslate9b,
  'ultra': ModelCatalog.indexTranslate35b,
};

/// The level "Own model": a GGUF file the user imported (models/custom) or,
/// on a computer, any path.
const customLevel = 'custom';

/// The file of the own model [name] in [models]: a full path as it is, else
/// a file of the custom folder.
File customModelFile(ModelManager models, String name) =>
    p.isAbsolute(name) ? File(name) : File(p.join(models.customDir.path, name));

/// The models of "Without softening (18+)" (2026-12-08, Qwen3.5 abliterated),
/// taken back the same day: the owner found them translating worse than
/// Index-Translate, whose own instruction keeps the swearing. Not offered any
/// more; one already downloaded is still listed (to delete it) and can be
/// chosen as an own model.
const retiredLlmModels = [ModelCatalog.uncensoredMedium, ModelCatalog.uncensoredHigh];

/// The model of [level] (already resolved); null for "Low" (OPUS-MT).
ModelSpec? offlineLevelModel(String level) => offlineLevelModels[level];

/// The network of [level] needs more memory than this device has in all
/// ([totalMb] in tests): "Ultra" (about 22 GB) on the owner's 11 GB phone
/// (2026-12-07). It can still be chosen: llama.cpp reads the file from disk,
/// very slowly, or the system closes the app.
bool levelBiggerThanDevice(String level, {int? totalMb}) {
  final need = offlineLevelModels[level]?.memoryMb;
  final total = totalMb ?? (_deviceTotalMb ??= SystemMemory.read()?.totalMb ?? 0);
  return need != null && total > 0 && need > total;
}

int? _deviceTotalMb;

/// Memory left to the app and the other steps (finding text, reading,
/// cleaning) when "auto" picks the translator's level: a full run of the
/// default comic settings peaked at 3.1 GB with OPUS-MT (2026-11-19).
const offlineOtherStepsMb = 2700;

/// The translation models run where llama.cpp is bundled: Windows, and
/// Android on arm64 (the official build has no other; the owner's wish of
/// 2026-12-07 for "Medium" and "High" on the phone).
bool get offlineLlmAvailable =>
    offlineLlmAvailableForTests ?? (Platform.isWindows || (Platform.isAndroid && Abi.current() == Abi.androidArm64));

/// Tests on other systems: the levels resolve as on Windows (nothing is
/// loaded by it).
bool? offlineLlmAvailableForTests;

/// The models that run on llama.cpp: of no use where it is not bundled (the
/// phone, 2026-12-07: "Medium" and "High" were offered there and did nothing).
final llamaModelIds = {
  for (final m in offlineLevelModels.values)
    if (m != null) m.id,
  for (final m in retiredLlmModels) m.id,
  ModelCatalog.paddleOcrVl.id,
  ModelCatalog.paddleOcrVl16.id,
  ModelCatalog.indexVision9b.id,
  ModelCatalog.indexVision35b.id,
};

/// The models of the catalogue this device can run.
List<ModelSpec> get usableModels => [
  for (final m in ModelCatalog.all)
    // PaddleOCR-VL is a llama.cpp model too: where llama.cpp runs.
    if (offlineLlmAvailable || !llamaModelIds.contains(m.id)) m,
];

/// The choices of setting [key] of plugin [pluginId] this device can use:
/// without llama.cpp the offline translator has "Automatically" and "Low"
/// only. [current] stays listed (a setting brought from another device).
Map<String, String> usableOptions(String pluginId, String key, Map<String, String> options, {String? current}) {
  if (offlineLlmAvailable || pluginId != 'opus_mt' || key != 'level') return options;
  return {
    for (final e in options.entries)
      if (e.key == 'auto' || e.key == 'low' || e.key == current) e.key: e.value,
  };
}

/// [level] of the settings with "auto" resolved: the highest level whose
/// model fits the budget of this device ([budgetMb] in tests) with room
/// for the other steps; "low" when the memory is unknown. "Ultra" (a 21.7 GB
/// file) is only chosen by hand.
String resolveOfflineLevel(String level, {int? budgetMb}) {
  if (!offlineLlmAvailable) return 'low';
  if (level == customLevel) return customLevel;
  if (level != 'auto') return offlineLevelModels.containsKey(level) ? level : 'low';
  final budget = budgetMb ?? deviceMemoryBudgetMb();
  if (budget == null) return 'low';
  var best = 'low';
  for (final l in const ['medium', 'high']) {
    if (offlineLevelModels[l]!.memoryMb! + offlineOtherStepsMb <= budget) best = l;
  }
  return best;
}

/// The request to the model for one bubble: Index-Translate's own prompt,
/// with the notes of the comic (glossary, who speaks, the story) when they
/// are to be followed.
String offlineLlmPrompt(String text, String target, {String notes = '', String? key}) {
  if (notes.isEmpty) {
    return 'Translate the following text into $target. Output the translation directly, without any explanation.'
        '\n\n$text';
  }
  return 'Translate the text below into $target. Output the translation directly, without any explanation. '
      'Follow these notes about the comic (names and terms, who speaks${key == null ? '' : '; this text is $key'}):'
      '\n$notes\n\nText:\n$text';
}

final _think = RegExp(r'<think>.*?</think>', dotAll: true);
final _label = RegExp(r'^(translation|перевод|text|текст)\s*:\s*', caseSensitive: false);

/// The characters of [text] a reader may see as rubbish: the mark of broken
/// bytes (U+FFFD), combining marks (stress marks the font may lack), control
/// and private-use characters. As "U+XXXX", each once, for the log (the owner's
/// phone, 2026-12-09: a rubbish character in "Komona" from the 9B model, which
/// the computer did not repeat).
List<String> oddCharacters(String text) => {
  for (final r in text.runes)
    if (r == 0xFFFD || _odd.hasMatch(String.fromCharCode(r))) 'U+${r.toRadixString(16).toUpperCase().padLeft(4, '0')}',
}.toList();

final _odd = RegExp(r'[\p{M}\p{Co}\p{Cc}]', unicode: true);

/// Scripts a translation may stray into, as Unicode script names. Letters
/// of others are never banned (too rare to matter, or unknown).
const _scripts = [
  'Latin', 'Cyrillic', 'Greek', 'Armenian', 'Georgian', 'Hebrew', 'Arabic', 'Thai', 'Lao', 'Khmer', //
  'Devanagari', 'Bengali', 'Tamil', 'Telugu', 'Han', 'Hiragana', 'Katakana', 'Hangul',
];
final _scriptOf = {for (final name in _scripts) name: RegExp('\\p{Script=$name}', unicode: true)};

/// The scripts of a translation into [language] (by its English name); null:
/// not known, nothing is banned.
List<String>? targetScripts(String language) => switch (language) {
  'Russian' ||
  'Ukrainian' ||
  'Belarusian' ||
  'Bulgarian' ||
  'Serbian' ||
  'Macedonian' ||
  'Kazakh' ||
  'Mongolian' => ['Cyrillic'],
  'Japanese' => ['Han', 'Hiragana', 'Katakana'],
  'Chinese' || 'Simplified Chinese' || 'Traditional Chinese' => ['Han'],
  'Korean' => ['Hangul', 'Han'],
  'Greek' => ['Greek'],
  'Hebrew' => ['Hebrew'],
  'Arabic' || 'Persian' || 'Urdu' => ['Arabic'],
  'Thai' => ['Thai'],
  'Hindi' || 'Marathi' || 'Nepali' => ['Devanagari'],
  'Armenian' => ['Armenian'],
  'Georgian' => ['Georgian'],
  'English' ||
  'French' ||
  'German' ||
  'Spanish' ||
  'Italian' ||
  'Portuguese' ||
  'Brazilian Portuguese' ||
  'Uzbek' ||
  'Malay' ||
  'Polish' ||
  'Czech' ||
  'Dutch' ||
  'Turkish' ||
  'Vietnamese' ||
  'Indonesian' ||
  'Romanian' ||
  'Hungarian' ||
  'Swedish' ||
  'Finnish' ||
  'Danish' ||
  'Norwegian' ||
  'Croatian' ||
  'Slovak' ||
  'Slovenian' => const [],
  _ => null,
};

/// The scripts whose letters a translation of [source] into [target] must
/// not have: those of [_scripts] that are neither Latin (names, sounds), nor
/// the target's, nor in the source text. Empty when the target is unknown.
/// The owner's phone, 2026-12-09: the 9B model wrote "Komona" half in Thai
/// letters ("Коโมนу"), which the font of the page did not have.
Set<String> foreignScripts(String source, String target) {
  final mine = targetScripts(target);
  if (mine == null) return const {};
  return {
    for (final name in _scripts)
      if (name != 'Latin' && !mine.contains(name) && !_scriptOf[name]!.hasMatch(source)) name,
  };
}

/// Whether [rune] is a letter of one of [scripts].
bool runeOfScripts(int rune, Set<String> scripts) {
  final c = String.fromCharCode(rune);
  return scripts.any((name) => _scriptOf[name]!.hasMatch(c));
}

/// The model's answer as the translation: no reasoning block, no "Translation:"
/// label, no quotes the source did not have.
String cleanOfflineLlmReply(String reply, String source) {
  var t = reply.replaceAll(_think, '').trim().replaceFirst(_label, '').trim();
  const quotes = {'"': '"', '«': '»', '“': '”'};
  final quoted = quotes.keys.any(source.trimLeft().startsWith);
  for (final MapEntry(key: open, value: close) in quotes.entries) {
    if (!quoted && t.length > 1 && t.startsWith(open) && t.endsWith(close)) {
      t = t.substring(1, t.length - 1).trim();
    }
  }
  return t;
}

class OfflineLlmTranslator implements Translator {
  OfflineLlmTranslator(
    this._models,
    this.spec, {
    required this.info,
    this.followNotes = true,
    this.customPath,
    this.systemPrompt = '',
    this.temperature = 0,
    this.repeatPenalty = 1,
    this.threads = 0,
    this.contextSize = 4096,
    this.log,
  });

  /// "Own model": this file instead of [spec]'s.
  final String? customPath;

  /// The user's own instruction to the model (the system message); empty:
  /// none.
  final String systemPrompt;

  /// 0: the most likely word every time (the same answer each time).
  final double temperature;
  final double repeatPenalty;

  /// 0: chosen by the device (a phone: its big cores).
  final int threads;
  final int contextSize;

  final ModelManager _models;
  final ModelSpec spec;
  @override
  final PluginInfo info;

  /// Glossary, who speaks and the notes of the comic go to the model.
  final bool followNotes;
  final EventLog? log;
  TextModel? _model;

  /// The tokens of the banned scripts, per set of scripts (a pass over the
  /// whole vocabulary, once).
  final _banned = <String, Set<int>>{};

  Set<int> _bannedFor(TextModel model, Set<String> scripts) {
    if (scripts.isEmpty) return const {};
    final key = (scripts.toList()..sort()).join(',');
    return _banned[key] ??= model.tokensWhere((r) => runeOfScripts(r, scripts));
  }

  Future<TextModel> _open() async {
    final made = _model;
    if (made != null) return made;
    final custom = customPath;
    if (custom != null && !File(custom).existsSync()) {
      throw TranslationException('the own model file is not found: ${p.basename(custom)}');
    }
    final path = custom ?? await _models.ensureFile(spec, spec.files.first.name);
    // A phone: its big cores only (the small ones slow the others down).
    final threads = this.threads > 0
        ? this.threads
        : math.max(1, math.min(Platform.isAndroid ? 4 : 8, Platform.numberOfProcessors));
    final sw = Stopwatch()..start();
    final model = TextModel.open(path, threads: threads, contextSize: contextSize);
    log?.info('translator_session', {
      'model': custom == null ? spec.id : p.basename(custom),
      'threads': threads,
      'ms': sw.elapsedMilliseconds,
    });
    return _model = model;
  }

  @override
  Future<void> translate(TranslationRequest request, PluginContext context) async {
    final model = await _open();
    final notes = followNotes ? request.extraContext.trim() : '';
    final done = <String, String>{};
    final sw = Stopwatch()..start();
    var tokens = 0;
    var blocks = 0;
    for (var i = 0; i < request.blocks.length; i++) {
      final b = request.blocks[i];
      final source = prepareComicText(b.text);
      if (!RegExp(r'\p{L}', unicode: true).hasMatch(source)) {
        b.translation = b.text;
        continue;
      }
      await context.cancel.checkpoint();
      blocks++;
      final cached = done[source];
      if (cached != null) {
        b.translation = cached;
        continue;
      }
      final prompt = model.chatPrompt([
        if (systemPrompt.trim().isNotEmpty) ('system', systemPrompt.trim()),
        ('user', offlineLlmPrompt(source, request.targetLanguage, notes: notes, key: request.keyOf(i))),
      ]);
      final reply = await model.generate(
        prompt,
        // A translation is rarely more than four times its source's tokens.
        sampling: TextSampling(
          maxTokens: math.min(1024, 64 + source.length * 2),
          temperature: temperature,
          repeatPenalty: repeatPenalty,
          banned: _bannedFor(model, foreignScripts(source, request.targetLanguage)),
        ),
        onToken: (_) async {
          await context.cancel.checkpoint();
          return true;
        },
      );
      tokens += reply.tokens;
      b.translation = done[source] = cleanOfflineLlmReply(reply.text, source);
      // Codes only, not the text: what to look for when a letter turns to
      // rubbish on the page.
      final odd = oddCharacters(b.translation.replaceAll(RegExp(r'[\r\n\t]'), ''));
      if (odd.isNotEmpty) context.log.warn('offline_llm_odd_chars', {'block': i, 'codes': odd, 'tokens': reply.tokens});
    }
    context.log.info('offline_llm_done', {
      'model': customPath == null ? spec.id : p.basename(customPath!),
      'blocks': blocks,
      'written_tokens': tokens,
      'ms': sw.elapsedMilliseconds,
    });
  }

  @override
  Future<void> dispose() async {
    _model?.dispose();
    _model = null;
    _banned.clear();
  }
}

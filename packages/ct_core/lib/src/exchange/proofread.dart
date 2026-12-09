/// Proofreading by a second chat (the owner's idea, 2026-12-09): the
/// originals and the finished translation go to another chat, which answers
/// only with corrections by label; the user takes them one by one. New in
/// this project.
library;

import 'exchange_answer.dart';
import 'exchange_settings.dart';
import 'glossary.dart';

/// One correction of the proofreading chat.
class ProofreadFix {
  const ProofreadFix(this.item, this.translation, {this.why = ''});

  /// The piece it is for (with the translation it has now).
  final ExchangeItem item;

  /// The corrected translation.
  final String translation;

  /// Why, as the chat said (after `//`); may be empty.
  final String why;
}

/// The instructions for proofreading [items] (pieces with a translation).
String proofreadPrompt(
  List<ExchangeItem> items, {
  required String sourceLanguage,
  required String targetLanguage,
  String glossary = '',
  String extraContext = '',
}) {
  final source = sourceLanguage == 'Auto' ? 'the original language' : sourceLanguage;
  final words = Glossary.parse(glossary).forPrompt(texts: [for (final i in items) i.text]);
  String one(String s) => s.replaceAll(RegExp(r'\s*\n\s*'), ' ').trim();
  return '${['You are a proofreader of a comic translated from $source into $targetLanguage. Each line below is a label, '
      'the original, $defaultExchangeSeparator and the translation.', 'Check every translation: wrong meaning, grammar and spelling, unnatural wording, names translated differently '
      'in different lines, the wrong gender or form of address.', 'Answer ONLY for the lines that need a correction, one line each: the label, then the whole corrected '
      'translation, then // and a short reason. Example: [01-003] Corrected text // wrong gender', 'Write nothing about the lines that are good. If all of them are good, answer: OK', if (extraContext.trim().isNotEmpty) 'About the comic: ${extraContext.trim()}', if (words.isNotEmpty) words, '', for (final i in items) '${i.label} ${one(i.text)} $defaultExchangeSeparator ${one(i.translation)}'].join('\n')}\n';
}

/// The corrections in [answer] for [items]: labels it does not know, and
/// "corrections" that change nothing, are left out.
List<ProofreadFix> parseProofread(String answer, List<ExchangeItem> items) {
  final byLabel = {for (final i in items) i.label: i};
  final parsed = parseExchangeAnswer(answer, ExchangeMode.translate);
  final fixes = <ProofreadFix>[];
  for (final MapEntry(key: label, value: reply) in parsed.replies.entries) {
    final item = byLabel[label];
    var text = reply.translation?.trim() ?? '';
    if (item == null || text.isEmpty) continue;
    // Chats like to write the original again: `original --> corrected`.
    final arrow = text.indexOf(defaultExchangeSeparator);
    if (arrow >= 0) text = text.substring(arrow + defaultExchangeSeparator.length).trim();
    // `corrected // why`: the reason is not part of the translation.
    final cut = text.indexOf(' //');
    final translation = (cut < 0 ? text : text.substring(0, cut)).trim();
    final why = cut < 0 ? '' : text.substring(cut + 3).trim();
    if (translation.isEmpty || translation == item.translation.trim()) continue;
    fixes.add(ProofreadFix(item, translation, why: why));
  }
  return fixes;
}

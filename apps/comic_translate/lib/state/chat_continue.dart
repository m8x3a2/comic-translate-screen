/// "Continue in a new chat" (the owner's idea, 2026-12-07): when a chat's
/// conversation grows too long or another model is wanted, a short package
/// carries what the old chat knew into a new one: the names and terms of
/// the glossary, the last lines translated (to keep the tone and the forms
/// of address) and, if the user asked the old chat for it, its own summary.
/// The user reads and edits it before copying.
library;

import 'package:ct_core/ct_core.dart';

import 'workspace.dart';

/// The words of the package, in the language of the window.
class ChatContinueWords {
  const ChatContinueWords({
    required this.lead,
    required this.glossary,
    required this.lines,
    required this.summary,
    required this.end,
  });

  /// "This continues the translation of a comic from {source} into {target}…"
  final String lead;

  /// The heading of the names and terms.
  final String glossary;

  /// The heading of the last lines.
  final String lines;

  /// The heading of the old chat's summary.
  final String summary;

  /// The closing line ("Answer "ready" and wait for the pages").
  final String end;
}

/// The package for a new chat before the pages [requestIds]: the glossary
/// of [ws], up to [lineCount] translated lines of the pages before the first
/// of them (the closest last), and [summary] when the user pasted one.
String chatContinuePackage(
  WorkspaceState ws,
  List<String> requestIds,
  ChatContinueWords words, {
  int lineCount = 30,
  String summary = '',
}) {
  final first = ws.pages.indexWhere((p) => requestIds.contains(p.id));
  final before = first < 0 ? ws.pages : ws.pages.sublist(0, first);
  final lines = <String>[];
  for (final (i, page) in before.indexed) {
    for (final b in page.blocks) {
      final text = b.text.replaceAll('\n', ' ').trim();
      final translation = b.translation.replaceAll('\n', ' ').trim();
      if (text.isEmpty || translation.isEmpty) continue;
      lines.add('[${'${i + 1}'.padLeft(2, '0')}] $text --> $translation');
    }
  }
  final last = lines.length > lineCount ? lines.sublist(lines.length - lineCount) : lines;
  final glossary = Glossary.parse(ws.glossary).entries;
  return [
    words.lead,
    if (glossary.isNotEmpty) ...['', words.glossary, for (final e in glossary) '- ${e.line}'],
    if (last.isNotEmpty) ...['', words.lines, ...last],
    if (summary.trim().isNotEmpty) ...['', words.summary, summary.trim()],
    '',
    words.end,
  ].join('\n');
}

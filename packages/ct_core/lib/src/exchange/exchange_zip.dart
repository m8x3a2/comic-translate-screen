/// "Make a ZIP" of the exchange window (the owner's idea, 2026-12-07): one
/// file to upload into the chat instead of several, with what the user ticks.
library;

import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import 'exchange_files.dart';

/// What can go into the ZIP.
enum ExchangeZipPart {
  /// The instructions (`prompt.txt`).
  prompt,

  /// The lines of the pieces (`ALL.txt`): where the answer goes back.
  text,

  /// The sheets of cut-outs (or the single cut-outs).
  pictures,

  /// Whole pages with the labels, when they were made.
  pages;

  static Set<ExchangeZipPart> parse(Object? json) {
    if (json is! List) return defaultExchangeZipParts;
    return {
      for (final name in json.whereType<String>())
        for (final v in values)
          if (v.name == name) v,
    };
  }
}

const defaultExchangeZipParts = {ExchangeZipPart.prompt, ExchangeZipPart.pictures, ExchangeZipPart.pages};

/// The files of [export] (names in its folder) for [parts], in order.
List<String> exchangeZipFiles(ExchangeExport export, Set<ExchangeZipPart> parts) => [
  if (parts.contains(ExchangeZipPart.prompt)) exchangePromptName,
  if (parts.contains(ExchangeZipPart.text) && File(p.join(export.dir, exchangeAllName)).existsSync()) exchangeAllName,
  if (parts.contains(ExchangeZipPart.pages)) ...export.contexts,
  if (parts.contains(ExchangeZipPart.pictures)) ...(export.sheets.isNotEmpty ? export.sheets : export.crops),
];

/// Writes the ZIP of [parts] of [export] next to its files (`chat.zip`);
/// [prompt] is the instructions as the window shows them (edited, perhaps).
/// Returns the file; null when nothing was ticked.
Future<File?> writeExchangeZip(ExchangeExport export, Set<ExchangeZipPart> parts, {String? prompt}) async {
  final files = exchangeZipFiles(export, parts);
  if (files.isEmpty) return null;
  if (prompt != null && parts.contains(ExchangeZipPart.prompt)) {
    await File(p.join(export.dir, exchangePromptName)).writeAsString(prompt, flush: true);
  }
  final archive = Archive();
  for (final name in files) {
    final bytes = await File(p.join(export.dir, name)).readAsBytes();
    // Forward slashes inside a ZIP (a cut-out may sit in crops/).
    archive.addFile(ArchiveFile(name.replaceAll(r'\', '/'), bytes.length, bytes));
  }
  final out = File(p.join(export.dir, exchangeZipName));
  await out.writeAsBytes(ZipEncoder().encode(archive), flush: true);
  return out;
}

const exchangeZipName = 'chat.zip';

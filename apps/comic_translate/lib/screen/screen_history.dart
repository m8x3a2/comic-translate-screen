/// What the Screen Translator read and translated, kept on this computer
/// (the owner's wish of 2026-11-20: a history of the screen's translations,
/// in the settings). One JSON line per reading in `screen_history.jsonl`;
/// the oldest go when there are more than [maxEntries].
library;

import 'dart:convert';
import 'dart:io';

class ScreenHistoryEntry {
  const ScreenHistoryEntry(this.time, this.text, this.translation);

  final DateTime time;

  /// What was read (empty with "translation only") and its translation.
  final String text;
  final String translation;

  Map<String, Object?> toJson() => {'t': time.toIso8601String(), 'text': text, 'tr': translation};

  static ScreenHistoryEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final time = DateTime.tryParse('${json['t']}');
    final tr = json['tr'];
    if (time == null || tr is! String) return null;
    return ScreenHistoryEntry(time, json['text'] is String ? json['text'] as String : '', tr);
  }
}

class ScreenHistory {
  ScreenHistory(this.file);

  final File file;

  static const maxEntries = 2000;

  /// Adds a reading (the same translation as the last one is not repeated).
  Future<void> add(ScreenHistoryEntry entry) async {
    if (entry.translation.trim().isEmpty) return;
    final all = await read();
    if (all.isNotEmpty && all.last.translation == entry.translation && all.last.text == entry.text) return;
    await file.parent.create(recursive: true);
    if (all.length >= maxEntries) {
      final kept = [...all.skip(all.length - maxEntries + 1), entry];
      await file.writeAsString('${kept.map((e) => jsonEncode(e.toJson())).join('\n')}\n', flush: true);
      return;
    }
    await file.writeAsString('${jsonEncode(entry.toJson())}\n', mode: FileMode.append, flush: true);
  }

  /// Every entry, oldest first (broken lines are skipped).
  Future<List<ScreenHistoryEntry>> read() async {
    if (!await file.exists()) return const [];
    final out = <ScreenHistoryEntry>[];
    for (final line in await file.readAsLines()) {
      if (line.trim().isEmpty) continue;
      try {
        final e = ScreenHistoryEntry.fromJson(jsonDecode(line));
        if (e != null) out.add(e);
      } on FormatException {
        // A line cut by a crash: skipped.
      }
    }
    return out;
  }

  Future<void> clear() async {
    if (await file.exists()) await file.delete();
  }
}

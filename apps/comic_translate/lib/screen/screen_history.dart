/// What the Screen Translator read and translated, kept on this computer
/// (the owner's wish of 2026-11-20: a history of the screen's translations,
/// in the settings). One JSON line per reading in `screen_history.jsonl`;
/// the oldest go when there are more than [maxEntries].
library;

import 'dart:convert';
import 'dart:io';

class ScreenHistoryEntry {
  const ScreenHistoryEntry(this.time, this.text, this.translation, {this.error = ''});

  final DateTime time;

  /// What was read (empty with "translation only") and its translation.
  final String text;
  final String translation;

  /// What went wrong, for a reading that failed (no translation then).
  final String error;

  Map<String, Object?> toJson() => {
    't': time.toIso8601String(),
    'text': text,
    'tr': translation,
    if (error.isNotEmpty) 'err': error,
  };

  static ScreenHistoryEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final time = DateTime.tryParse('${json['t']}');
    final tr = json['tr'];
    final err = json['err'] is String ? json['err'] as String : '';
    if (time == null || (tr is! String && err.isEmpty)) return null;
    return ScreenHistoryEntry(
      time,
      json['text'] is String ? json['text'] as String : '',
      tr is String ? tr : '',
      error: err,
    );
  }
}

class ScreenHistory {
  ScreenHistory(this.file);

  final File file;

  /// The newest kept (older ones go).
  static const maxEntries = 2000;

  /// Lines over [maxEntries] the file may hold before it is cut back: it is
  /// written anew once per this many readings, not at every one.
  static const slack = 200;

  /// One change of a file at a time, whichever [ScreenHistory] makes it (the
  /// screen adds a reading of each frame, the settings read and clear it):
  /// two readings at once lost one of them at the limit, and a clearing
  /// while one was added brought the old history back (2026-11-28).
  static final _queues = <String, Future<void>>{};

  /// What is known of each file without reading it again: its lines, its
  /// last entry and its length after our last write (another length: it was
  /// changed elsewhere, and is read again).
  static final _known = <String, ({int lines, ScreenHistoryEntry? last, int length})>{};

  Future<T> _locked<T>(Future<T> Function() action) {
    final key = file.absolute.path;
    final result = (_queues[key] ?? Future<void>.value()).then((_) => action());
    _queues[key] = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  /// Adds a reading (the same translation as the last one is not repeated).
  Future<void> add(ScreenHistoryEntry entry) {
    if (entry.translation.trim().isEmpty && entry.error.trim().isEmpty) return Future.value();
    return _locked(() async {
      final key = file.absolute.path;
      final exists = await file.exists();
      final length = exists ? await file.length() : 0;
      var known = _known[key];
      if (known == null || known.length != length) {
        final all = exists ? await _read() : const <ScreenHistoryEntry>[];
        known = (lines: all.length, last: all.isEmpty ? null : all.last, length: length);
      }
      final last = known.last;
      if (last != null &&
          last.translation == entry.translation &&
          last.text == entry.text &&
          last.error == entry.error) {
        _known[key] = known;
        return;
      }
      await file.parent.create(recursive: true);
      if (known.lines + 1 > maxEntries + slack) {
        final all = await _read();
        final kept = [...all.skip(all.length - maxEntries + 1), entry];
        await file.writeAsString('${kept.map((e) => jsonEncode(e.toJson())).join('\n')}\n', flush: true);
        _known[key] = (lines: kept.length, last: entry, length: await file.length());
        return;
      }
      // A last line cut short (a crash while writing) stays apart.
      final cut = length > 0 && await _lastByte() != 0x0A;
      await file.writeAsString('${cut ? '\n' : ''}${jsonEncode(entry.toJson())}\n', mode: FileMode.append, flush: true);
      _known[key] = (lines: known.lines + 1, last: entry, length: await file.length());
    });
  }

  Future<int> _lastByte() async {
    final raf = await file.open();
    try {
      await raf.setPosition(await raf.length() - 1);
      return await raf.readByte();
    } finally {
      await raf.close();
    }
  }

  /// The newest [maxEntries] entries, oldest first (broken lines are
  /// skipped).
  Future<List<ScreenHistoryEntry>> read() => _locked(() async {
    final all = await _read();
    return all.length > maxEntries ? all.sublist(all.length - maxEntries) : all;
  });

  Future<List<ScreenHistoryEntry>> _read() async {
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

  /// Every entry away; [alsoFiles]: other files of what the screen saw (the
  /// picture of the last frame that showed nothing) go with them.
  Future<void> clear({List<File> alsoFiles = const []}) => _locked(() async {
    if (await file.exists()) await file.delete();
    _known.remove(file.absolute.path);
    for (final f in alsoFiles) {
      if (await f.exists()) await f.delete();
    }
  });
}

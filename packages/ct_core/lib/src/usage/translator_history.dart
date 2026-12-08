/// The last requests to translators over the network, as they went and came
/// back (the owner's idea): to see how the model really answers. Kept in
/// `translator_history.json` in the data folder, the last [TranslatorHistory.keep]
/// requests; never the key. The pictures sent only when the user keeps them
/// ([TranslatorHistory.keepPictures], the owner's idea of 2026-12-09: to see
/// which part of the picture the model got when a translation is wrong), in
/// `sent_pictures` beside the file, as long as their requests are kept. Not
/// in the original.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../diagnostics/redactor.dart';

/// One request to a translator.
class HistoryEntry {
  const HistoryEntry({
    required this.time,
    required this.plugin,
    required this.host,
    required this.model,
    this.page = '',
    this.again = false,
    this.ms = 0,
    this.sent = '',
    this.image = false,
    this.reply = '',
    this.blocks = 0,
    this.warnings = const [],
    this.error = '',
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.cost,
    this.pictures = const [],
    this.takePictures,
  });

  final DateTime time;
  final String plugin;
  final String host;
  final String model;

  /// The page's name.
  final String page;

  /// The second request, for the bubbles the first answer had nothing for.
  final bool again;

  /// How long the answer took.
  final int ms;

  /// The messages as sent (instructions and text), one after another.
  final String sent;

  /// The page image went along (the picture itself is not kept).
  final bool image;

  /// The model's answer as it came, before it was read.
  final String reply;

  /// Bubbles sent.
  final int blocks;

  /// What reading the answer found wrong (missing bubbles, ...).
  final List<String> warnings;

  /// Why the request failed; empty: it was answered.
  final String error;
  final int inputTokens;
  final int outputTokens;

  /// What the service charged (US dollars on OpenRouter); null: not said.
  final double? cost;

  /// The pictures sent, as kept: file names in [TranslatorHistory.picturesDir],
  /// in the order they went.
  final List<String> pictures;

  /// The pictures of the request as they went (bytes and file extension),
  /// asked only when they are kept; not written to the file.
  final List<({List<int> bytes, String extension})> Function()? takePictures;

  bool get failed => error.isNotEmpty;

  Map<String, Object?> toJson() => {
    'time': time.toIso8601String(),
    'plugin': plugin,
    'host': host,
    'model': model,
    if (page.isNotEmpty) 'page': page,
    if (again) 'again': true,
    'ms': ms,
    'sent': sent,
    if (image) 'image': true,
    'reply': reply,
    'blocks': blocks,
    if (warnings.isNotEmpty) 'warnings': warnings,
    if (error.isNotEmpty) 'error': error,
    if (inputTokens > 0) 'input_tokens': inputTokens,
    if (outputTokens > 0) 'output_tokens': outputTokens,
    if (cost != null) 'cost': cost,
    if (pictures.isNotEmpty) 'pictures': pictures,
  };

  static HistoryEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final time = DateTime.tryParse('${json['time']}');
    if (time == null) return null;
    String text(String key) => json[key] is String ? json[key] as String : '';
    int number(String key) => (json[key] as num?)?.toInt() ?? 0;
    return HistoryEntry(
      time: time,
      plugin: text('plugin'),
      host: text('host'),
      model: text('model'),
      page: text('page'),
      again: json['again'] == true,
      ms: number('ms'),
      sent: text('sent'),
      image: json['image'] == true,
      reply: text('reply'),
      blocks: number('blocks'),
      warnings: [...?(json['warnings'] as List?)?.whereType<String>()],
      error: text('error'),
      inputTokens: number('input_tokens'),
      outputTokens: number('output_tokens'),
      cost: (json['cost'] as num?)?.toDouble(),
      pictures: [...?(json['pictures'] as List?)?.whereType<String>()],
    );
  }
}

/// Where translators put each request ([PluginContext.reportHistory]).
typedef HistorySink = FutureOr<void> Function(HistoryEntry entry);

/// The history in a JSON file: the newest [keep] requests.
class TranslatorHistory {
  TranslatorHistory(this.file, {this.redactor, this.keepPictures = false});

  static const keep = 100;

  final File file;

  /// The pictures sent are kept too ([AppSettings.keepSentPictures]).
  final bool keepPictures;

  /// Where the pictures of the history of [file] are kept.
  static Directory picturesDirOf(File file) => Directory('${file.parent.path}${Platform.pathSeparator}sent_pictures');

  Directory get picturesDir => picturesDirOf(file);

  static var _counter = 0;

  /// Masks keys in what is kept: a server may put the key into its answer
  /// or error message.
  final Redactor? redactor;
  Future<void> _queue = Future.value();

  /// Adds [entry]; the oldest go past [keep]. Never throws: a history that
  /// cannot be written must not fail a translation.
  Future<void> record(HistoryEntry entry) => _queue = _queue.then((_) async {
    try {
      final pictures = keepPictures ? _savePictures(entry) : const <String>[];
      final json = _masked(entry.toJson());
      if (pictures.isNotEmpty) json['pictures'] = pictures;
      final entries = [..._load().map((e) => e.toJson()), json];
      final kept = entries.length > keep ? entries.sublist(entries.length - keep) : entries;
      await file.parent.create(recursive: true);
      // Written next to the file and renamed over it: a reader never sees half
      // a file (the window's worker and `cts` may both write).
      final tmp = File('${file.path}.$pid.tmp');
      await tmp.writeAsString(jsonEncode({'version': 1, 'entries': kept}), flush: true);
      try {
        await tmp.rename(file.path);
      } on FileSystemException {
        if (file.existsSync()) await file.delete();
        await tmp.rename(file.path);
      }
      _dropPictures(kept);
    } on Object {
      // Best effort.
    }
  });

  /// Writes the pictures of [entry]; their names.
  List<String> _savePictures(HistoryEntry entry) {
    final take = entry.takePictures;
    if (take == null) return const [];
    final dir = picturesDir..createSync(recursive: true);
    final stamp = entry.time.toIso8601String().replaceAll(RegExp(r'[^0-9]'), '').substring(0, 17);
    final names = <String>[];
    for (final (i, p) in take().indexed) {
      final name = '$stamp-$pid-${_counter++}-${i + 1}.${p.extension}';
      File('${dir.path}${Platform.pathSeparator}$name').writeAsBytesSync(p.bytes, flush: true);
      names.add(name);
    }
    return names;
  }

  /// The pictures of requests no longer kept go (not those of the last
  /// minute: another writer's entry may not be in the file yet).
  void _dropPictures(List<Map<String, Object?>> kept) {
    final dir = picturesDir;
    if (!dir.existsSync()) return;
    final used = {for (final e in kept) ...?(e['pictures'] as List?)?.whereType<String>()};
    final old = DateTime.now().subtract(const Duration(minutes: 1));
    for (final f in dir.listSync().whereType<File>()) {
      final name = f.uri.pathSegments.last;
      if (used.contains(name)) continue;
      try {
        if (f.lastModifiedSync().isBefore(old)) f.deleteSync();
      } on FileSystemException {
        // Open elsewhere: next time.
      }
    }
  }

  /// [json] of an entry with what came from the server masked (what was sent
  /// never holds the key: it goes in a header).
  Map<String, Object?> _masked(Map<String, Object?> json) {
    final r = redactor;
    if (r == null) return json;
    return {
      for (final MapEntry(:key, :value) in json.entries)
        key: switch (value) {
          final String s when key == 'reply' || key == 'error' => r.redact(s),
          final List<String> list when key == 'warnings' => [for (final s in list) r.redact(s)],
          _ => value,
        },
    };
  }

  /// Newest first.
  Future<List<HistoryEntry>> read() async {
    await _queue;
    return _load().reversed.toList();
  }

  Future<void> clear() => _queue = _queue.then((_) {
    if (file.existsSync()) file.deleteSync();
    if (picturesDir.existsSync()) picturesDir.deleteSync(recursive: true);
  });

  /// Oldest first; a missing or unreadable file is empty.
  List<HistoryEntry> _load() {
    try {
      if (!file.existsSync()) return const [];
      final json = jsonDecode(file.readAsStringSync());
      final list = json is Map ? json['entries'] : null;
      return [for (final e in list is List ? list : const []) ?HistoryEntry.fromJson(e)];
    } on FormatException {
      return const [];
    } on FileSystemException {
      return const [];
    }
  }
}

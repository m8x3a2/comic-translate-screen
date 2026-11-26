import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../app_paths.dart';

/// Where a crash happened, by the module the program stopped in.
enum CrashPlace {
  /// `flutter_windows.dll`: the engine of the window (drawing, accessibility).
  windowEngine,

  /// `onnxruntime*.dll`, DirectML: the engine of the neural networks.
  neuralEngine,

  /// llama.cpp / ggml: the engine of the language models.
  languageModels,

  /// OpenCV (`dartcv`): picture processing.
  pictures,

  /// The program itself (`comic_translate.exe`, `cts.exe`) or the Dart code.
  program,

  /// Windows or another library.
  other,
}

/// One "the program closed last time" record of `crashes` (written by the
/// Windows runner, `windows/runner/crash_guard.cpp`):
/// - [crashed]: `crash-<time>.txt` — the program crashed (code, module,
///   frames);
/// - otherwise `unclean-<start>-<pid>.json` — a session ended without a
///   normal exit and without a recorded crash (closed from outside, power
///   off, out of memory).
class CrashRecord {
  CrashRecord({
    required this.file,
    required this.time,
    required this.crashed,
    this.fields = const {},
    this.frames = const [],
  });

  final File file;

  /// When it crashed ([crashed]), or when the session that ended started.
  final DateTime time;
  final bool crashed;

  /// `kind`, `code`, `name`, `where`, `access`, `version`, `process` … of a
  /// crash; `version`, `started` of an unclean end.
  final Map<String, String> fields;

  /// Module + offset of each frame, the crashing one first.
  final List<String> frames;

  String get id => p.basename(file.path);

  /// `flutter_windows.dll+0x3ff05`.
  String? get where => fields['where'];

  /// `0xC0000005`.
  String? get code => fields['code'];

  /// `access_violation`, `stack_overflow`, `abort` …
  String get name => fields['kind'] == 'abort' ? 'abort' : (fields['name'] ?? 'other');

  String? get version => fields['version'];

  /// The window program (not cts.exe).
  bool get gui => fields['process'] != 'cli';

  CrashPlace get place => placeOf(where);

  static CrashPlace placeOf(String? where) {
    final module = (where ?? '').split('+').first.toLowerCase();
    if (module.isEmpty || module == '?') return CrashPlace.other;
    if (module.startsWith('flutter_windows')) return CrashPlace.windowEngine;
    if (module.startsWith('onnxruntime') || module.startsWith('directml')) return CrashPlace.neuralEngine;
    if (module.startsWith('llama') || module.startsWith('ggml')) return CrashPlace.languageModels;
    if (module.startsWith('dartcv') || module.startsWith('opencv')) return CrashPlace.pictures;
    if (module.startsWith('comic_translate') || module.startsWith('cts.') || module.startsWith('app.so')) {
      return CrashPlace.program;
    }
    return CrashPlace.other;
  }

  /// A short line for the log and the bug report.
  Map<String, Object?> toLog() => {
    'file': id,
    'crashed': crashed,
    'time': time.toIso8601String(),
    if (crashed) 'code': code,
    if (crashed) 'where': where,
    if (crashed) 'name': name,
    if (version != null) 'version': version,
  };
}

/// The records in `crashes`, which of them were already shown, and cleaning.
class CrashRecords {
  CrashRecords(this.paths);

  final AppPaths paths;

  Directory get dir => paths.crashes;
  File get _seenFile => File(p.join(dir.path, 'seen.json'));

  /// How many records (with their minidumps) stay.
  static const keep = 20;

  /// All records, newest first.
  List<CrashRecord> all() {
    if (!dir.existsSync()) return const [];
    final out = <CrashRecord>[];
    for (final f in dir.listSync().whereType<File>()) {
      final name = p.basename(f.path);
      CrashRecord? r;
      try {
        if (name.startsWith('crash-') && name.endsWith('.txt')) r = parseCrash(f, f.readAsStringSync());
        if (name.startsWith('unclean-') && name.endsWith('.json')) r = parseUnclean(f, f.readAsStringSync());
      } on FileSystemException {
        r = null;
      }
      if (r != null) out.add(r);
    }
    out.sort((a, b) => b.time.compareTo(a.time));
    return out;
  }

  /// Records not shown yet (oldest first, as they happened).
  List<CrashRecord> unseen() {
    final seen = _seen();
    return [
      for (final r in all().reversed)
        if (!seen.contains(r.id)) r,
    ];
  }

  void markSeen(Iterable<CrashRecord> records) {
    final seen = _seen()..addAll(records.map((r) => r.id));
    final existing = {for (final r in all()) r.id};
    seen.retainWhere(existing.contains);
    dir.createSync(recursive: true);
    _seenFile.writeAsStringSync(jsonEncode(seen.toList()..sort()));
  }

  /// Keeps the newest [keep] records; older ones go with their `.dmp`.
  void prune() {
    for (final r in all().skip(keep)) {
      for (final f in [r.file, File(p.setExtension(r.file.path, '.dmp'))]) {
        try {
          if (f.existsSync()) f.deleteSync();
        } on FileSystemException {
          // open elsewhere: next time
        }
      }
    }
  }

  Set<String> _seen() {
    try {
      if (!_seenFile.existsSync()) return {};
      return {...(jsonDecode(_seenFile.readAsStringSync()) as List).whereType<String>()};
    } on Object {
      return {};
    }
  }

  /// `crash-20261121-233848.txt`: `key=value` lines, then `frames:` and one
  /// frame per line.
  static CrashRecord parseCrash(File file, String text) {
    final fields = <String, String>{};
    final frames = <String>[];
    var inFrames = false;
    for (final raw in const LineSplitter().convert(text)) {
      final line = raw.trimRight();
      if (line.isEmpty) continue;
      if (line == 'frames:') {
        inFrames = true;
      } else if (inFrames) {
        frames.add(line.trim());
      } else {
        final eq = line.indexOf('=');
        if (eq > 0) fields[line.substring(0, eq)] = line.substring(eq + 1);
      }
    }
    return CrashRecord(
      file: file,
      time: _stampTime(p.basenameWithoutExtension(file.path).substring('crash-'.length)) ?? file.lastModifiedSync(),
      crashed: true,
      fields: fields,
      frames: frames,
    );
  }

  /// `unclean-<start FILETIME>-<pid>.json` with `started` (UTC) and `version`.
  static CrashRecord parseUnclean(File file, String text) {
    final fields = <String, String>{};
    DateTime? started;
    try {
      final json = jsonDecode(text) as Map<String, Object?>;
      for (final e in json.entries) {
        fields[e.key] = '${e.value}';
      }
      started = DateTime.tryParse('${json['started']}')?.toLocal();
    } on Object {
      // a cut file: the name still tells when
    }
    started ??= _fileTime(p.basenameWithoutExtension(file.path).split('-').elementAtOrNull(1));
    return CrashRecord(file: file, time: started ?? file.lastModifiedSync(), crashed: false, fields: fields);
  }

  static DateTime? _stampTime(String stamp) {
    final m = RegExp(r'^(\d{4})(\d{2})(\d{2})-(\d{2})(\d{2})(\d{2})').firstMatch(stamp);
    if (m == null) return null;
    int g(int i) => int.parse(m.group(i)!);
    return DateTime(g(1), g(2), g(3), g(4), g(5), g(6));
  }

  /// Windows FILETIME (100 ns since 1601) → local time.
  static DateTime? _fileTime(String? ticks) {
    final t = int.tryParse(ticks ?? '');
    if (t == null || t == 0) return null;
    return DateTime.utc(1601).add(Duration(microseconds: t ~/ 10)).toLocal();
  }
}

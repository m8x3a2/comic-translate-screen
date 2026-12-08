/// "Export models" (the owner's wish, 2026-12-07): downloaded models in one
/// ZIP, to bring them to another device with "Import from disk" (it finds the
/// files by their checksum) without downloading them again; also a copy of
/// one's own in case a model stops being offered.
library;

import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';

import 'model_catalog.dart';
import 'model_manager.dart';

/// The files of [specs] in [models] to export: (path on disk, name in the
/// ZIP `model-id/file`). Only files in place.
List<(String, String)> modelExportFiles(ModelManager models, List<ModelSpec> specs) => [
  for (final spec in specs)
    for (final f in spec.files)
      if (models.fileOf(spec, f.name).existsSync()) (models.fileOf(spec, f.name).path, '${spec.id}/${f.name}'),
];

/// Writes [files] into the ZIP [out], stored as they are (networks hardly
/// compress, and storing is fast); files of more than 4 GB go as ZIP64. Runs
/// in its own isolate; [onFile] is told how many files are done.
Future<void> writeModelsZip(List<(String, String)> files, String out, {void Function(int done)? onFile}) async {
  final progress = ReceivePort();
  final sub = progress.listen((m) {
    if (m is int) onFile?.call(m);
  });
  try {
    await _zipInIsolate(files, out, progress.sendPort);
  } finally {
    await sub.cancel();
    progress.close();
  }
}

// Kept apart from [writeModelsZip]: a closure sent to an isolate takes along
// everything its function's scope holds, and there [onFile] reaches the
// widgets (the phone's "object is unsendable", 2026-12-08). Here the closure
// sees only plain data.
Future<void> _zipInIsolate(List<(String, String)> files, String out, SendPort send) =>
    Isolate.run(() => _zip(files, out, send));

Future<void> _zip(List<(String, String)> files, String out, SendPort send) async {
  final part = '$out.part';
  final zip = ZipFileEncoder()..create(part, level: ZipFileEncoder.store);
  try {
    for (final (i, (path, name)) in files.indexed) {
      await zip.addFile(File(path), name, ZipFileEncoder.store);
      send.send(i + 1);
    }
  } finally {
    await zip.close();
  }
  final target = File(out);
  if (target.existsSync()) await target.delete();
  await File(part).rename(out);
}

/// A file name for the export: `models-<ids>.zip` (shortened).
String modelExportName(List<ModelSpec> specs) {
  final ids = specs.map((s) => s.id).join('+');
  return 'models-${ids.length > 60 ? '${specs.length}' : ids}.zip';
}

/// Total bytes of [files].
int modelExportBytes(List<(String, String)> files) => files.fold(0, (a, f) => a + File(f.$1).lengthSync());

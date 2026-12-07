// The offline translator runs in an isolate: only plain data may go there.
// The app's model manager writes its log into an open file, which no isolate
// takes ("object is unsendable", the phone's report of 2026-12-07).

import 'dart:io';

import 'package:comic_translate/state/dictionary.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the offline check with the app\'s own manager (a log in a file): nothing unsendable', () async {
    final dir = Directory.systemTemp.createTempSync('cts_offline_iso_');
    final sink = JsonlFileSink(File('${dir.path}/app.jsonl'), Redactor());
    try {
      final models = ModelManager(Directory('${dir.path}/models'), log: EventLog([sink]));
      // The files of the model in place (empty, of the right size, marked as
      // checked): it counts as installed, then fails to load, as it should.
      final spec = opusMtBigModels['English']!.$1;
      for (final f in spec.files) {
        final file = models.fileOf(spec, f.name)..parent.createSync(recursive: true);
        final raf = file.openSync(mode: FileMode.write)..truncateSync(f.size);
        raf.closeSync();
        final stat = file.statSync();
        File('${file.path}.verified').writeAsStringSync('${f.sha256} ${stat.size} ${stat.modified.millisecondsSinceEpoch}');
      }
      expect(await models.status(spec), ModelStatus.installed);
      Object? error;
      try {
        await translateOffline(models, 'hello');
      } catch (e) {
        error = e;
      }
      expect('$error', isNot(contains('unsendable')));
    } finally {
      await sink.close();
      dir.deleteSync(recursive: true);
    }
  });
}

// "Export models": the ZIP made here is what "Import from disk" takes back.

import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:ct_core/ct_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  test('exported models import into an empty folder as installed, nothing missing', () async {
    final tmp = Directory.systemTemp.createTempSync('ct_export_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final a = Uint8List.fromList(List.generate(70000, (i) => (i * 7) & 0xff));
    final b = Uint8List.fromList(List.generate(1234, (i) => (i * 13) & 0xff));
    final spec = ModelSpec(
      id: 'two-files',
      displayName: 'Two files',
      purpose: 'tests',
      license: 'MIT',
      homepage: 'https://example.com',
      files: [
        ModelFile(name: 'a.onnx', url: 'https://example.com/a', sha256: sha256.convert(a).toString(), size: a.length),
        ModelFile(name: 'b.json', url: 'https://example.com/b', sha256: sha256.convert(b).toString(), size: b.length),
      ],
    );
    final here = ModelManager(Directory(p.join(tmp.path, 'here')));
    await here.importFiles([
      (File(p.join(tmp.path, 'a.onnx'))..writeAsBytesSync(a)).path,
      (File(p.join(tmp.path, 'b.json'))..writeAsBytesSync(b)).path,
    ], catalog: [spec]);
    expect(await here.status(spec), ModelStatus.installed);

    final files = modelExportFiles(here, [spec]);
    expect([for (final f in files) f.$2], ['two-files/a.onnx', 'two-files/b.json']);
    expect(modelExportBytes(files), a.length + b.length);
    final zip = p.join(tmp.path, modelExportName([spec]));
    final done = <int>[];
    await writeModelsZip(files, zip, onFile: done.add);
    expect(done, [1, 2]);
    expect(File('$zip.part').existsSync(), isFalse);

    final there = ModelManager(Directory(p.join(tmp.path, 'there')));
    final results = await there.importFiles([zip], catalog: [spec]);
    expect(results.where((r) => r.imported), hasLength(2));
    expect(await there.status(spec), ModelStatus.installed);
  });
}

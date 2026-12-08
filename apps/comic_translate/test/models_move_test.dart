// Models moved to a folder a file manager shows, and back (2026-12-08).

import 'dart:io';

import 'package:comic_translate/services/models_move.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('every file goes, in the same places; the old folders are left empty and removed', () async {
    final tmp = Directory.systemTemp.createTempSync('cts_move_');
    addTearDown(() => tmp.deleteSync(recursive: true));
    final from = Directory(p.join(tmp.path, 'app', 'models'));
    File(p.join(from.path, 'a', 'model.onnx'))
      ..createSync(recursive: true)
      ..writeAsBytesSync([1, 2, 3]);
    File(p.join(from.path, 'custom', 'Mine.gguf'))
      ..createSync(recursive: true)
      ..writeAsBytesSync([4]);
    final to = Directory(p.join(tmp.path, 'shared', 'ComicTranslateScreen', 'models'));
    final told = <(int, int)>[];
    await moveModels(from, to, onFile: (d, t) => told.add((d, t)));
    expect(File(p.join(to.path, 'a', 'model.onnx')).readAsBytesSync(), [1, 2, 3]);
    expect(File(p.join(to.path, 'custom', 'Mine.gguf')).readAsBytesSync(), [4]);
    expect(told, [(1, 2), (2, 2)]);
    expect(from.listSync(recursive: true), isEmpty);
    // Back again; the same folder does nothing.
    await moveModels(to, from);
    expect(File(p.join(from.path, 'a', 'model.onnx')).existsSync(), isTrue);
    await moveModels(from, from);
    expect(File(p.join(from.path, 'a', 'model.onnx')).existsSync(), isTrue);
  });
}

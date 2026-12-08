// "Own model" is picked from the files on the device (2026-12-08): the GGUF
// files imported, and a model no longer offered that is still downloaded.

import 'dart:io';

import 'package:comic_translate/ui/settings/own_models.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  test('own models: imported ones by name, a retired download by its path', () {
    final dir = Directory.systemTemp.createTempSync('cts_own_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final models = ModelManager(Directory(p.join(dir.path, 'models')));
    expect(ownModelChoices(models), isEmpty);
    models.customDir.createSync(recursive: true);
    File(p.join(models.customDir.path, 'Mine.Q4_K_M.gguf')).writeAsBytesSync([...'GGUF'.codeUnits, 3, 0, 0, 0]);
    final retired = models.fileOf(ModelCatalog.uncensoredHigh, ModelCatalog.uncensoredHigh.files.first.name)
      ..createSync(recursive: true)
      ..writeAsBytesSync([...'GGUF'.codeUnits, 3, 0, 0, 0, 9]);
    final choices = ownModelChoices(models);
    expect([for (final c in choices) c.$1], ['Mine.Q4_K_M.gguf', retired.path]);
    expect(choices.last.$2, ModelCatalog.uncensoredHigh.displayName);
    expect(choices.last.$3, 9);
  });
}

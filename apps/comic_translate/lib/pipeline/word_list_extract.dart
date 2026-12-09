/// Android keeps the assets inside the APK: the word list, read by path in
/// the workers, is copied out once into the program's folder (again when
/// the program brings another one).
library;

import 'dart:io';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path/path.dart' as p;

import 'word_list.dart';

/// Copies the word list into [dir] when it is not there yet or differs in
/// size, and makes it the one this isolate reads ([wordListFile]). Errors
/// leave the levels off, as before (logged by the caller).
Future<void> extractWordList(Directory dir) async {
  final data = await rootBundle.load(wordListAsset);
  final file = File(p.join(dir.path, p.basename(wordListAsset)));
  if (!file.existsSync() || file.lengthSync() != data.lengthInBytes) {
    await dir.create(recursive: true);
    final tmp = File('${file.path}.part');
    await tmp.writeAsBytes(data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes), flush: true);
    await tmp.rename(file.path);
  }
  wordListFile = file.path;
}

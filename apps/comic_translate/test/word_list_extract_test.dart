// Android keeps the assets inside the APK: the word list of the recognition
// levels is copied out and handed to the workers (the phone, 2026-12-09:
// "High" read as "Simple" because the list was not found).

import 'dart:io';

import 'package:comic_translate/pipeline/page_pipeline.dart';
import 'package:comic_translate/pipeline/pipeline_worker.dart';
import 'package:comic_translate/pipeline/word_list.dart';
import 'package:comic_translate/pipeline/word_list_extract.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('copied once, read by this isolate and given to the workers', () async {
    final dir = Directory.systemTemp.createTempSync('cts_word_list_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final before = wordListFile;
    addTearDown(() => wordListFile = before);

    await extractWordList(dir);
    final file = File(p.join(dir.path, 'en_words.txt'));
    expect(wordListFile, file.path);
    expect(file.lengthSync(), File(wordListAsset).lengthSync());
    // A second start leaves the copy as it is.
    final made = file.lastModifiedSync();
    await extractWordList(dir);
    expect(file.lastModifiedSync(), made);

    // A worker set up now gets the copy.
    final spec = PipelineSpec(
      settings: AppSettings(),
      sourceLanguage: 'English',
      targetLanguage: 'Russian',
      translatorId: 'mock',
      useGpu: false,
      configs: const {},
    );
    expect(WorkerSetup(spec: spec, modelsDir: dir.path).wordList, file.path);
  });
}

// The history of requests to translators: the newest 100, kept on disk,
// cleared on request; reporting never fails a translation.

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('ct_history_'));
  tearDown(() => tmp.deleteSync(recursive: true));

  HistoryEntry entry(int n, {String error = ''}) => HistoryEntry(
    time: DateTime(2026, 10, 25, 12, 0, n),
    plugin: 'openrouter',
    host: 'openrouter.ai',
    model: 'm',
    page: 'p$n.png',
    ms: 1200,
    sent: 'system: translate\nuser: {"block_0": "Hi"}',
    image: n.isEven,
    reply: '{"block_0": "Привет"}',
    blocks: 1,
    warnings: n == 3 ? ['block_1 missing'] : const [],
    error: error,
    inputTokens: 10,
    outputTokens: 5,
    cost: 0.0001,
  );

  test('the newest first, at most 100, everything back as written', () async {
    final history = TranslatorHistory(File(p.join(tmp.path, 'translator_history.json')));
    for (var n = 0; n < 105; n++) {
      unawaited(history.record(entry(n, error: n == 104 ? 'the key was refused' : '')));
    }
    final read = await history.read();
    expect(read.length, TranslatorHistory.keep);
    expect([read.first.page, read.last.page], ['p104.png', 'p5.png']);
    expect((read.first.failed, read.first.error), (true, 'the key was refused'));
    final back = read.firstWhere((e) => e.page == 'p6.png');
    expect(
      (back.image, back.sent, back.reply, back.inputTokens, back.outputTokens, back.cost, back.ms),
      (true, 'system: translate\nuser: {"block_0": "Hi"}', '{"block_0": "Привет"}', 10, 5, 0.0001, 1200),
    );

    // Another program (cts) reads the same file.
    expect((await TranslatorHistory(history.file).read()).length, 100);
    await history.clear();
    expect(await history.read(), isEmpty);
  });

  test('a key the server put into its answer or error is masked in the file', () async {
    const key = 'my-own-server-key-123456';
    final history = TranslatorHistory(
      File(p.join(tmp.path, 'translator_history.json')),
      redactor: Redactor(secrets: [key]),
    );
    await history.record(entry(1, error: 'Incorrect API key provided: $key'));
    await history.record(
      HistoryEntry(
        time: DateTime(2026, 11, 5),
        plugin: 'openai_compatible',
        host: 'example.com',
        model: 'm',
        ms: 1,
        sent: 'Hi',
        reply: 'echo $key',
        blocks: 1,
        warnings: const ['cut: $key'],
      ),
    );
    expect(history.file.readAsStringSync(), isNot(contains(key)));
    final read = await history.read();
    expect([read.first.reply, read.first.warnings.single, read.last.error], everyElement(contains(Redactor.mask)));
  });

  test('a broken file is an empty history; reporting never throws', () async {
    final file = File(p.join(tmp.path, 'translator_history.json'))..writeAsStringSync('{broken');
    expect(await TranslatorHistory(file).read(), isEmpty);
    final context = PluginContext(
      log: EventLog.silent(),
      onHistory: (_) => throw const FileSystemException('disk full'),
    );
    await context.reportHistory(entry(1));
    final kept = <HistoryEntry>[];
    await PluginContext(log: EventLog.silent(), onHistory: kept.add).forPage('p1').reportHistory(entry(2));
    expect(kept.single.page, 'p2.png');
  });

  // The owner's idea of 2026-12-09: the pictures that went, to see why a
  // translation is wrong; off by default, gone with their requests.
  group('pictures sent', () {
    HistoryEntry withPicture(int n) => HistoryEntry(
      time: DateTime(2026, 12, 9, 12, 0, n % 60),
      plugin: 'openai_compatible_ocr',
      host: 'api.deepseek.com',
      model: 'm',
      page: 'screen$n',
      image: true,
      takePictures: () => [
        (bytes: [n, 1, 2, 3], extension: 'png'),
      ],
    );

    test('kept only when asked; the entry names its files', () async {
      final off = TranslatorHistory(File(p.join(tmp.path, 'off', 'h.json')));
      await off.record(withPicture(1));
      expect(off.picturesDir.existsSync(), isFalse);
      expect((await off.read()).single.pictures, isEmpty);

      final on = TranslatorHistory(File(p.join(tmp.path, 'on', 'h.json')), keepPictures: true);
      await on.record(withPicture(2));
      final names = (await on.read()).single.pictures;
      expect(names, hasLength(1));
      expect(names.single, endsWith('-1.png'));
      expect(File(p.join(on.picturesDir.path, names.single)).readAsBytesSync(), [2, 1, 2, 3]);
    });

    test('the pictures of requests no longer kept go; "Clear" takes them all', () async {
      final h = TranslatorHistory(File(p.join(tmp.path, 'h.json')), keepPictures: true);
      await h.record(withPicture(0));
      final first = File(p.join(h.picturesDir.path, (await h.read()).single.pictures.single));
      // Written long ago: another writer's newest are left for a minute.
      first.setLastModifiedSync(DateTime.now().subtract(const Duration(minutes: 5)));
      for (var n = 1; n <= TranslatorHistory.keep; n++) {
        await h.record(withPicture(n));
      }
      expect(first.existsSync(), isFalse, reason: 'its request is no longer kept');
      expect(h.picturesDir.listSync(), hasLength(TranslatorHistory.keep));
      await h.clear();
      expect(h.picturesDir.existsSync(), isFalse);
    });
  });

}

void unawaited(Future<void> _) {}

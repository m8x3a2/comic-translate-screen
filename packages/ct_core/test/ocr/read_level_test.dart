import 'package:ct_core/ct_core.dart';
import 'package:test/test.dart';

/// "the" is very common; "potion" and "grateful" are common enough;
/// "zyxt" is not (Zipf below 2.5 for a total of about 10^9.4 words).
const _list =
    'the 1000000000\nyou 500000000\nbe 500000000\nshould 400000000\npotion 1000\ngrateful 2000\n'
    'dad 3000\nzyxt 1\n';

/// Reads every block as the next of [texts] and remembers what it was given.
class _Ocr implements OcrEngine {
  _Ocr(this.id, this.texts);

  final String id;
  final List<String> texts;
  final read = <List<String>>[];

  @override
  PluginInfo get info => PluginInfo(id: id, displayName: id, kind: PluginKind.ocr, privacy: Privacy.local);

  @override
  Future<void> recognize(
    RgbImage image,
    List<TextBlock> blocks, {
    required String sourceLanguage,
    required PluginContext context,
  }) async {
    read.add([for (final b in blocks) b.text]);
    for (final (i, b) in blocks.indexed) {
      b
        ..text = texts[i]
        ..texts = [texts[i]];
    }
  }

  @override
  Future<void> dispose() async {}
}

class _Failing extends _Ocr {
  _Failing() : super('vlm', const []);

  @override
  Future<void> recognize(
    RgbImage image,
    List<TextBlock> blocks, {
    required String sourceLanguage,
    required PluginContext context,
  }) async => throw StateError('out of memory');
}

class _CjkOcr extends _Ocr implements CjkOcrRetry {
  _CjkOcr(List<String> texts) : super('default', texts);

  final retried = <String>[];

  @override
  Future<Set<TextBlock>> retryCjk(
    RgbImage image,
    List<TextBlock> blocks,
    String sourceLanguage,
    PluginContext context,
  ) async {
    retried.add(sourceLanguage);
    return {
      for (final b in blocks)
        if (b.text.endsWith('?')) b,
    };
  }
}

TextBlock _block() => TextBlock(xyxy: const BBox(0, 0, 10, 10));

final _context = PluginContext(log: EventLog.silent());
final _image = RgbImage.filled(10, 10, 255, 255, 255);

void main() {
  final words = EnglishWords.parse(_list);

  test('common words by word frequency', () {
    expect(words.isWord('THE'), isTrue);
    expect(words.isWord('Potion'), isTrue);
    expect(words.isWord('zyxt'), isFalse);
    expect(words.isWord('a'), isTrue);
    expect(words.isWord('x'), isFalse);
    expect(words.isWord('42'), isTrue);
    expect(words.isWord('T2E'), isFalse);
    expect(words.isWord("DON'T"), isTrue, reason: 'contraction');
    expect(words.isWord("DAD'S"), isTrue, reason: 'word + suffix');
    expect(words.isWord("ZYXT'S"), isFalse);
  });

  test('score: share of words, more words win a tie', () {
    expect(words.score('YOU SHOULD BE GRATEFUL!!'), closeTo(1.004, 1e-9));
    expect(words.score('YOU SHOULD BE GRATE-FUL!!'), closeTo(0.754, 1e-9), reason: '"GRATE" and "FUL" are not words');
    expect(words.score('...'), 0);
    expect(words.doubtful(''), isTrue);
    expect(words.doubtful('YOU SHOULD BE GRATEFUL!!'), isFalse);
    expect(words.doubtful('YOU SHOULD ZYXT'), isTrue);
  });

  test('medium: the reading with more words wins, the first one on a tie', () async {
    final base = _Ocr('ppocr', ['YOU SHOULD ZYXT', 'THE POTION', '']);
    final second = _Ocr('second', ['YOU SHOULD BE', 'THE POTION!', 'DAD']);
    final ocr = LeveledOcr(base, ReadLevel.medium, words, second: second);
    final blocks = [_block(), _block(), _block()];
    await ocr.recognize(_image, blocks, sourceLanguage: 'English', context: _context);
    expect([for (final b in blocks) b.text], ['YOU SHOULD BE', 'THE POTION', 'DAD']);
    expect(blocks[0].texts, ['YOU SHOULD BE']);
  });

  test('high: the slow reader reads blocks either reader is unsure of; an empty reading is not taken', () async {
    final base = _Ocr('ppocr', ['YOU SHOULD ZYXT', 'THE POTION', 'ZYXT', 'YOU', 'THE']);
    final second = _Ocr('second', ['THE', 'THE POTION', 'ZYXT', 'ZYXT YOU', 'THE']);
    final vlm = _Ocr('vlm', ['YOU SHOULD BE', '', 'YOU!']);
    final ocr = LeveledOcr(base, ReadLevel.high, words, second: second, vlm: vlm);
    final blocks = [for (var i = 0; i < 5; i++) _block()];
    await ocr.recognize(_image, blocks, sourceLanguage: 'English', context: _context);
    expect(vlm.read.single, ['THE', 'ZYXT', 'YOU']);
    expect([for (final b in blocks) b.text], ['YOU SHOULD BE', 'THE POTION', 'ZYXT', 'YOU!', 'THE']);
  });

  test('ultra: the slow reader reads every block', () async {
    final base = _Ocr('ppocr', ['THE POTION', 'YOU']);
    final vlm = _Ocr('vlm', ['THE POTION!', 'YOU!']);
    final ocr = LeveledOcr(base, ReadLevel.ultra, words, vlm: vlm);
    final blocks = [_block(), _block()];
    await ocr.recognize(_image, blocks, sourceLanguage: 'English', context: _context);
    expect([for (final b in blocks) b.text], ['THE POTION!', 'YOU!']);
  });

  test('a slow reader that fails leaves the fast readings', () async {
    final base = _Ocr('ppocr', ['ZYXT']);
    final ocr = LeveledOcr(base, ReadLevel.ultra, words, vlm: _Failing());
    final blocks = [_block()];
    final sink = MemorySink(Redactor());
    await ocr.recognize(
      _image,
      blocks,
      sourceLanguage: 'English',
      context: PluginContext(log: EventLog([sink])),
    );
    expect(blocks.single.text, 'ZYXT');
    expect(sink.events.singleWhere((e) => e.event == 'ocr_level_used').data, {
      'level': 'simple',
      'language': 'English',
      'blocks': 1,
    });
  });

  test('ultra reports only the blocks that kept a slow reading', () async {
    final sink = MemorySink(Redactor());
    final ocr = LeveledOcr(_Ocr('ppocr', ['THE', 'YOU']), ReadLevel.ultra, words, vlm: _Ocr('vlm', ['THE!', '']));
    await ocr.recognize(
      _image,
      [_block(), _block()],
      sourceLanguage: 'English',
      context: PluginContext(log: EventLog([sink])),
    );
    expect(sink.events.where((e) => e.event == 'ocr_level_used').map((e) => e.data), [
      {'level': 'ultra', 'language': 'English', 'blocks': 1},
      {'level': 'simple', 'language': 'English', 'blocks': 1},
    ]);
  });

  test(
    '"Auto": the Latin blocks of an English page get the readers; a foreign page and other scripts do not',
    () async {
      // As the automatic OCR leaves them: each block with the language of its script.
      Future<List<TextBlock>> read(List<String> base, List<String> langs, _Ocr second) async {
        final blocks = [for (final l in langs) _block()..sourceLang = l];
        final ocr = LeveledOcr(
          _Ocr('default', base),
          ReadLevel.high,
          words,
          second: second,
          vlm: _Ocr('vlm', ['YOU!']),
        );
        await ocr.recognize(_image, blocks, sourceLanguage: Languages.auto, context: _context);
        return blocks;
      }

      final english = _Ocr('second', ['THE POTION', 'YOU SHOULD BE', 'ZYXT CLAP']);
      final page = await read(['THE POTION', 'YOU SHOULD BE', 'ZYXT CLAP', 'ЗЕЛЬЕ'], ['en', 'en', 'en', 'ru'], english);
      expect(english.read.single, hasLength(3), reason: 'the Cyrillic block is not read again');
      expect([for (final b in page) b.text], ['THE POTION', 'YOU SHOULD BE', 'YOU!', 'ЗЕЛЬЕ']);

      final foreign = _Ocr('second', ['THE', 'THE']);
      final french = await read(['ZYXT ZYXT', 'ZYXT POTION'], ['en', 'en'], foreign);
      expect(foreign.read, isEmpty, reason: 'mostly not English: read by the chosen OCR alone');
      expect([for (final b in french) b.text], ['ZYXT ZYXT', 'ZYXT POTION']);
    },
  );

  test('other languages: the chosen OCR alone', () async {
    final base = _Ocr('ppocr', ['ZYXT']);
    final second = _Ocr('second', ['THE']);
    final ocr = LeveledOcr(base, ReadLevel.medium, words, second: second);
    final blocks = [_block()];
    await ocr.recognize(_image, blocks, sourceLanguage: 'French', context: _context);
    expect(blocks.single.text, 'ZYXT');
    expect(second.read, isEmpty);
  });

  test('Medium stops after the CJK check and High sends only doubtful blocks to VL', () async {
    for (final (language, text) in [('Japanese', 'こんにちは'), ('Korean', '안녕'), ('Chinese', '你好')]) {
      final base = _CjkOcr([text, '$text?']);
      final vlm = _Ocr('vlm', ['$text!']);
      final blocks = [_block(), _block()];
      await LeveledOcr(
        base,
        ReadLevel.medium,
        null,
      ).recognize(_image, blocks, sourceLanguage: language, context: _context);
      expect(base.retried, [language]);
      expect(vlm.read, isEmpty);
      expect(blocks.last.text, '$text?');

      await LeveledOcr(
        base,
        ReadLevel.high,
        null,
        vlm: vlm,
      ).recognize(_image, blocks, sourceLanguage: language, context: _context);
      expect(base.retried, [language, language]);
      expect(vlm.read, [
        ['$text?'],
      ]);
      expect(blocks.map((b) => b.text), [text, '$text!']);
    }
  });

  test('Auto routes Japanese, Korean and Chinese to Ultra and leaves other scripts alone', () async {
    final base = _CjkOcr(['あ', '한', '你', 'Привет', 'unknown']);
    final vlm = _Ocr('vlm', ['checked']);
    final blocks = [
      for (final (code, script) in [
        ('ja', 'Japanese_vert'),
        ('ko', 'Hangul'),
        ('zh', 'HanT'),
        ('ru', 'Cyrillic'),
        ('zh', 'Thai'),
      ])
        _block()
          ..sourceLang = code
          ..script = script,
    ];
    await LeveledOcr(
      base,
      ReadLevel.ultra,
      null,
      vlm: vlm,
    ).recognize(_image, blocks, sourceLanguage: Languages.auto, context: _context);
    expect(base.retried, isEmpty);
    expect(vlm.read, [
      ['あ'],
      ['한'],
      ['你'],
    ]);
    expect(blocks.map((b) => b.text), ['checked', 'checked', 'checked', 'Привет', 'unknown']);
  });

  test('editor keeps the first reading and saves a different Index-Translate text', () async {
    final block = _block()..ocrAlternative = '이전';
    final empty = _block();
    final same = _block();
    final blocks = [block, empty, same];
    final base = _CjkOcr(['인공기생체', '', '안녕']);
    await LeveledOcr(
      base,
      ReadLevel.ultra,
      null,
      vlm: _Ocr(indexVisionUltraId, ['인공임신생식', '새 글', '안녕']),
      reviewIndexVision: true,
    ).recognize(_image, blocks, sourceLanguage: 'Korean', context: _context);

    expect(blocks.map((b) => b.text), ['인공기생체', '새 글', '안녕']);
    expect(blocks.map((b) => b.ocrAlternative), ['인공임신생식', null, null]);
    expect(TextBlock.fromJson(block.copy().toJson()).ocrAlternative, '인공임신생식');

    await LeveledOcr(
      base,
      ReadLevel.medium,
      null,
    ).recognize(_image, blocks, sourceLanguage: 'Korean', context: _context);
    expect(block.ocrAlternative, isNull);
  });

  test('settings keep a level per content kind', () {
    final s = AppSettings.fromJson({
      'tools': {'read_level': 'high', 'screen_read_level': 'simple'},
    });
    expect(s.activeReadLevel, ReadLevel.high);
    s.contentKind = ContentKind.screens;
    expect(s.activeReadLevel, ReadLevel.simple);
    expect(AppSettings.fromJson(s.toJson()).screenReadLevel, ReadLevel.simple);
    expect(AppSettings().readLevel, ReadLevel.medium);
    expect(readLevelPlugins(AppSettings(), 'English'), [secondReaderId]);
    expect(readLevelPlugins(AppSettings(), 'Russian'), isEmpty);
    expect(readLevelPlugins(AppSettings()..ocr = 'windows_ocr', 'English'), isEmpty);
  });

  test('Index vision is opt-in and selects the reader of the active level', () {
    final registry = PluginRegistry();
    for (final id in [indexVisionHighId, indexVisionUltraId]) {
      registry.register(
        PluginFactory<OcrEngine>(
          PluginInfo(id: id, displayName: id, kind: PluginKind.reader, privacy: Privacy.local),
          (_, _) async => throw UnimplementedError(),
        ),
      );
    }
    final s = AppSettings()..readLevel = ReadLevel.high;
    expect(readLevelPlugins(s, 'English', registry: registry), [secondReaderId, vlmReaderId]);
    s.indexVisionOcr = true;
    expect(AppSettings.fromJson(s.toJson()).indexVisionOcr, isTrue);
    expect(readLevelPlugins(s, 'English', registry: registry), [secondReaderId, indexVisionHighId]);
    expect(readLevelPlugins(s, 'Japanese', registry: registry), [indexVisionHighId]);
    s.readLevel = ReadLevel.ultra;
    expect(readLevelPlugins(s, Languages.auto, registry: registry), [indexVisionUltraId]);
    expect(readLevelPlugins(s, 'Korean', registry: PluginRegistry()), [vlmReaderId]);
    expect(readLevelPlugins(s, 'Russian', registry: registry), isEmpty);
    s.readLevel = ReadLevel.medium;
    expect(readLevelPlugins(s, 'Chinese', registry: registry), isEmpty);
  });
}

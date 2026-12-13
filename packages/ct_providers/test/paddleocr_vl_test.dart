import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:ct_providers/src/ocr/index_vision.dart';
import 'package:test/test.dart';

void main() {
  test('a loop is cut where it starts, as derep.py of the experiment did', () {
    expect(cutRepeats(List.filled(41, 'Clap').join(' ')), 'Clap Clap Clap Clap');
    expect(
      cutRepeats('Fantastic! ${List.filled(10, 'Clap Clap! clap Clap.').join(' ')}'),
      'Fantastic! Clap Clap! clap',
    );
    const words =
        'one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen '
        'seventeen eighteen nineteen twenty a b c d e';
    expect(cutRepeats(words), words);
    expect(cutRepeats('Hey ${List.filled(20, 'ha ho').join(' ')} '), 'Hey ha ho ha');
    expect(cutRepeats('HALT!!'), 'HALT!!');
  });

  test('letters written again and again without a space are a loop; screams, laughs and words are not', () {
    final junk = 'ayandn.zed ${'PCIA' * 300}PCI';
    expect(letterLoopAt(junk), 11);
    expect(cutRepeats(junk), junk, reason: 'one word: the word loop does not see it');
    expect(letterLoopAt('A${'A' * 80}H!'), -1, reason: 'one letter: a scream');
    expect(letterLoopAt('HAHAHAHAHAHAHAHAHAHA!'), -1, reason: 'a laugh');
    expect(letterLoopAt(List.filled(41, 'Clap').join(' ')), -1, reason: 'words: cutRepeats');
    expect(
      letterLoopAt('The real potion you have all been waiting for: the one which will amaze your neighbors...'),
      -1,
    );
  });

  test('the reading becomes one line without markdown', () {
    expect(cleanVlmText('**YOU SHOULD**\n\nBE GRATEFUL!!\n'), 'YOU SHOULD BE GRATEFUL!!');
    expect(cleanVlmText('<think>hmm</think>```text\nHALT!!\n```'), 'HALT!!');
  });

  test('the prompt of the chat template', () {
    expect(paddleOcrVlPrompt('<m>'), '<|begin_of_sentence|>User: <m>OCR:\nAssistant:\n');
  });

  test('Index-Translate asks for the original language and preserves its punctuation', () {
    final prompt = indexVisionOcrPrompt('<image-marker>');
    expect('<image-marker>'.allMatches(prompt), hasLength(1));
    expect(prompt, contains('Do not translate'));
    expect(prompt, endsWith('<think>\n\n</think>\n\n'));
    expect(indexVisionTranscript('<think>ignored</think>\n```text\nうん…\nカンペキ！\n```'), 'うん… カンペキ！');
    expect(indexVisionTranscript('※ * 真的？'), '※ * 真的？');
    expect(indexVisionTranscript('[NO_TEXT]'), isEmpty);
    expect(indexVisionTranscript('<think>unfinished'), isEmpty);
  });

  test('the slow reader is a reader of the levels, its model in the catalog', () {
    final registry = builtInRegistry();
    expect(registry.info(vlmReaderId).kind, PluginKind.reader);
    expect(registry.info(secondReaderId).kind, PluginKind.reader);
    final models = registry.info(vlmReaderId).requiredModels('Korean');
    expect(models, ['paddleocr-vl-1.8']);
    expect(ModelCatalog.byId(models.single), ModelCatalog.paddleOcrVl);
    expect(ModelCatalog.paddleOcrVl.totalSize, 1817539296);
    expect(ModelCatalog.byId('paddleocr-vl-1.6'), ModelCatalog.paddleOcrVl16);
  });
}

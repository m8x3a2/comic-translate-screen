import 'package:ct_core/ct_core.dart';
import 'package:test/test.dart';

void main() {
  const l13 = ExchangeLabel(1, 3), l14 = ExchangeLabel(1, 4), l21 = ExchangeLabel(2, 1);

  group('labels', () {
    test('page and block with leading zeros, read back in any form', () {
      expect(l13.code, '01-003');
      expect('$l13', '[01-003]');
      expect(const ExchangeLabel(123, 1234).code, '123-1234');
      expect(ExchangeLabel.tryParse('[1-3]'), l13);
      expect(ExchangeLabel.tryParse(' 01-003 '), l13);
      expect(ExchangeLabel.tryParse('01_003'), isNull);
      expect(ExchangeLabel.tryParse('text'), isNull);
    });
  });

  group('the answer of the chat', () {
    test('ordered paste replaces only previewed translations and preserves speaker tags and notes', () {
      const previous = '[01-003] [f] Старая строка\n[02-001] Другая страница\n\nNOTE: Проверить';
      final lines = orderedTranslationLines('  См. [01-004]\r\n\r\n [m] А → Б  ');
      final updated = insertOrderedTranslations(previous, {l13: lines[0], l14: lines[1]});
      final answer = parseExchangeAnswer(updated, ExchangeMode.translate);
      expect(answer.replies[l13]!.translation, 'См. [01-004]');
      expect(answer.replies[l13]!.speaker, Speaker.female);
      expect(answer.replies[l14]!.translation, '[m] А → Б');
      expect(answer.replies[l14]!.hasSpeaker, isFalse);
      expect(answer.replies[l21]!.translation, 'Другая страница');
      expect(exchangeNewNotes(updated), ['Проверить']);
    });

    test('one line per label, with --> between the original and the translation', () {
      final a = parseExchangeAnswer(
        '[01-003] I\'M LATE! --> Я ОПОЗДАЛ!\n[01-004] Wait. --> Подожди.',
        ExchangeMode.both,
      );
      expect(a.replies.keys, [l13, l14]);
      expect(a.replies[l13]!.original, "I'M LATE!");
      expect(a.replies[l13]!.translation, 'Я ОПОЗДАЛ!');
      expect(a.replies[l14]!.translation, 'Подожди.');
    });

    test('other arrows, markdown, quotes, numbering, code blocks and remarks of the chat', () {
      const answer = '''
Sure! Here are the lines:

```
1. **[01-003]** "Hi there" → «Привет»
- 01-004: Bye => Пока
```
【02-001】 Run! -> Беги!

Let me know if you need anything else.''';
      final a = parseExchangeAnswer(answer, ExchangeMode.both);
      expect(a.replies.keys, [l13, l14, l21]);
      expect(a.replies[l13]!.original, 'Hi there');
      expect(a.replies[l13]!.translation, 'Привет');
      expect(a.replies[l14]!.original, 'Bye');
      expect(a.replies[l14]!.translation, 'Пока');
      expect(a.replies[l21]!.translation, 'Беги!');
    });

    test('wide brackets and other dashes of Chinese and Japanese chats', () {
      final a = parseExchangeAnswer('［01-003］ Привет\n〔01－004〕 Пока\n[02−001] Беги!', ExchangeMode.translate);
      expect(
        {for (final e in a.replies.entries) e.key: e.value.translation},
        {l13: 'Привет', l14: 'Пока', l21: 'Беги!'},
      );
      expect(ExchangeLabel.tryParse('［1－3］'), l13);
    });

    test('bold around a whole part goes; bold words inside stay', () {
      final both = parseExchangeAnswer(
        '[01-003] **HELLO** --> **Привет**\n**[01-004]** **"Bye"** → «**Пока**»',
        ExchangeMode.both,
      );
      expect((both.replies[l13]!.original, both.replies[l13]!.translation), ('HELLO', 'Привет'));
      expect((both.replies[l14]!.original, both.replies[l14]!.translation), ('Bye', 'Пока'));
      final translate = parseExchangeAnswer(
        '**[01-003] Я **НЕ** пойду**\n[01-004] **Я** не **пойду**\n[02-001] HI --> **Привет**',
        ExchangeMode.translate,
      );
      expect(
        [for (final r in translate.replies.values) r.translation],
        ['Я **НЕ** пойду', '**Я** не **пойду**', 'Привет'],
      );
    });

    test('the marks taken off around the answer are the user\'s: own pairs, or none', () {
      expect(closingMark('«'), '»');
      expect(closingMark('**'), '**');
      expect(closingMark('<<'), '>>');
      expect(parseAnswerMarks('  ** « * <  '), ['**', '«', '<'], reason: 'a lone * stresses a word');
      const answer = '[01-003] <Привет>\n[01-004] «**Пока**»\n[02-001] "Беги!"';
      List<String?> read(List<String> marks) => [
        for (final r in parseExchangeAnswer(answer, ExchangeMode.translate, marks: marks).replies.values) r.translation,
      ];
      expect(read(defaultAnswerMarks), ['<Привет>', 'Пока', 'Беги!']);
      expect(read(['<', '**']), ['Привет', '«**Пока**»', '"Беги!"']);
      expect(read(const []), ['<Привет>', '«**Пока**»', '"Беги!"']);
      final settings = ExchangeSettings.fromJson(const ExchangeSettings(answerMarks: ['<', '__']).toJson());
      expect(settings.answerMarks, ['<', '__']);
      expect(ExchangeSettings.fromJson(const {}).answerMarks, defaultAnswerMarks);
    });

    test('a numbered or bulleted list: the number or mark before the next label is not part of the answer', () {
      for (final mark in ['1.', '2)', '-', '*', '•', '###', '>', '**']) {
        final a = parseExchangeAnswer(
          '$mark [01-003] Hi --> Привет\n$mark [01-004] Bye --> Пока\n$mark [02-001] Run! --> Беги!',
          ExchangeMode.both,
        );
        expect([for (final r in a.replies.values) r.translation], ['Привет', 'Пока', 'Беги!'], reason: mark);
      }
      final numbered = parseExchangeAnswer('1. [01-003] Привет\n2. [01-004] Пока', ExchangeMode.translate);
      expect(numbered.replies[l13]!.translation, 'Привет');
      // Two labels on one line: the first keeps its text.
      final oneLine = parseExchangeAnswer('[01-003] Привет [01-004] Пока', ExchangeMode.translate);
      expect([oneLine.replies[l13]!.translation, oneLine.replies[l14]!.translation], ['Привет', 'Пока']);
    });

    test('an answer as a table: the cells, not the bars; the first is the original, the last the translation', () {
      const table =
          '| Label | Original | Translation |\n|---|---|---|\n'
          '| [01-003] | Hi | Привет |\n| **[01-004]** | Bye | [f] Пока |\n|[02-001]|Run!|Беги!|';
      final both = parseExchangeAnswer(table, ExchangeMode.both);
      expect(
        [for (final r in both.replies.values) (r.original, r.translation)],
        [('Hi', 'Привет'), ('Bye', 'Пока'), ('Run!', 'Беги!')],
      );
      expect(both.replies[l14]!.speaker, Speaker.female);
      final translate = parseExchangeAnswer(table, ExchangeMode.translate);
      expect([for (final r in translate.replies.values) r.translation], ['Привет', 'Пока', 'Беги!']);
      final recognize = parseExchangeAnswer('| [01-003] | Hi |\n| [01-004] | Bye |', ExchangeMode.recognize);
      expect([for (final r in recognize.replies.values) r.original], ['Hi', 'Bye']);
      final bare = parseExchangeAnswer('| 01-003 | Привет |\n| 01-004 | Пока |', ExchangeMode.translate);
      expect([for (final r in bare.replies.values) r.translation], ['Привет', 'Пока']);
    });

    test('a heading between pieces (a page of several) is not part of the piece above', () {
      for (final heading in ['**Страница 2**', '## Page 2', '### **Page 2:**', '__Page 2__']) {
        final a = parseExchangeAnswer('[01-003] Привет\n$heading\n[02-001] Беги!', ExchangeMode.translate);
        expect([a.replies[l13]!.translation, a.replies[l21]!.translation], ['Привет', 'Беги!'], reason: heading);
      }
      // A piece over several lines still comes whole.
      final a = parseExchangeAnswer('[01-003] I\'M\n**LATE!** Run\n[01-004] ok', ExchangeMode.recognize);
      expect(a.replies[l13]!.original, "I'M **LATE!** Run");
    });

    test('a reply in bold under its label is text, not a heading', () {
      for (final mode in ExchangeMode.values) {
        final a = parseExchangeAnswer('[01-003]\n**Привет**\n[01-004] Пока', mode);
        final r = a.replies[l13]!;
        expect(mode == ExchangeMode.recognize ? r.original : r.translation, 'Привет', reason: '$mode');
      }
      final lines = parseExchangeAnswer('[01-003]\n**I\'M**\nLATE!\n[01-004] ok', ExchangeMode.recognize);
      expect(lines.replies[l13]!.original, "I'M LATE!");
      // A heading after such a reply still ends it.
      final paged = parseExchangeAnswer('[01-003]\n**Привет**\n**Страница 2**\n[02-001] Беги!', ExchangeMode.translate);
      expect([paged.replies[l13]!.translation, paged.replies[l21]!.translation], ['Привет', 'Беги!']);
    });

    test('an answer as JSON: the keys are the labels', () {
      for (final json in [
        '```json\n{\n  "01-003": "Привет",\n  "01-004": "Пока \\"друг\\""\n}\n```',
        '{"[01-003]": "Привет", "[01-004]": "Пока \\"друг\\""}',
      ]) {
        final a = parseExchangeAnswer(json, ExchangeMode.translate);
        expect([for (final r in a.replies.values) r.translation], ['Привет', 'Пока "друг"'], reason: json);
      }
    });

    test('a piece over several lines becomes one line; the label may stand on its own line', () {
      final a = parseExchangeAnswer('[01-003]\nI\'M\nLATE!\n[01-004] ok', ExchangeMode.recognize);
      expect(a.replies[l13]!.original, "I'M LATE!");
      expect(a.replies[l14]!.original, 'ok');
    });

    test('a label with nothing after it means no text; repeated labels keep the first answer', () {
      final a = parseExchangeAnswer('[01-003]\n[01-004] one\n[01-004] two', ExchangeMode.recognize);
      expect(a.replies[l13]!.isEmpty, isTrue);
      expect(a.replies[l14]!.original, 'one');
      expect(a.repeated, [l14]);
    });

    test('translate: an answer that repeats the original keeps only the translation', () {
      final a = parseExchangeAnswer('[01-003] Hello --> Привет\n[01-004] Пока', ExchangeMode.translate);
      expect(a.replies[l13]!.translation, 'Привет');
      expect(a.replies[l14]!.translation, 'Пока');
    });

    test('recognize: a translation may come along after the arrow', () {
      final a = parseExchangeAnswer('[01-003] Hello --> Привет\n[01-004] Bye', ExchangeMode.recognize);
      expect((a.replies[l13]!.original, a.replies[l13]!.translation), ('Hello', 'Привет'));
      expect((a.replies[l14]!.original, a.replies[l14]!.translation), ('Bye', null));
    });

    test('both, but without an arrow: all of it is the translation, marked', () {
      final a = parseExchangeAnswer('[01-003] Привет', ExchangeMode.both);
      expect(a.replies[l13]!.translation, 'Привет');
      expect(a.replies[l13]!.original, isNull);
      expect(a.replies[l13]!.missingArrow, isTrue);
    });

    test('several labels on one line', () {
      final a = parseExchangeAnswer('[01-003] A --> А [01-004] B --> Б', ExchangeMode.both);
      expect(a.replies[l13]!.translation, 'А');
      expect(a.replies[l14]!.original, 'B');
    });

    test('numbers inside the text are not labels', () {
      final a = parseExchangeAnswer('[01-003] Call me at 555-1234 tomorrow', ExchangeMode.recognize);
      expect(a.replies.keys, [l13]);
      expect(a.replies[l13]!.original, 'Call me at 555-1234 tomorrow');
    });

    test('an own separator, besides the usual arrows', () {
      final a = parseExchangeAnswer('[01-003] Hi | Привет\n[01-004] Bye --> Пока', ExchangeMode.both, separator: '|');
      expect((a.replies[l13]!.original, a.replies[l13]!.translation), ('Hi', 'Привет'));
      expect(a.replies[l14]!.translation, 'Пока');
      final dots = parseExchangeAnswer('[01-003] Hi ::: Привет', ExchangeMode.both, separator: ':::');
      expect(dots.replies[l13]!.translation, 'Привет');
    });

    test('two lists: split at ===, then put together', () {
      const answer = 'Sure!\n[01-003] Hi\n[01-004] Bye\n===\n[01-003] Привет\n[01-004]\n';
      final (originals, translations) = splitExchangeLists(answer)!;
      final a = mergeExchangeAnswers(
        parseExchangeAnswer(originals, ExchangeMode.recognize),
        parseExchangeAnswer(translations, ExchangeMode.translate),
      );
      expect((a.replies[l13]!.original, a.replies[l13]!.translation), ('Hi', 'Привет'));
      expect((a.replies[l14]!.original, a.replies[l14]!.translation), ('Bye', null), reason: 'empty: not answered');
      expect(splitExchangeLists('[01-003] Hi --> Привет'), isNull);
    });

    test('ellipsis at the start of a line stays', () {
      final a = parseExchangeAnswer('[01-003] ...and then --> ...а потом', ExchangeMode.both);
      expect(a.replies[l13]!.original, '...and then');
      expect(a.replies[l13]!.translation, '...а потом');
    });
  });

  group('matching with what was sent', () {
    final items = [
      ExchangeItem(label: l13, pageId: 'a', blockIndex: 2, box: const BBox(0, 0, 10, 10), text: 'Hello'),
      ExchangeItem(label: l14, pageId: 'a', blockIndex: 3, box: const BBox(20, 0, 30, 10), text: 'Bye'),
    ];

    test('missing and unknown labels are told', () {
      final m = matchExchangeAnswer(
        items,
        parseExchangeAnswer('[01-003] Привет\n[05-001] ?', ExchangeMode.translate),
        ExchangeMode.translate,
      );
      expect(m.replies.keys, [l13]);
      expect(m.missing, [l14]);
      expect(m.unknown, [const ExchangeLabel(5, 1)]);
    });

    test('lines of a text file left as they were count as missing', () {
      final m = matchExchangeAnswer(
        items,
        parseExchangeAnswer('[01-003] Hello\n[01-004] Пока', ExchangeMode.translate),
        ExchangeMode.translate,
        ignoreUnchanged: true,
      );
      expect(m.replies.keys, [l14]);
      expect(m.missing, [l13]);
    });

    test('the block is found again after blocks were added before it', () {
      final blocks = [TextBlock(xyxy: const BBox(100, 100, 120, 120)), TextBlock(xyxy: const BBox(0, 0, 10, 10))];
      expect(findExchangeBlock(blocks, items[0]), 1);
      expect(findExchangeBlock(blocks, items[1]), isNull);
    });

    test('replies go into the text or the translation; the placeholder fills what is missing', () {
      final b = TextBlock(xyxy: const BBox(0, 0, 1, 1), text: 'old', translation: 'старый');
      expect(
        applyExchangeReply(b, const ExchangeReply(original: 'Hi', translation: 'Привет'), ExchangeMode.both),
        isTrue,
      );
      expect((b.text, b.translation), ('Hi', 'Привет'));
      expect(applyExchangeReply(b, null, ExchangeMode.translate), isFalse);
      expect(applyExchangeReply(b, null, ExchangeMode.translate, placeholder: '⟦пусто⟧'), isTrue);
      expect(b.translation, '⟦пусто⟧');
      applyExchangeReply(b, const ExchangeReply(original: ''), ExchangeMode.recognize);
      expect(b.text, '');
      // Mode both without an arrow keeps the text that was read.
      final c = TextBlock(xyxy: const BBox(0, 0, 1, 1), text: 'Hi');
      applyExchangeReply(c, const ExchangeReply(translation: 'Привет', missingArrow: true), ExchangeMode.both);
      expect((c.text, c.translation), ('Hi', 'Привет'));
    });

    test('any mode takes what was given: a translation with the reading, a corrected original', () {
      final b = TextBlock(xyxy: const BBox(0, 0, 1, 1), text: 'HELO', translation: 'старый');
      applyExchangeReply(b, const ExchangeReply(original: 'HELLO', translation: 'Привет'), ExchangeMode.recognize);
      expect((b.text, b.translation), ('HELLO', 'Привет'));
      applyExchangeReply(b, const ExchangeReply(original: 'HELLO!'), ExchangeMode.translate);
      expect((b.text, b.translation), ('HELLO!', 'Привет'), reason: 'the translation stays');
      applyExchangeReply(b, const ExchangeReply(translation: 'Пока'), ExchangeMode.recognize);
      expect((b.text, b.translation), ('HELLO!', 'Пока'), reason: 'the text stays');
    });

    test('translating: the original left as it was sent is no answer, a corrected one is', () {
      final m = matchExchangeAnswer(
        items,
        mergeExchangeAnswers(
          parseExchangeAnswer('[01-003] Hello\n[01-004] Bye!', ExchangeMode.recognize),
          parseExchangeAnswer('[01-003]\n[01-004]', ExchangeMode.translate),
        ),
        ExchangeMode.translate,
        ignoreUnchanged: true,
      );
      expect(m.replies.keys, [l14]);
      expect((m.replies[l14]!.original, m.replies[l14]!.translation), ('Bye!', null));
    });
  });

  group('who speaks', () {
    test('a tag after the label is read and taken off the text; [-] tells nobody', () {
      final a = parseExchangeAnswer(
        '[01-003] [f] Я опоздала!\n[01-004] [Ж] Hi --> Привет\n[01-005] [-] Бах\n[01-006] [x] text',
        ExchangeMode.both,
      );
      final r3 = a.replies[l13]!, r4 = a.replies[l14]!;
      expect((r3.translation, r3.speaker, r3.hasSpeaker), ('Я опоздала!', Speaker.female, true));
      expect((r4.original, r4.translation, r4.speaker), ('Hi', 'Привет', Speaker.female));
      final r5 = a.replies[const ExchangeLabel(1, 5)]!;
      expect((r5.translation, r5.speaker, r5.hasSpeaker), ('Бах', null, true));
      final r6 = a.replies[const ExchangeLabel(1, 6)]!;
      expect((r6.translation, r6.hasSpeaker), ('[x] text', false), reason: 'not a speaker tag');
    });

    test('the tag is written into the block; a tag alone changes only the speaker', () {
      final b = TextBlock(xyxy: const BBox(0, 0, 1, 1), text: 'Hi', translation: 'Привет');
      expect(
        applyExchangeReply(b, const ExchangeReply(hasSpeaker: true, speaker: Speaker.male), ExchangeMode.both),
        isTrue,
      );
      expect((b.text, b.translation, b.speaker), ('Hi', 'Привет', Speaker.male));
      applyExchangeReply(b, const ExchangeReply(hasSpeaker: true), ExchangeMode.both);
      expect(b.speaker, isNull);
    });

    test('the tags go with the text and the instructions say what they mean', () {
      final items = [
        ExchangeItem(
          label: l13,
          pageId: 'a',
          blockIndex: 2,
          box: const BBox(0, 0, 1, 1),
          text: 'Hi',
          speaker: Speaker.female,
        ),
        ExchangeItem(label: l14, pageId: 'a', blockIndex: 3, box: const BBox(0, 0, 1, 1), text: 'Bye'),
      ];
      expect(exchangeTextLines(items), '[01-003] [f] Hi\n[01-004] Bye');
      String prompt(ExchangePrompt kind, {String template = ''}) =>
          exchangePrompt(kind, items, sourceLanguage: 'English', targetLanguage: 'Russian', template: template);
      expect(prompt(ExchangePrompt.translate), contains('[f] a woman'));
      expect(prompt(ExchangePrompt.both), contains('Who speaks: [01-003] a woman.'));
      expect(prompt(ExchangePrompt.recognize), isNot(contains('[f]')), reason: 'reading has no gender');
      expect(prompt(ExchangePrompt.translate, template: 'Mine: {lines}'), contains('tag after a label'));
      expect(
        exchangePrompt(ExchangePrompt.both, [items[1]], sourceLanguage: 'English', targetLanguage: 'Russian'),
        isNot(contains('Who speaks')),
        reason: 'nobody told',
      );
    });
  });

  group('own grouping of the sheets', () {
    test('ranges and single pieces, counted from 1', () {
      expect(parseSheetGroups('1-4, 5-6; 8', 9), [
        [0, 1, 2, 3],
        [4, 5],
        [7],
      ]);
      expect(parseSheetGroups('  ', 3), isEmpty);
    });

    test('wrong parts are named', () {
      expect(
        () => parseSheetGroups('1-4, x', 9),
        throwsA(isA<FormatException>().having((e) => e.message, 'part', 'x')),
      );
      expect(() => parseSheetGroups('5-3', 9), throwsFormatException);
      expect(() => parseSheetGroups('1-10', 9), throwsFormatException);
      expect(() => parseSheetGroups('1-3, 2', 9), throwsFormatException);
    });
  });

  group('instructions', () {
    test('another round may ask for shorter translations, each with its limit', () {
      final lead = exchangeResendLead(again: [l21], shorter: [const ShorterAsk(l13, 9, 'Подождите,\nпожалуйста!')]);
      expect(lead, contains('Answer again for these labels, the previous answer was not good: [02-001].'));
      expect(lead, contains('too long for their speech bubbles'));
      expect(lead, contains('[01-003] 9 characters (now: "Подождите, пожалуйста!")'));
      expect(lead, endsWith('Answer only for them, in the same form as asked below.'));
      expect(exchangeResendLead(shorter: [const ShorterAsk(l13, 9, 'x')]), contains('Answer only for it,'));
    });

    final items = [
      ExchangeItem(label: l13, pageId: 'a', blockIndex: 2, box: const BBox(0, 0, 1, 1), text: 'Hello\nthere'),
      ExchangeItem(label: l14, pageId: 'a', blockIndex: 3, box: const BBox(0, 0, 1, 1), text: 'Bye'),
    ];

    test('translate: languages, context and the lines with labels', () {
      final s = exchangePrompt(
        ExchangePrompt.translate,
        items,
        sourceLanguage: 'English',
        targetLanguage: 'Russian',
        extraContext: 'A school story.',
      );
      expect(s, contains('from English into Russian'));
      expect(s, contains('About the comic: A school story.'));
      expect(s, contains('[01-003] Hello there\n[01-004] Bye'));
      expect(s, isNot(contains('{')));
    });

    test('both: the labels to answer and the --> form; own instructions replace the built-in ones', () {
      final s = exchangePrompt(
        ExchangePrompt.both,
        items,
        sourceLanguage: 'English',
        targetLanguage: 'Russian',
        screens: true,
      );
      expect(s, contains('Labels: [01-003] [01-004]'));
      expect(s, contains('original text --> translation'));
      expect(s, contains('screenshots of a site or a game'));
      final own = exchangePrompt(
        ExchangePrompt.both,
        items,
        sourceLanguage: 'English',
        targetLanguage: 'Russian',
        template: 'Do {source} to {target}: {labels} {unknown}',
      );
      expect(own, 'Do English to Russian: [01-003] [01-004] {unknown}\n');
    });

    test('an own separator goes into the instructions; two lists have their own', () {
      final s = exchangePrompt(
        ExchangePrompt.both,
        items,
        sourceLanguage: 'English',
        targetLanguage: 'Russian',
        separator: '|',
      );
      expect(s, contains('original text | translation'));
      final apart = exchangePrompt(
        ExchangePrompt.bothApart,
        items,
        sourceLanguage: 'English',
        targetLanguage: 'Russian',
      );
      expect(apart, contains('Then a line with only ==='));
      const apartSettings = ExchangeSettings(apart: true, onlyTranslation: false);
      expect(apartSettings.promptKind(ExchangeMode.both), ExchangePrompt.bothApart);
      expect(apartSettings.promptKind(ExchangeMode.translate), ExchangePrompt.translate);
    });

    // The owner, 2026-12-08: one reads the translation, not the original's
    // letters; the chat need not write them (fewer tokens). On by default.
    test('"translation only": the chat writes the translation alone, read as the translation', () {
      const s = ExchangeSettings();
      expect(s.onlyTranslation, isTrue);
      expect(s.promptKind(ExchangeMode.both), ExchangePrompt.pictureTranslation);
      expect(s.promptKind(ExchangeMode.recognize), ExchangePrompt.recognize);
      expect(s.twoLists(ExchangeMode.both), isFalse);
      expect(ExchangeSettings.fromJson(s.copyWith(onlyTranslation: false).toJson()).onlyTranslation, isFalse);
      final answer = parseExchangeAnswer("[01-001] Я ОПОЗДАЛ!\n[01-002] I'M LATE! --> Я ОПОЗДАЛА!", s.answerMode(ExchangeMode.both));
      expect([for (final r in answer.replies.values) (r.original, r.translation, r.missingArrow)], [
        (null, 'Я ОПОЗДАЛ!', false),
        (null, 'Я ОПОЗДАЛА!', false),
      ]);
      final block = TextBlock(xyxy: const BBox(0, 0, 10, 10), text: "I'M LATE!");
      applyExchangeReply(block, answer.replies.values.first, ExchangeMode.both);
      expect((block.text, block.translation), ("I'M LATE!", 'Я ОПОЗДАЛ!'), reason: 'the text it had stays');
    });
  });
}

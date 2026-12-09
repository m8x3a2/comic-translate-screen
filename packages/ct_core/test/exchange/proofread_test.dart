// Proofreading by a second chat (the owner's idea, 2026-12-09).

import 'package:ct_core/ct_core.dart';
import 'package:test/test.dart';

void main() {
  const items = [
    ExchangeItem(
      label: ExchangeLabel(1, 1),
      pageId: 'p1',
      blockIndex: 0,
      box: BBox(0, 0, 10, 10),
      text: 'Hello, Kai!',
      translation: 'Привет, Каи!',
    ),
    ExchangeItem(
      label: ExchangeLabel(1, 2),
      pageId: 'p1',
      blockIndex: 1,
      box: BBox(0, 20, 10, 30),
      text: 'She is tired.',
      translation: 'Он устал.',
    ),
  ];

  test('the instructions have every line with its translation and the glossary', () {
    final prompt = proofreadPrompt(
      items,
      sourceLanguage: 'English',
      targetLanguage: 'Russian',
      glossary: 'Kai --> Кай\n',
    );
    expect(prompt, contains('[01-001] Hello, Kai! --> Привет, Каи!'));
    expect(prompt, contains('[01-002] She is tired. --> Он устал.'));
    expect(prompt, contains('Kai → Кай'));
    expect(prompt, contains('ONLY for the lines that need a correction'));
  });

  test('corrections with their reasons; unknown labels and the same text are left out', () {
    const answer = '[01-002] Она устала. // wrong gender\n[01-001] Привет, Каи!\n[05-001] Чужое\n\nOK';
    final fixes = parseProofread(answer, items);
    expect(
      [for (final f in fixes) (f.item.label, f.translation, f.why)],
      [(const ExchangeLabel(1, 2), 'Она устала.', 'wrong gender')],
    );
    expect(parseProofread('OK', items), isEmpty);
    // The original written again before the correction.
    expect(parseProofread('[01-002] She is tired. --> Она устала.', items).single.translation, 'Она устала.');
  });
}

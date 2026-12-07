// "Continue in a new chat": the package carries the glossary, the last lines
// translated before the pages asked for, and the old chat's summary.

import 'package:comic_translate/state/chat_continue.dart';
import 'package:comic_translate/state/workspace.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const words = ChatContinueWords(lead: 'LEAD', glossary: 'GLOSSARY', lines: 'LINES', summary: 'SUMMARY', end: 'END');

  PageEntry page(String id, List<(String, String)> lines) => PageEntry(
    id: id,
    name: '$id.png',
    path: '$id.png',
    blocks: [
      for (final (i, (t, tr)) in lines.indexed)
        TextBlock(xyxy: BBox(0, i * 10, 10, i * 10 + 9), text: t)..translation = tr,
    ],
  );

  test('the lines before the pages asked for, the closest last; the glossary; the summary', () {
    final ws = WorkspaceState(
      pages: [
        page('a', [('Hi', 'Привет'), ('Not yet', '')]),
        page('b', [('Bye\nnow', 'Пока')]),
        page('c', [('Later', 'Потом')]),
      ],
      glossary: 'Pepper --> Перчинка',
    );
    final text = chatContinuePackage(ws, ['c'], words, summary: ' They are friends. ');
    expect(
      text,
      'LEAD\n\nGLOSSARY\n- Pepper --> Перчинка\n\nLINES\n[01] Hi --> Привет\n[02] Bye now --> Пока\n\n'
      'SUMMARY\nThey are friends.\n\nEND',
    );
    // Only the last ones, and nothing of the pages asked for.
    final short = chatContinuePackage(ws, ['c'], words, lineCount: 1);
    expect(short, contains('[02] Bye now --> Пока'));
    expect(short, isNot(contains('Привет')));
    expect(short, isNot(contains('Потом')));
    // Nothing translated yet: the lead and the end alone.
    expect(chatContinuePackage(WorkspaceState(pages: [page('x', [])]), ['x'], words), 'LEAD\n\nEND');
  });
}

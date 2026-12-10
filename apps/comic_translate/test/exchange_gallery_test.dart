// Own sheets made by clicking the pieces, and the numbers under the pictures.

import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/ui/shell_full/exchange_gallery.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('breaks between pieces become own sheets and back', () {
    expect(groupsFromBreaks({4, 6}, 10), '1-4, 5-6, 7-10');
    expect(groupsFromBreaks({9}, 10), '1-9, 10');
    expect(groupsFromBreaks({}, 10), '');
    expect(breaksFromGroups('1-4, 5-6', 10), {4, 6});
    expect(breaksFromGroups('nonsense', 10), isEmpty);
    expect(groupsFromBreaks(breaksFromGroups('1-4, 5-6, 7-10', 10), 10), '1-4, 5-6, 7-10');
  });

  // The owner, 2026-12-09: a new sheet every N pieces.
  test('a new sheet every N pieces', () {
    expect(groupsFromBreaks(breaksEvery(4, 11), 11), '1-4, 5-8, 9-11');
    expect(breaksEvery(20, 11), isEmpty);
    expect(groupsFromBreaks(breaksEvery(1, 3), 3), '1, 2, 3');
  });

  test('the pieces on a sheet by their running numbers', () {
    final items = [
      for (var i = 1; i <= 6; i++)
        ExchangeItem(label: ExchangeLabel(1, i), pageId: 'p', blockIndex: i - 1, box: const BBox(0, 0, 1, 1)),
    ];
    final export = ExchangeExport(
      dir: '',
      mode: ExchangeMode.both,
      items: items,
      prompt: '',
      sheets: const ['sheet_01.png', 'sheet_02.png', 'sheet_03.png'],
      sheetLabels: const {
        'sheet_01.png': ['01-001', '01-002', '01-003', '01-004'],
        'sheet_02.png': ['01-006'],
        'sheet_03.png': ['01-005', '01-002'],
      },
    );
    expect(pieceRange(export, 'sheet_01.png'), '1–4');
    expect(pieceRange(export, 'sheet_02.png'), '6');
    expect(pieceRange(export, 'sheet_03.png'), '2, 5');
    expect(pieceRange(export, 'page_01_context.jpg'), '');
  });

  // The owner, 2026-12-09: on a phone held upright the sheets view ran over
  // the window's edge; the sheets typed, or a new one every N pieces.
  testWidgets('a phone held upright: the sheets view fits; sheets typed or every N pieces', (tester) async {
    tester.view.physicalSize = const Size(384, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final items = [
      for (var i = 1; i <= 11; i++)
        ExchangeItem(label: ExchangeLabel(3, i), pageId: 'p', blockIndex: i - 1, box: const BBox(0, 0, 1, 1)),
    ];
    final export = ValueNotifier<ExchangeExport?>(
      ExchangeExport(
        dir: '',
        mode: ExchangeMode.recognize,
        items: items,
        prompt: '',
        previews: {for (final it in items) it.label.code: 'missing.png'},
      ),
    );
    GalleryResult? result;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await showExchangeGallery(
                context,
                export,
                page: ValueNotifier<int?>(null),
                onPage: (_) => false,
                onPerPage: (_) {},
                selected: const {},
                groups: '',
                onCopy: (_) async => '',
                pieces: true,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'nothing runs over the edge');
    final dialog = tester.getRect(find.byType(Dialog));
    expect(tester.getRect(find.byTooltip('Закрыть')).right, lessThanOrEqualTo(dialog.right));

    await tester.enterText(find.byKey(const ValueKey('gallery-every')), '4');
    await tester.tap(find.byKey(const ValueKey('gallery-every-go')));
    await tester.pump();
    expect(tester.widget<TextField>(find.byKey(const ValueKey('gallery-groups'))).controller!.text, '1-4, 5-8, 9-11');
    await tester.enterText(find.byKey(const ValueKey('gallery-groups')), '1-5, 6-11');
    await tester.pump();
    await tester.tap(find.text('Применить листы'));
    await tester.pumpAndSettle();
    expect(result?.groups, '1-5, 6-11');
  });
}

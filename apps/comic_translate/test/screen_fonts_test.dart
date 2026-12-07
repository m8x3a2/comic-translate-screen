// The Screen Translator's fonts (a wish of 2026-12-06): a chosen font, or
// each translation in the program's font most like its original.

import 'package:comic_translate/screen/overlay_painter.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the font and "match the original" are kept; the system font and off by default', () {
    const d = ScreenToolSettings();
    expect(d.font, '');
    expect(d.autoFont, isFalse);
    expect(d.toJson(), isNot(contains('font')));
    final back = ScreenToolSettings.fromJson(d.copyWith(font: 'Caveat', autoFont: true).toJson());
    expect(back.font, 'Caveat');
    expect(back.autoFont, isTrue);
    expect(d.copyWith(font: 'Caveat').lookKey, isNot(d.lookKey), reason: 'drawn again when the font changes');
  });

  test('plates are sized and drawn in their font: the chosen one, or a block\'s own', () {
    final seen = <String?>{};
    double measure(String text, double size, double width, {String? family}) {
      seen.add(family);
      // A wide font needs more room.
      final perLetter = family == 'Wide' ? 1.2 : 0.6;
      final perLine = (width / (size * perLetter)).floor().clamp(1, 1 << 20);
      return ((text.length / perLine).ceil()) * size * 1.2;
    }

    TextBlock block(int x, String t) =>
        TextBlock(xyxy: BBox(x, 10, x + 200, 50), translation: t)..lines = [TextLine.box(BBox(x, 10, x + 200, 50))];
    final a = block(10, 'Привет, как дела?'), b = block(300, 'Привет, как дела?');
    final plain = layoutPlates([a], 600, 300, measure);
    expect(plain.single.family, isNull, reason: 'the system font by default');
    final chosen = layoutPlates([a], 600, 300, measure, style: const PlateStyle().withFont('Narrow'));
    expect(chosen.single.family, 'Narrow');
    final own = layoutPlates(
      [a, b],
      600,
      300,
      measure,
      style: const PlateStyle(sizeEach: true).withFont('Narrow', of: (x) => identical(x, b) ? 'Wide' : null),
    );
    expect(own.map((p) => p.family), ['Narrow', 'Wide']);
    expect(seen, containsAll(['Narrow', 'Wide']));
    expect(own[1].fontSize, lessThan(own[0].fontSize), reason: 'measured in its own font');
  });

  test('the set to match from: kept, "all fonts" by default; sets kept only once changed', () {
    expect(const ScreenToolSettings().fontSet, allFontsSet);
    expect(
      ScreenToolSettings.fromJson(const ScreenToolSettings().copyWith(fontSet: 'manga').toJson()).fontSet,
      'manga',
    );
    final s = AppSettings();
    expect(s.fontSets, defaultFontSets);
    expect(s.toJson()['ui'], isNot(contains('font_sets')), reason: 'new built-in sets reach those who kept theirs');
    s
      ..fontSets = [
        const FontSet(id: 'mine', name: 'Mine', fonts: ['Caveat']),
      ]
      ..fontMatchSet = 'mine';
    final back = AppSettings.fromJson(s.toJson());
    expect(back.fontSets.single.name, 'Mine');
    expect(back.fontSets.single.fonts, ['Caveat']);
    expect(back.fontMatchSet, 'mine');
  });

  test('the fonts of a set: those still there; all fonts but the effect ones otherwise', () {
    const available = ['', 'Caveat', 'Rubik Dirt', 'Roboto'];
    const sets = [
      FontSet(id: 'a', fonts: ['Roboto', 'Gone', 'Rubik Dirt']),
    ];
    expect(fontsToMatch(sets, 'a', available), ['Roboto', 'Rubik Dirt'], reason: 'a set may hold an effect font');
    expect(fontsToMatch(sets, allFontsSet, available), ['', 'Caveat', 'Roboto']);
    expect(fontsToMatch(sets, 'deleted', available), ['', 'Caveat', 'Roboto']);
    expect(
      fontsToMatch(
        const [
          FontSet(id: 'e', fonts: ['Gone']),
        ],
        'e',
        available,
      ),
      ['', 'Caveat', 'Roboto'],
    );
  });
}

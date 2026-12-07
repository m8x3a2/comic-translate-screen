// Matching a bubble's lettering by the letters' silhouettes (2026-12-06):
// the text drawn in each font of the set and laid over the original.

import 'dart:io';
import 'dart:typed_data';

import 'package:comic_translate/render/font_match.dart';
import 'package:comic_translate/render/text_renderer.dart' show renderSample;
import 'package:ct_core/ct_core.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';

Future<void> _load(String family, String file) async {
  final loader = FontLoader(family)
    ..addFont(File('assets/fonts/$file').readAsBytes().then((b) => ByteData.view(b.buffer)));
  await loader.load();
}

/// [lines] drawn in [family] one under another, as a bubble's lettering.
Future<RgbImage> _lettering(List<String> lines, String family, double size) async {
  final parts = [for (final l in lines) (await renderSample(l, family, size: size))!];
  final w = parts.map((p) => p.width).reduce((a, b) => a > b ? a : b);
  final h = parts.fold(0, (s, p) => s + p.height);
  final data = Uint8List(w * h * 3)..fillRange(0, w * h * 3, 255);
  var y0 = 0;
  for (final p in parts) {
    for (var y = 0; y < p.height; y++) {
      data.setRange(((y0 + y) * w) * 3, ((y0 + y) * w + p.width) * 3, p.data, y * p.width * 3);
    }
    y0 += p.height;
  }
  return RgbImage(w, h, data);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await _load('Russo One', 'RussoOne-Regular.ttf');
    await _load('Caveat', 'Caveat-Regular.ttf');
    await _load('Roboto Condensed', 'RobotoCondensed-Catalog.ttf');
  });

  test('the lines are found and the text cut to them, words whole', () async {
    final image = await _lettering(['THAT\'S THE WORK', 'OF A HERO'], 'Russo One', 30);
    final lettering = letteringOf(image, "THAT'S THE WORK OF A HERO")!;
    expect(lettering.lines, hasLength(2));
    expect(lettering.texts, ["THAT'S THE WORK", 'OF A HERO']);
    expect(splitTextLike('one\ntwo', [10, 10]), ['one', 'two'], reason: 'lines given by the text kept');
    expect(splitTextLike('a b', [10, 10, 10]), ['a', 'b', ''], reason: 'no more lines than words');
  });

  for (final (family, size) in [('Russo One', 30.0), ('Caveat', 30.0), ('Roboto Condensed', 16.0)]) {
    test('lettering in $family (${size.round()} px) is matched to $family', () async {
      const lines = ['Sorry to bother you', 'so late at night'];
      final image = await _lettering(lines, family, size);
      final lettering = letteringOf(image, lines.join(' '))!;
      final ranked = await matchFonts(lettering, ['Caveat', 'Russo One', 'Roboto Condensed']);
      expect(ranked.first.family, family);
      expect(ranked.first.distance, lessThan(ranked[1].distance));
    });
  }

  test('nothing to compare: no text, no ink, a vertical block', () async {
    final blank = RgbImage.filled(60, 20, 255, 255, 255);
    expect(letteringOf(blank, 'Hello'), isNull);
    final image = await _lettering(['Hello'], 'Caveat', 30);
    expect(letteringOf(image, ''), isNull);
    final vertical = TextBlock(xyxy: const BBox(0, 0, 20, 20), text: 'Hello')..direction = TextDirection.vertical;
    expect(blockPicture(image, vertical), isNull);
  });
}

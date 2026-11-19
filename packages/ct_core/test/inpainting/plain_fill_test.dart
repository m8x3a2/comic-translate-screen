// Texts on one-colour paper are filled without the network (Koharu's first
// tier); text on a drawing or next to a line still goes to the network.

import 'package:ct_core/ct_core.dart';
import 'package:test/test.dart';

const _w = 200, _h = 120;

/// A page of [paper] colour (x, y) with a black "word" at 60..140 × 50..62
/// and its letters' mask (255).
(RgbImage, GrayImage) _page(int Function(int x, int y) paper) {
  final image = RgbImage.filled(_w, _h, 0, 0, 0);
  final mask = GrayImage.zeros(_w, _h);
  for (var y = 0; y < _h; y++) {
    for (var x = 0; x < _w; x++) {
      final letter = x >= 60 && x < 140 && y >= 50 && y < 62 && (x ~/ 4).isEven;
      final v = letter ? 0 : paper(x, y);
      image.data.fillRange((y * _w + x) * 3, (y * _w + x) * 3 + 3, v);
      if (x >= 59 && x < 141 && y >= 49 && y < 63) mask.data[y * _w + x] = 255;
    }
  }
  return (image, mask);
}

int _left(GrayImage m) => m.data.where((v) => v != 0).length;

void main() {
  test('a word on plain paper is filled with the paper colour and leaves the network nothing', () {
    final (image, mask) = _page((x, y) => 230);
    final network = GrayImage(_w, _h, mask.data.sublist(0));
    expect(fillPlainTexts(image, network, mask), 1);
    expect(_left(network), 0);
    expect(image.data.every((v) => v == 230), isTrue);
  });

  test('a word on a drawing (stripes) or touching a line stays for the network', () {
    for (final paper in <int Function(int, int)>[
      (x, y) => (x ~/ 3).isEven ? 40 : 220,
      (x, y) => y == 65 ? 0 : 230, // a panel line under the word
    ]) {
      final (image, mask) = _page(paper);
      final before = image.data.sublist(0);
      final network = GrayImage(_w, _h, mask.data.sublist(0));
      expect(fillPlainTexts(image, network, mask), 0);
      expect(_left(network), _left(mask));
      expect(image.data, before);
    }
  });

  test('inside a bubble only the bubble is read: art outside its box does not count', () {
    // Paper 230 just around the word (the bubble's inside), a drawing from 2 px further out: the ring of 4 px
    // reaches it unless it stays 3 px inside the bubble's box.
    final (image, mask) = _page((x, y) => x >= 57 && x < 143 && y >= 47 && y < 65 ? 230 : (x * 37 + y * 11) % 200);
    final block = TextBlock(
      xyxy: const BBox(60, 50, 140, 62),
      bubbleXyxy: const BBox(54, 44, 146, 68),
      textClass: TextClass.bubble,
      text: 'word',
    );
    final network = GrayImage(_w, _h, mask.data.sublist(0));
    expect(fillPlainTexts(image, network, mask), 0, reason: 'without the bubble the ring meets the drawing');
    final network2 = GrayImage(_w, _h, mask.data.sublist(0));
    expect(fillPlainTexts(image, network2, mask, blocks: [block]), 1);
  });

  test('the page cleaning skips the network for plain texts, unless turned off (parity with the original)', () async {
    var calls = 0;
    Future<RgbImage> network(RgbImage img, GrayImage m) async {
      calls++;
      return img.clone();
    }

    final (image, mask) = _page((x, y) => 230);
    final report = InpaintReport();
    final clean = await inpaintPage(image, mask, const InpaintConfig(), network, report: report);
    expect(calls, 0);
    expect(report.plainFilledTexts, 1);
    expect(report.mode, 'fast-fill-only');
    expect(clean.data.every((v) => v == 230), isTrue);

    await inpaintPage(image, mask, const InpaintConfig(plainFill: false), network);
    expect(calls, 1);
  });
}

// A letter of a flat-filled bubble that lies by its edge used to go to the
// network, which painted it grey next to the border or the art (the owner's
// phone, 2026-12-09: a smudge under "people" in Pepper&Carrot E06P05). With
// only the bubble's colour around, it gets that colour; by a border, it
// still goes to the network.

import 'dart:typed_data';

import 'package:ct_core/ct_core.dart';
import 'package:test/test.dart';

/// A white page 40×40 with a dark letter stroke at x 18–21, y 18–25 and its
/// mask (255 the stroke, 128 a margin of 2); the residual holds the stroke.
(RgbImage, GrayImage, GrayImage) page({bool border = false}) {
  const w = 40, h = 40;
  final image = RgbImage(w, h, Uint8List(w * h * 3)..fillRange(0, w * h * 3, 255));
  final mask = GrayImage(w, h, Uint8List(w * h));
  void ink(int x, int y) => image.data.fillRange((y * w + x) * 3, (y * w + x) * 3 + 3, 20);
  for (var y = 16; y < 28; y++) {
    for (var x = 16; x < 24; x++) {
      final stroke = x >= 18 && x < 22 && y >= 18 && y < 26;
      if (stroke) ink(x, y);
      mask.data[y * w + x] = stroke ? 255 : maskMarginValue;
    }
  }
  // A bubble's border 2 px beyond the margin.
  if (border) {
    for (var y = 0; y < h; y++) {
      ink(26, y);
    }
  }
  final residual = GrayImage(w, h, Uint8List.fromList([for (final v in mask.data) v == 255 ? 255 : 0]));
  return (image, mask, residual);
}

void main() {
  test('with only the bubble around, the letter gets its colour and leaves the network', () {
    final (image, mask, residual) = page();
    final cleaned = image.clone();
    final painted = fillEdgeLetters(image, cleaned, mask, residual, const BBox(10, 10, 30, 30), [255, 255, 255]);
    expect(painted, greaterThan(32));
    expect(residual.data.every((v) => v == 0), isTrue);
    expect(cleaned.data.every((v) => v == 255), isTrue);
  });

  test('by a border it is left to the network, untouched', () {
    final (image, mask, residual) = page(border: true);
    final cleaned = image.clone();
    final before = Uint8List.fromList(residual.data);
    final painted = fillEdgeLetters(image, cleaned, mask, residual, const BBox(10, 10, 30, 30), [255, 255, 255]);
    expect(painted, 0);
    expect(residual.data, before);
    expect(cleaned.data, image.data);
  });

  test('outside the text box nothing is looked at', () {
    final (image, mask, residual) = page();
    final cleaned = image.clone();
    expect(fillEdgeLetters(image, cleaned, mask, residual, const BBox(0, 0, 10, 10), [255, 255, 255]), 0);
    expect(residual.data.where((v) => v != 0), hasLength(32));
  });
}

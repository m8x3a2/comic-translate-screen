/// Cleaning without the network where the paper around a text allows it
/// (Koharu's first tier, `koharu-pipeline/src/stages/inpaint/flat.rs`): a
/// ring of unmasked pixels just past each text's mask is read, and when it
/// is one colour the text is filled with it. Bubbles already get a flat fill
/// ([applyFastBubbleCleanup]); this one decides per text, so captions and
/// text on plain paper outside bubbles skip the network too. On a weak
/// laptop the network then has 2-4 times less to redraw on a manga page
/// (night experiment 3, 2026-11-20); Telea for gradients was never needed
/// there and is left out.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../image/raster.dart';
import '../imaging/mahotas.dart';
import '../model/geometry.dart';
import '../model/text_block.dart';

/// How far past the text's mask its surroundings are read, px.
const plainFillRing = 4;

/// Letters closer than this (px) belong to one text.
const plainFillJoin = 6;

/// The fewest ring pixels a fill is judged from.
const plainFillRingPixels = 16;

/// The most the ring may stray from its colour, on average, in its worst
/// channel. Koharu allows 10; that filled dark textured game backgrounds
/// with flat patches. Plain paper of our test pages strays 0-0.1 (JPEG
/// manga), dark game textures 1.7 and up (2026-11-20).
const plainFillFlat = 1.5;

/// A ring pixel this far from the colour in any channel is a line, art or
/// texture (Koharu: 64; plain paper here: at most 6).
const plainFillLineContrast = 16;

/// Fills each text of [networkMask] (non-zero = still to be cleaned) whose
/// ring is one colour, in [image], and clears it from [networkMask]. The
/// ring never reads [covered] pixels (every pixel any mask removes) nor,
/// for a text inside a bubble of [blocks], pixels outside the bubble's box.
/// The filled area is the text's [covered] pixels, so the margin around the
/// letters goes too. Returns how many texts were filled.
int fillPlainTexts(RgbImage image, GrayImage networkMask, GrayImage covered, {List<TextBlock>? blocks}) {
  final w = networkMask.width, h = networkMask.height;
  if (!networkMask.data.any((v) => v != 0)) return 0;

  // Texts: the network's pixels joined across small gaps.
  final joined = _dilate(_binary(networkMask), w, h, plainFillJoin);
  final cc = connectedComponentsWithStats(GrayImage(w, h, joined), connectivity: 8);
  final labels = cc.labels;
  final n = cc.count;
  final x1 = List.filled(n, w), y1 = List.filled(n, h), x2 = List.filled(n, -1), y2 = List.filled(n, -1);
  final hasNetwork = List.filled(n, false);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final l = labels[y * w + x];
      if (l == 0) continue;
      if (x < x1[l]) x1[l] = x;
      if (x > x2[l]) x2[l] = x;
      if (y < y1[l]) y1[l] = y;
      if (y > y2[l]) y2[l] = y;
      if (networkMask.data[y * w + x] != 0) hasNetwork[l] = true;
    }
  }

  var filled = 0;
  for (var l = 1; l < n; l++) {
    if (!hasNetwork[l]) continue;
    // The window: the text and its ring.
    final wx1 = math.max(0, x1[l] - plainFillRing), wy1 = math.max(0, y1[l] - plainFillRing);
    final wx2 = math.min(w, x2[l] + 1 + plainFillRing), wy2 = math.min(h, y2[l] + 1 + plainFillRing);
    final ww = wx2 - wx1, wh = wy2 - wy1;
    final own = Uint8List(ww * wh);
    for (var y = 0; y < wh; y++) {
      for (var x = 0; x < ww; x++) {
        final i = (wy1 + y) * w + wx1 + x;
        if (labels[i] == l && covered.data[i] != 0) own[y * ww + x] = 1;
      }
    }
    final near = _dilate(own, ww, wh, plainFillRing);

    // Stay inside the bubble the text sits in, 3 px off its box.
    final cx = (x1[l] + x2[l]) / 2, cy = (y1[l] + y2[l]) / 2;
    BBox? bubble;
    for (final b in blocks ?? const <TextBlock>[]) {
      final t = b.xyxy;
      if (b.bubbleXyxy != null && cx >= t.x1 - 8 && cx <= t.x2 + 8 && cy >= t.y1 - 8 && cy <= t.y2 + 8) {
        bubble = b.bubbleXyxy;
        break;
      }
    }

    final ring = <int>[];
    for (var y = 0; y < wh; y++) {
      for (var x = 0; x < ww; x++) {
        if (near[y * ww + x] == 0) continue;
        final gx = wx1 + x, gy = wy1 + y;
        if (covered.data[gy * w + gx] != 0) continue;
        if (bubble != null &&
            (gx < bubble.x1 + 3 || gx >= bubble.x2 - 3 || gy < bubble.y1 + 3 || gy >= bubble.y2 - 3)) {
          continue;
        }
        ring.add(gy * w + gx);
      }
    }
    if (ring.length < plainFillRingPixels) continue;

    final colour = List<int>.generate(3, (c) {
      final values = [for (final i in ring) image.data[i * 3 + c]]..sort();
      return values[values.length ~/ 2];
    });
    var worstMean = 0.0;
    var most = 0;
    for (var c = 0; c < 3; c++) {
      var sum = 0;
      for (final i in ring) {
        final d = (image.data[i * 3 + c] - colour[c]).abs();
        sum += d;
        if (d > most) most = d;
      }
      worstMean = math.max(worstMean, sum / ring.length);
    }
    if (worstMean >= plainFillFlat || most > plainFillLineContrast) continue;

    for (var y = 0; y < wh; y++) {
      for (var x = 0; x < ww; x++) {
        if (own[y * ww + x] == 0) continue;
        final i = (wy1 + y) * w + wx1 + x;
        image.data[i * 3] = colour[0];
        image.data[i * 3 + 1] = colour[1];
        image.data[i * 3 + 2] = colour[2];
        networkMask.data[i] = 0;
      }
    }
    filled++;
  }
  return filled;
}

Uint8List _binary(GrayImage m) {
  final out = Uint8List(m.data.length);
  for (var i = 0; i < out.length; i++) {
    if (m.data[i] != 0) out[i] = 1;
  }
  return out;
}

/// Square dilation by [r] px (a (2r+1)² box), separable: rows, then columns.
Uint8List _dilate(Uint8List m, int w, int h, int r) {
  final rows = Uint8List(w * h);
  for (var y = 0; y < h; y++) {
    var last = -1 << 30; // the last set pixel at or left of x + r
    for (var x = 0; x < w + r; x++) {
      if (x < w && m[y * w + x] != 0) last = x;
      final at = x - r;
      if (at >= 0 && at < w && last >= at - r) rows[y * w + at] = 1;
    }
  }
  final out = Uint8List(w * h);
  for (var x = 0; x < w; x++) {
    var last = -1 << 30;
    for (var y = 0; y < h + r; y++) {
      if (y < h && rows[y * w + x] != 0) last = y;
      final at = y - r;
      if (at >= 0 && at < h && last >= at - r) out[at * w + x] = 1;
    }
  }
  return out;
}

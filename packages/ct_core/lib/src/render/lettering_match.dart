/// How like a font's letters a piece of lettering is (2026-12-06, "the
/// letters' silhouettes": way B of the font probe, the most accurate of five
/// — 97 % right on clear letters, 91 % on small blurred ones, against 13 %
/// and 9 % of comparing weight, slant and width). The text is drawn in each
/// font, each line brought to the original line's height; what counts is how
/// far the two inks are apart (chamfer distance, both ways) and how much the
/// widths differ. Pure: the drawing of the fonts is the app's.
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../image/raster.dart';

/// The ink of a picture: 1 where a letter is (dark on light, or light on
/// dark: the less common side is the ink).
class InkMask {
  InkMask(this.width, this.height, this.ink);

  final int width, height;
  final Uint8List ink;

  /// The ink of [image] by Otsu's threshold of the brightness.
  factory InkMask.of(RgbImage image) {
    final n = image.width * image.height;
    final lum = Uint8List(n);
    final hist = List<int>.filled(256, 0);
    final d = image.data;
    for (var i = 0; i < n; i++) {
      final v = (d[i * 3] * 299 + d[i * 3 + 1] * 587 + d[i * 3 + 2] * 114) ~/ 1000;
      lum[i] = v;
      hist[v]++;
    }
    var sum = 0.0;
    for (var t = 0; t < 256; t++) {
      sum += t * hist[t];
    }
    var sumB = 0.0, wB = 0, best = 0.0, thr = 128;
    for (var t = 0; t < 256; t++) {
      wB += hist[t];
      if (wB == 0) continue;
      final wF = n - wB;
      if (wF == 0) break;
      sumB += t * hist[t];
      final mB = sumB / wB, mF = (sum - sumB) / wF;
      final between = wB * wF * (mB - mF) * (mB - mF);
      if (between > best) {
        best = between;
        thr = t;
      }
    }
    final dark = Uint8List(n);
    var darkCount = 0;
    for (var i = 0; i < n; i++) {
      if (lum[i] <= thr) {
        dark[i] = 1;
        darkCount++;
      }
    }
    // Light letters on a dark plate: the ink is the light side.
    if (darkCount * 2 > n) {
      for (var i = 0; i < n; i++) {
        dark[i] = 1 - dark[i];
      }
    }
    return InkMask(image.width, image.height, dark);
  }

  /// Cut to the ink; null when there is none.
  InkMask? trimmed() {
    var x0 = width, y0 = height, x1 = -1, y1 = -1;
    for (var y = 0; y < height; y++) {
      final row = y * width;
      for (var x = 0; x < width; x++) {
        if (ink[row + x] == 1) {
          if (x < x0) x0 = x;
          if (x > x1) x1 = x;
          if (y < y0) y0 = y;
          y1 = y;
        }
      }
    }
    if (x1 < 0) return null;
    return _sub(x0, y0, x1 + 1, y1 + 1);
  }

  InkMask _sub(int x0, int y0, int x1, int y1) {
    final w = x1 - x0, h = y1 - y0;
    final out = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      out.setRange(y * w, (y + 1) * w, ink, (y0 + y) * width + x0);
    }
    return InkMask(w, h, out);
  }

  /// The lines of text, top to bottom, each cut to its ink: rows without
  /// ink part them; bits much lower than a line (dots, accents, noise) join
  /// the line next to them.
  List<InkMask> lines() {
    final rows = List<int>.filled(height, 0);
    for (var y = 0; y < height; y++) {
      var c = 0;
      for (var x = 0; x < width; x++) {
        c += ink[y * width + x];
      }
      rows[y] = c;
    }
    final gap = math.max(1, width ~/ 200);
    final spans = <(int, int)>[];
    int? start;
    for (var y = 0; y <= height; y++) {
      final inked = y < height && rows[y] > gap;
      if (inked && start == null) start = y;
      if (!inked && start != null) {
        spans.add((start, y));
        start = null;
      }
    }
    if (spans.isEmpty) return const [];
    final heights = [for (final s in spans) s.$2 - s.$1]..sort();
    final usual = heights[heights.length ~/ 2];
    final merged = <(int, int)>[];
    for (final s in spans) {
      if (s.$2 - s.$1 < usual * 0.45 && merged.isNotEmpty && s.$1 - merged.last.$2 < usual * 0.5) {
        merged[merged.length - 1] = (merged.last.$1, s.$2);
      } else {
        merged.add(s);
      }
    }
    return [
      for (final s in merged)
        if (s.$2 - s.$1 >= usual * 0.45) ?_sub(0, s.$1, width, s.$2).trimmed(),
    ];
  }

  /// Scaled to [w]×[h]: inked where at least half the area was.
  InkMask resized(int w, int h) {
    final out = Uint8List(w * h);
    final sx = width / w, sy = height / h;
    for (var y = 0; y < h; y++) {
      final fy0 = y * sy, fy1 = (y + 1) * sy;
      final yEnd = math.min(height, fy1.ceil());
      for (var x = 0; x < w; x++) {
        final fx0 = x * sx, fx1 = (x + 1) * sx;
        final xEnd = math.min(width, fx1.ceil());
        var inked = 0.0, area = 0.0;
        for (var yy = fy0.floor(); yy < yEnd; yy++) {
          final hy = math.min(fy1, yy + 1.0) - math.max(fy0, yy.toDouble());
          for (var xx = fx0.floor(); xx < xEnd; xx++) {
            final a = (math.min(fx1, xx + 1.0) - math.max(fx0, xx.toDouble())) * hy;
            area += a;
            if (ink[yy * width + xx] == 1) inked += a;
          }
        }
        if (area > 0 && inked * 2 >= area) out[y * w + x] = 1;
      }
    }
    return InkMask(w, h, out);
  }

  /// For every pixel, how far the nearest ink is (3-4 chamfer, in pixels).
  Float32List distanceToInk() {
    const inf = 1e9;
    final w = width, h = height;
    final d = Float32List(w * h);
    for (var i = 0; i < d.length; i++) {
      d[i] = ink[i] == 1 ? 0 : inf;
    }
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = y * w + x;
        var v = d[i];
        if (x > 0 && d[i - 1] + 3 < v) v = d[i - 1] + 3;
        if (y > 0) {
          if (d[i - w] + 3 < v) v = d[i - w] + 3;
          if (x > 0 && d[i - w - 1] + 4 < v) v = d[i - w - 1] + 4;
          if (x < w - 1 && d[i - w + 1] + 4 < v) v = d[i - w + 1] + 4;
        }
        d[i] = v;
      }
    }
    for (var y = h - 1; y >= 0; y--) {
      for (var x = w - 1; x >= 0; x--) {
        final i = y * w + x;
        var v = d[i];
        if (x < w - 1 && d[i + 1] + 3 < v) v = d[i + 1] + 3;
        if (y < h - 1) {
          if (d[i + w] + 3 < v) v = d[i + w] + 3;
          if (x < w - 1 && d[i + w + 1] + 4 < v) v = d[i + w + 1] + 4;
          if (x > 0 && d[i + w - 1] + 4 < v) v = d[i + w - 1] + 4;
        }
        d[i] = v;
      }
    }
    for (var i = 0; i < d.length; i++) {
      d[i] /= 3;
    }
    return d;
  }
}

/// How unlike the [drawn] lines (one font) are the [original] ones, line by
/// line (the same number): 0 is the same; lower is more alike. Each drawn
/// line is brought to its original's height (at most 40 pixels), its width
/// difference counted, then stretched over the original: the mean distance
/// of each one's ink to the other's, in letter heights. Lines count by their
/// width.
double silhouetteDistance(List<InkMask> original, List<InkMask> drawn) {
  assert(original.length == drawn.length);
  var total = 0.0, weight = 0.0;
  for (var i = 0; i < original.length; i++) {
    final o = original[i], d = drawn[i];
    final h = math.max(8, math.min(o.height, 40));
    final w = math.max(4, (o.width * h / o.height).round());
    final drawnWidth = d.width * h / d.height;
    final om = o.resized(w, h), dm = d.resized(w, h);
    final toO = om.distanceToInk(), toD = dm.distanceToInk();
    var sO = 0.0, nO = 0, sD = 0.0, nD = 0;
    for (var k = 0; k < om.ink.length; k++) {
      if (om.ink[k] == 1) {
        sO += toD[k];
        nO++;
      }
      if (dm.ink[k] == 1) {
        sD += toO[k];
        nD++;
      }
    }
    if (nO == 0 || nD == 0) return double.infinity;
    final chamfer = (sO / nO + sD / nD) / 2 / h;
    final widthGap = (math.log(drawnWidth / w)).abs();
    total += (chamfer * 10 + widthGap * 2) * w;
    weight += w;
  }
  return weight == 0 ? double.infinity : total / weight;
}

/// [text] cut into as many lines as [widths] (the picture's lines' ink
/// widths; the OCR gives a block's text, not where its lines break), words
/// kept whole: the cut whose lines' shares of the width are nearest the
/// picture's. [wordWidth] tells how wide a word is drawn (any font: the
/// proportions are what count; by default its length in letters). Lines
/// given in [text] (line breaks) are kept when there are as many.
List<String> splitTextLike(String text, List<int> widths, {double Function(String word)? wordWidth}) {
  final given = [
    for (final l in text.split('\n'))
      if (l.trim().isNotEmpty) l.trim(),
  ];
  if (given.length == widths.length) return given;
  final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  final lines = widths.length;
  if (lines <= 1) return [words.join(' ')];
  if (words.length <= lines) return [...words, for (var i = words.length; i < lines; i++) ''];
  final measure = wordWidth ?? (String w) => w.length.toDouble();
  final space = math.max(0.0, measure('a a') - 2 * measure('a'));
  final ww = [for (final w in words) measure(w)];
  final totalInk = widths.fold(0, (s, w) => s + w).toDouble();
  final target = [for (final w in widths) w / totalInk];
  final n = words.length;
  // Width of words i..j-1 on one line.
  double lineWidth(int i, int j) {
    var w = 0.0;
    for (var k = i; k < j; k++) {
      w += ww[k];
    }
    return w + space * (j - i - 1);
  }

  final all = lineWidth(0, n);
  // best[l][j]: the least error with lines 0..l-1 holding words 0..j-1.
  const inf = double.infinity;
  final best = List.generate(lines + 1, (_) => List<double>.filled(n + 1, inf));
  final from = List.generate(lines + 1, (_) => List<int>.filled(n + 1, 0));
  best[0][0] = 0;
  for (var l = 1; l <= lines; l++) {
    for (var j = l; j <= n - (lines - l); j++) {
      for (var i = l - 1; i < j; i++) {
        if (best[l - 1][i] == inf) continue;
        final share = lineWidth(i, j) / all - target[l - 1];
        final e = best[l - 1][i] + share * share;
        if (e < best[l][j]) {
          best[l][j] = e;
          from[l][j] = i;
        }
      }
    }
  }
  final out = List<String>.filled(lines, '');
  var j = n;
  for (var l = lines; l >= 1; l--) {
    final i = from[l][j];
    out[l - 1] = words.sublist(i, j).join(' ');
    j = i;
  }
  return out;
}

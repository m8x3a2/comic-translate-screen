// A probe (2026-12-06, the owner's question "how to find the most similar
// font better"): three ways to pick the program's font most like a bubble's
// lettering, scored where the right answer is known, and a sheet to judge by
// eye. Runs only with FONT_PROBE=<output folder>.
//
//   A — today's: weight, slant and width (three numbers) against each font
//       measured on a sample word.
//   B — the bubble's text drawn in each font and laid over the original:
//       how far the letters' silhouettes are apart (chamfer distance), and
//       the difference in width.
//   C — the same text drawn in each font; several shape measures (stroke
//       width, its contrast, ink density, width per letter, slant) taken the
//       same way from both.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:comic_translate/render/bundled_fonts.dart';
import 'package:comic_translate/render/font_match.dart';
import 'package:comic_translate/render/text_renderer.dart' show renderSample, toUiImage;
import 'package:ct_core/ct_core.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

final _out = Platform.environment['FONT_PROBE'];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'font matching: A, B, C',
    () async {
      final out = Directory(_out!)..createSync(recursive: true);
      final fonts = await _loadFonts();
      // ignore: avoid_print
      print('fonts: ${fonts.length}');
      final probe = _Probe(fonts);
      final report = StringBuffer();

      // 1. Known answers: lettering drawn in each font (small, as in a
      //    screenshot), capitals and ordinary text.
      const samples = [
        ["THAT'S THE WORK", 'OF A HERO, ALL', 'RIGHT.'],
        ['Sorry to bother you', 'so late... do you have', 'room for four?'],
      ];
      final hits = {
        for (final v in _variants) v: [0, 0],
      };
      var cases = 0;
      // Letters 26 px high (a clear screenshot) and 14 px (small and blurred
      // when enlarged, as on a phone's page seen whole).
      for (final size in [26.0, 14.0]) {
        hits.updateAll((_, _) => [0, 0]);
        cases = 0;
        for (final target in fonts.where((f) => !_textured.contains(f))) {
          for (final lines in samples) {
            final image = await _stack([for (final l in lines) await renderSample(l, target, size: size)]);
            if (image == null) continue;
            final block = _Block(target, size < 20 ? _enlarged(image, 2) : image, lines);
            cases++;
            for (final v in _variants) {
              final ranked = await probe.rank(v, block);
              final at = ranked.indexOf(target);
              if (at == 0) hits[v]![0]++;
              if (at >= 0 && at < 3) hits[v]![1]++;
            }
          }
        }
        report.writeln('Synthetic, letters ${size.round()} px: $cases cases (each font, capitals and ordinary text)');
        for (final v in _variants) {
          report.writeln(
            '  $v: top-1 ${(100 * hits[v]![0] / cases).toStringAsFixed(0)} %, '
            'top-3 ${(100 * hits[v]![1] / cases).toStringAsFixed(0)} %',
          );
        }
      }

      // 2. Real pages, by eye: Pepper&Carrot (the author's own hand lettering,
      //    no font of the program) and the owner's manga screenshots.
      final real = <_Block>[...await _pepper(), ...await _manga()];
      final sheet = StringBuffer()
        ..writeln('<!DOCTYPE html><meta charset="utf-8"><title>Подбор шрифта: сравнение</title>')
        ..writeln(
          '<style>body{font-family:sans-serif;background:#f4f4f4;margin:24px}'
          'table{border-collapse:collapse;margin-bottom:28px;background:#fff}'
          'td,th{border:1px solid #ccc;padding:6px;vertical-align:top;text-align:center}'
          'img{max-width:260px;max-height:160px}.n{font-size:12px;color:#444}</style>',
        )
        ..writeln('<h1>Подбор похожего шрифта: A, B, C</h1>')
        ..writeln(
          '<p>Слева оригинал, дальше три лучших шрифта каждого способа (тем же текстом). '
          'A — сегодняшний (толщина, наклон, ширина). B — сравнение силуэтов букв. '
          'C — набор признаков формы.</p>',
        );
      for (final block in real) {
        sheet.writeln('<table><tr><th>Оригинал</th>');
        for (final v in _variants) {
          sheet.writeln('<th colspan="3">$v</th>');
        }
        sheet.writeln('</tr><tr><td><img src="${await _png(block.image)}"><div class="n">${block.name}</div></td>');
        for (final v in _variants) {
          final ranked = await probe.rank(v, block);
          for (final f in ranked.take(3)) {
            final drawn = await _stack([for (final l in block.lines) await renderSample(l, f, size: 40)]);
            sheet.writeln('<td>${drawn == null ? '' : '<img src="${await _png(drawn)}">'}<div class="n">$f</div></td>');
          }
          if (ranked.isEmpty) sheet.writeln('<td colspan="3">не измерено</td>');
        }
        sheet.writeln('</tr></table>');
      }
      sheet.writeln('<pre>$report</pre>');
      File(p.join(out.path, 'font-compare.html')).writeAsStringSync(sheet.toString());
      File(p.join(out.path, 'font-compare.txt')).writeAsStringSync(report.toString());
      // ignore: avoid_print
      print(report);
    },
    skip: _out == null ? 'a probe: FONT_PROBE=<folder> runs it' : false,
    timeout: const Timeout(Duration(minutes: 40)),
  );
}

const _variants = ['A', 'B', 'C', 'D', 'E'];

/// Effect fonts (texture, cracks, drips, pixels): chosen on purpose, not
/// matched: as a blur of letters they look like any lettering.
const _textured = {
  'Rubik Glitch',
  'Rubik Spray Paint',
  'Rubik Burned',
  'Rubik Dirt',
  'Rubik Puddles',
  'Rubik Wet Paint',
  'Rubik Bubbles',
  'Press Start 2P',
};

/// Lettering to match: its picture (only the text), the text by lines and,
/// when known, the right font.
class _Block {
  _Block(this.name, this.image, this.lines);

  final String name;
  final RgbImage image;
  final List<String> lines;
}

Future<List<String>> _loadFonts() async {
  final out = <String>[];
  for (final f in bundledFonts) {
    final file = File(p.join('assets', 'fonts', f.regular));
    if (!file.existsSync()) continue;
    final loader = FontLoader(f.family)..addFont(file.readAsBytes().then((b) => ByteData.view(b.buffer)));
    await loader.load();
    out.add(f.family);
  }
  return out;
}

// --- pictures -------------------------------------------------------------

/// Pictures one under another, centred, on white; null when none.
Future<RgbImage?> _stack(List<RgbImage?> parts) async {
  final ok = [for (final x in parts) ?x];
  if (ok.isEmpty) return null;
  final w = ok.map((x) => x.width).reduce(math.max), h = ok.fold(0, (s, x) => s + x.height);
  final data = Uint8List(w * h * 3)..fillRange(0, w * h * 3, 255);
  var y0 = 0;
  for (final x in ok) {
    final dx = (w - x.width) ~/ 2;
    for (var y = 0; y < x.height; y++) {
      data.setRange(((y0 + y) * w + dx) * 3, ((y0 + y) * w + dx + x.width) * 3, x.data, y * x.width * 3);
    }
    y0 += x.height;
  }
  return RgbImage(w, h, data);
}

var _pngs = 0;

/// [image] saved next to the sheet; its address from the sheet.
Future<String> _png(RgbImage image) async {
  final ui.Image img = await toUiImage(image);
  final bytes = (await img.toByteData(format: ui.ImageByteFormat.png))!;
  img.dispose();
  final name = 'img/${_pngs++}.png';
  File(p.join(_out!, name))
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(bytes.buffer.asUint8List());
  return name;
}

/// [image] [f] times larger, smoothly (a small picture seen enlarged).
RgbImage _enlarged(RgbImage image, int f) {
  final w = image.width * f, h = image.height * f;
  final data = Uint8List(w * h * 3);
  for (var y = 0; y < h; y++) {
    final sy = math.min(image.height - 1.0, math.max(0.0, (y + 0.5) / f - 0.5));
    final y0 = sy.floor(), y1 = math.min(image.height - 1, y0 + 1), fy = sy - y0;
    for (var x = 0; x < w; x++) {
      final sx = math.min(image.width - 1.0, math.max(0.0, (x + 0.5) / f - 0.5));
      final x0 = sx.floor(), x1 = math.min(image.width - 1, x0 + 1), fx = sx - x0;
      for (var c = 0; c < 3; c++) {
        double at(int xx, int yy) => image.data[(yy * image.width + xx) * 3 + c].toDouble();
        final v = (at(x0, y0) * (1 - fx) + at(x1, y0) * fx) * (1 - fy) + (at(x0, y1) * (1 - fx) + at(x1, y1) * fx) * fy;
        data[(y * w + x) * 3 + c] = v.round();
      }
    }
  }
  return RgbImage(w, h, data);
}

Future<RgbImage> _decode(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  final img = (await codec.getNextFrame()).image;
  final rgba = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
  final rgb = Uint8List(img.width * img.height * 3);
  for (var i = 0, j = 0; i < rgb.length; i += 3, j += 4) {
    rgb[i] = rgba.getUint8(j);
    rgb[i + 1] = rgba.getUint8(j + 1);
    rgb[i + 2] = rgba.getUint8(j + 2);
  }
  final out = RgbImage(img.width, img.height, rgb);
  img.dispose();
  return out;
}

RgbImage _crop(RgbImage im, int x0, int y0, int x1, int y1) {
  final w = x1 - x0, h = y1 - y0;
  final data = Uint8List(w * h * 3);
  for (var y = 0; y < h; y++) {
    data.setRange(y * w * 3, (y + 1) * w * 3, im.data, ((y0 + y) * im.width + x0) * 3);
  }
  return RgbImage(w, h, data);
}

// --- real blocks ------------------------------------------------------------

Future<List<_Block>> _pepper() async {
  final out = <_Block>[];
  for (final name in ['en_E01P01', 'en_E06P05']) {
    // The boxes are on the full-size pages (the golden pictures are smaller).
    final dir = p.join('..', '..', 'test_data');
    final page = await _decode(p.join(dir, 'pages', 'peppercarrot', '$name.jpg'));
    final json = jsonDecode(File(p.join(dir, 'golden', '$name.json')).readAsStringSync()) as Map<String, Object?>;
    for (final b in (json['blocks'] as List).cast<Map<String, Object?>>()) {
      // Sound effects the OCR misread are no text to draw.
      if (!RegExp(
            r'^[A-Za-z.!?,:'
            "'"
            r' -]{6,}$',
          ).hasMatch('${b['text']}') ||
          RegExp('Clapalap|IaPIaP').hasMatch('${b['text']}')) {
        continue;
      }
      final xyxy = (b['xyxy'] as List).cast<num>().map((v) => v.toInt()).toList();
      final text = '${b['text']}';
      final image = _crop(page, xyxy[0], xyxy[1], xyxy[2], xyxy[3]);
      final lines = _Mask.of(image).lines();
      out.add(_Block('$name: $text', image, _splitText(text, [for (final l in lines) l.w])));
    }
  }
  return out;
}

/// [text] cut into lines of about the [widths] the picture's lines have.
List<String> _splitText(String text, List<int> widths) {
  final words = text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (widths.length <= 1) return [words.join(' ')];
  final total = widths.fold(0, (s, w) => s + w);
  final chars = text.replaceAll(RegExp(r'\s+'), ' ').length;
  final out = <String>[];
  var i = 0;
  for (var l = 0; l < widths.length; l++) {
    final want = chars * widths[l] / total;
    final line = <String>[];
    while (i < words.length &&
        (line.isEmpty || l == widths.length - 1 || (line.join(' ').length + words[i].length / 2) < want)) {
      line.add(words[i++]);
    }
    out.add(line.join(' '));
  }
  return out;
}

Future<List<_Block>> _manga() async {
  final dir = Platform.environment['FONT_PROBE_MANGA'];
  if (dir == null) return const [];
  final pages = {
    'a': await _decode(p.join(dir, 'Screenshot_2026-12-05-21-35-57-691_com.opera.browser.jpg')),
    'b': await _decode(p.join(dir, 'Screenshot_2026-12-05-21-36-00-474_com.opera.browser-edit.jpg')),
  };
  // Boxes around the text only, and the text by lines (read by eye).
  const blocks = [
    ('a', [80, 848, 282, 1000], ["THAT'S", 'THE WORK', 'OF A HERO,', 'ALL RIGHT.']),
    ('a', [182, 1462, 438, 1610], ['HE HAS', 'THREE VERY', 'SKILLED', 'BODYGUARDS.']),
    ('a', [830, 1430, 995, 1585], ['JUST LOOK AT', 'HOW HANDILY', 'THESE FOREST', 'MONSTERS', 'WERE', 'DEFEATED...']),
    ('a', [865, 1705, 987, 1785], ['DID HE DO', 'THIS ON', 'HIS OWN?']),
    ('b', [118, 210, 258, 362], ['DO YOU', 'HAVE', 'ROOM', 'FOR FOUR', 'ADULTS?']),
    ('b', [275, 185, 415, 307], ['SORRY TO', 'BOTHER', 'YOU SO', 'LATE...']),
    ('b', [80, 586, 224, 740], ['SORRY,', 'SIR...WE', 'ONLY HAVE', 'ONE ROOM', 'OPEN AT THE', 'MOMENT...']),
    ('b', [726, 938, 1016, 1027], ['—THE HERO—', 'ALFREED']),
    ('b', [810, 1138, 962, 1292], ['SORRY', 'ABOUT THAT.', "I'LL ONLY", 'CHARGE YOU', 'THE PRICE OF', 'ONE PERSON.']),
    ('b', [138, 1338, 274, 1472], ['ARE YOU', 'OKAY WITH', 'SHARING A', 'ROOM FOR', 'THE NIGHT?']),
  ];
  return [
    for (final (page, b, lines) in blocks)
      _Block('manga: ${lines.join(' ')}', _crop(pages[page]!, b[0], b[1], b[2], b[3]), lines),
  ];
}

// --- the ink -------------------------------------------------------------------

/// The ink of a picture: 1 where a letter is (dark on light).
class _Mask {
  _Mask(this.w, this.h, this.a, this.v);

  final int w, h;
  final Uint8List a;

  /// How inked each pixel is, 0 (paper) to 1 (the letters' colour): the
  /// grey of the edges kept.
  final Float32List v;

  /// Dark on light, by Otsu's threshold of the brightness.
  factory _Mask.of(RgbImage im) {
    final n = im.width * im.height;
    final lum = Uint8List(n);
    final hist = List<int>.filled(256, 0);
    for (var i = 0; i < n; i++) {
      final v = (im.data[i * 3] * 299 + im.data[i * 3 + 1] * 587 + im.data[i * 3 + 2] * 114) ~/ 1000;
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
    // The usual paper and ink brightness: the means of the two sides.
    var inkSum = 0.0, inkN = 0, paperSum = 0.0, paperN = 0;
    for (final v in lum) {
      if (v <= thr) {
        inkSum += v;
        inkN++;
      } else {
        paperSum += v;
        paperN++;
      }
    }
    final ink = inkN == 0 ? 0.0 : inkSum / inkN, paper = paperN == 0 ? 255.0 : paperSum / paperN;
    final span = math.max(1.0, paper - ink);
    return _Mask(
      im.width,
      im.height,
      Uint8List.fromList([for (final v in lum) v <= thr ? 1 : 0]),
      Float32List.fromList([for (final v in lum) ((paper - v) / span).clamp(0.0, 1.0)]),
    );
  }

  int get ink => a.fold(0, (s, v) => s + v);

  /// Cut to the ink; null when there is none.
  _Mask? trimmed() {
    var x0 = w, y0 = h, x1 = -1, y1 = -1;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (a[y * w + x] == 1) {
          x0 = math.min(x0, x);
          x1 = math.max(x1, x);
          y0 = math.min(y0, y);
          y1 = math.max(y1, y);
        }
      }
    }
    if (x1 < 0) return null;
    return sub(x0, y0, x1 + 1, y1 + 1);
  }

  _Mask sub(int x0, int y0, int x1, int y1) {
    final nw = x1 - x0, nh = y1 - y0;
    final b = Uint8List(nw * nh);
    final g = Float32List(nw * nh);
    for (var y = 0; y < nh; y++) {
      b.setRange(y * nw, (y + 1) * nw, a, (y0 + y) * w + x0);
      g.setRange(y * nw, (y + 1) * nw, v, (y0 + y) * w + x0);
    }
    return _Mask(nw, nh, b, g);
  }

  /// The lines of text, top to bottom, each cut to its ink.
  List<_Mask> lines() {
    final rows = [for (var y = 0; y < h; y++) a.sublist(y * w, (y + 1) * w).fold(0, (s, v) => s + v)];
    final gap = math.max(1, w ~/ 200);
    final spans = <(int, int)>[];
    int? start;
    for (var y = 0; y <= h; y++) {
      final inked = y < h && rows[y] > gap;
      if (inked && start == null) start = y;
      if (!inked && start != null) {
        spans.add((start, y));
        start = null;
      }
    }
    if (spans.isEmpty) return const [];
    // Bits much lower than a line (dots, accents, noise) join their neighbour.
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
        if (s.$2 - s.$1 >= usual * 0.45) ?sub(0, s.$1, w, s.$2).trimmed(),
    ];
  }

  /// Scaled to [nw]×[nh] (area average, then half the ink).
  _Mask resized(int nw, int nh) {
    final b = Uint8List(nw * nh);
    final g = Float32List(nw * nh);
    final sx = w / nw, sy = h / nh;
    for (var y = 0; y < nh; y++) {
      final fy0 = y * sy, fy1 = (y + 1) * sy;
      for (var x = 0; x < nw; x++) {
        final fx0 = x * sx, fx1 = (x + 1) * sx;
        var inked = 0.0, area = 0.0, grey = 0.0;
        for (var yy = fy0.floor(); yy < math.min(h, fy1.ceil()); yy++) {
          final hy = math.min(fy1, yy + 1.0) - math.max(fy0, yy.toDouble());
          for (var xx = fx0.floor(); xx < math.min(w, fx1.ceil()); xx++) {
            final hx = math.min(fx1, xx + 1.0) - math.max(fx0, xx.toDouble());
            area += hx * hy;
            inked += a[yy * w + xx] * hx * hy;
            grey += v[yy * w + xx] * hx * hy;
          }
        }
        b[y * nw + x] = area > 0 && inked / area >= 0.5 ? 1 : 0;
        g[y * nw + x] = area > 0 ? grey / area : 0;
      }
    }
    return _Mask(nw, nh, b, g);
  }

  /// Distance of every pixel to the nearest pixel with value [to] (3-4
  /// chamfer, in pixels).
  Float32List distanceTo(int to) {
    const inf = 1e9;
    final d = Float32List(w * h);
    for (var i = 0; i < d.length; i++) {
      d[i] = a[i] == to ? 0 : inf;
    }
    void relax(int i, int x, int y, double add) {
      if (x < 0 || y < 0 || x >= w || y >= h) return;
      final v = d[y * w + x] + add;
      if (v < d[i]) d[i] = v;
    }

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final i = y * w + x;
        relax(i, x - 1, y, 3);
        relax(i, x, y - 1, 3);
        relax(i, x - 1, y - 1, 4);
        relax(i, x + 1, y - 1, 4);
      }
    }
    for (var y = h - 1; y >= 0; y--) {
      for (var x = w - 1; x >= 0; x--) {
        final i = y * w + x;
        relax(i, x + 1, y, 3);
        relax(i, x, y + 1, 3);
        relax(i, x + 1, y + 1, 4);
        relax(i, x - 1, y + 1, 4);
      }
    }
    for (var i = 0; i < d.length; i++) {
      d[i] /= 3;
    }
    return d;
  }
}

// --- the three ways ----------------------------------------------------------

class _Probe {
  _Probe(this.fonts);

  final List<String> fonts;
  final _renders = <String, List<_Mask>?>{};
  Map<String, LetteringShape>? _shapes;

  /// The fonts, most like [block] first; empty when it cannot be measured.
  Future<List<String>> rank(String variant, _Block block) async {
    final mask = _Mask.of(block.image);
    final lines = mask.lines();
    if (lines.isEmpty) return const [];
    final scores = <String, double>{};
    switch (variant) {
      case 'A':
        final shape = _shapeOf(block, mask, lines);
        if (shape == null) return const [];
        final shapes = await _fontShapes();
        for (final e in shapes.entries) {
          if (_textured.contains(e.key)) continue;
          scores[e.key] = shape.distance(e.value);
        }
      case 'B' || 'C' || 'D' || 'E':
        if (lines.length != block.lines.length) return const [];
        final mine = variant == 'C' ? _features(lines, block.lines) : null;
        for (final f in fonts) {
          if (_textured.contains(f)) continue;
          final drawn = await _drawn(f, block.lines);
          if (drawn == null) continue;
          scores[f] = switch (variant) {
            'B' => await _programB(block, f),
            'D' => _grey(lines, drawn),
            'E' => _silhouette(lines, drawn) + _inkGap(lines, drawn) * 3,
            _ => _featureDistance(mine!, _features(drawn, block.lines)),
          };
        }
    }
    return scores.keys.toList()..sort((x, y) => scores[x]!.compareTo(scores[y]!));
  }

  // A: today's measure, on the block's lines found here.
  LetteringShape? _shapeOf(_Block block, _Mask mask, List<_Mask> lines) {
    final boxes = <TextLine>[];
    // The lines' boxes in the picture: found again by their rows.
    final rows = [for (var y = 0; y < mask.h; y++) mask.a.sublist(y * mask.w, (y + 1) * mask.w).contains(1)];
    var y = 0;
    for (var i = 0; i < lines.length && y < mask.h; i++) {
      while (y < mask.h && !rows[y]) {
        y++;
      }
      final top = y;
      while (y < mask.h && rows[y]) {
        y++;
      }
      boxes.add(TextLine.box(BBox(0, top, mask.w, y)));
    }
    final box = BBox(0, 0, block.image.width, block.image.height);
    final text = block.lines.join(' ');
    final style = measureSourceStyle(block.image, TextBlock(xyxy: box, lines: boxes, text: text, fontColor: [0, 0, 0]));
    return style == null ? null : LetteringShape.of(style, text, lines: boxes.length);
  }

  Future<Map<String, LetteringShape>> _fontShapes() async {
    if (_shapes != null) return _shapes!;
    const sample = 'Hamburgefonstiv';
    final out = <String, LetteringShape>{};
    for (final f in fonts) {
      final image = await renderSample(sample, f);
      if (image == null) continue;
      final box = BBox(0, 0, image.width, image.height);
      final style = measureSourceStyle(
        image,
        TextBlock(xyxy: box, lines: [TextLine.box(box)], text: sample, fontColor: [0, 0, 0]),
      );
      final shape = style == null ? null : LetteringShape.of(style, sample);
      if (shape != null) out[f] = shape;
    }
    return _shapes = out;
  }

  Future<List<_Mask>?> _drawn(String font, List<String> lines) async {
    final key = '$font\u0000${lines.join('\n')}';
    if (_renders.containsKey(key)) return _renders[key];
    final out = <_Mask>[];
    for (final l in lines) {
      final image = await renderSample(l, font, size: 48);
      final m = image == null ? null : _Mask.of(image).trimmed();
      if (m == null) return _renders[key] = null;
      out.add(m);
    }
    return _renders[key] = out;
  }

  // B: each drawn line brought to its original's height, its width
  // difference counted, then stretched over it: the mean distance of each
  // one's ink to the other's (in letter heights).
  double _silhouette(List<_Mask> original, List<_Mask> drawn) {
    var total = 0.0, weight = 0.0;
    for (var i = 0; i < original.length; i++) {
      final o = original[i], d = drawn[i];
      final h = math.max(8, math.min(o.h, 40));
      final ow = math.max(4, (o.w * h / o.h).round());
      final dwNatural = d.w * h / d.h;
      final om = o.resized(ow, h), dm = d.resized(ow, h);
      final toO = om.distanceTo(1), toD = dm.distanceTo(1);
      var sO = 0.0, nO = 0, sD = 0.0, nD = 0;
      for (var k = 0; k < om.a.length; k++) {
        if (om.a[k] == 1) {
          sO += toD[k];
          nO++;
        }
        if (dm.a[k] == 1) {
          sD += toO[k];
          nD++;
        }
      }
      if (nO == 0 || nD == 0) return double.infinity;
      final chamfer = (sO / nO + sD / nD) / 2 / h;
      final widthGap = (math.log(dwNatural / ow)).abs();
      total += (chamfer * 10 + widthGap * 2) * ow;
      weight += ow;
    }
    return total / weight;
  }

  // D: each drawn line shrunk (or grown) to its original's size with the
  // grey of its edges, so it blurs as the original did, and laid over it:
  // how unlike the two greys are (1 − correlation), and the width difference.
  double _grey(List<_Mask> original, List<_Mask> drawn) {
    var total = 0.0, weight = 0.0;
    for (var i = 0; i < original.length; i++) {
      final o = original[i], d = drawn[i];
      final h = math.min(o.h, 40);
      final ow = math.max(4, (o.w * h / o.h).round());
      final om = o.h == h ? o : o.resized(ow, h), dm = d.resized(om.w, om.h);
      final n = om.v.length;
      var mo = 0.0, md = 0.0;
      for (var k = 0; k < n; k++) {
        mo += om.v[k];
        md += dm.v[k];
      }
      mo /= n;
      md /= n;
      var cov = 0.0, vo = 0.0, vd = 0.0;
      for (var k = 0; k < n; k++) {
        final a = om.v[k] - mo, b = dm.v[k] - md;
        cov += a * b;
        vo += a * a;
        vd += b * b;
      }
      final corr = vo == 0 || vd == 0 ? 0.0 : cov / math.sqrt(vo * vd);
      final widthGap = (math.log(d.w * om.h / d.h / om.w)).abs();
      // The mean grey is the ink's amount, kept when a picture is shrunk or
      // blurred: thin lettering is told from heavy of the same outline.
      final inkGap = (math.log(math.max(1e-3, md) / math.max(1e-3, mo))).abs();
      total += ((1 - corr) * 5 + widthGap * 2 + inkGap * 3) * om.w;
      weight += om.w;
    }
    return total / weight;
  }

  /// B as the program does it ([letteringOf], [matchFonts]).
  Future<double> _programB(_Block block, String font) async {
    final lettering = letteringOf(block.image, block.lines.join('\n'));
    if (lettering == null) return double.infinity;
    final m = await matchFonts(lettering, [font]);
    return m.isEmpty ? double.infinity : m.first.distance;
  }

  // E's addition: the ink's amount at the original's own size (the mean
  // grey, kept when shrunk or blurred), weighted by width.
  double _inkGap(List<_Mask> original, List<_Mask> drawn) {
    var total = 0.0, weight = 0.0;
    for (var i = 0; i < original.length; i++) {
      final o = original[i], dm = drawn[i].resized(o.w, o.h);
      var mo = 0.0, md = 0.0;
      for (var k = 0; k < o.v.length; k++) {
        mo += o.v[k];
        md += dm.v[k];
      }
      total += (math.log(math.max(1e-3, md) / math.max(1e-3, mo))).abs() * o.w;
      weight += o.w;
    }
    return total / weight;
  }

  // C: measures taken the same way from the original and the drawn lines.
  List<double> _features(List<_Mask> lines, List<String> texts) {
    final stroke = <double>[], ridge = <double>[];
    var density = 0.0, perLetter = 0.0, slant = 0.0, weight = 0.0;
    for (var i = 0; i < lines.length; i++) {
      final h = 40;
      final m = lines[i].resized(math.max(4, (lines[i].w * h / lines[i].h).round()), h);
      final inside = m.distanceTo(0);
      for (var y = 1; y < m.h - 1; y++) {
        for (var x = 1; x < m.w - 1; x++) {
          final k = y * m.w + x;
          if (m.a[k] == 0) continue;
          stroke.add(inside[k]);
          // A ridge: no neighbour deeper inside the stroke.
          if (inside[k] >= inside[k - 1] &&
              inside[k] >= inside[k + 1] &&
              inside[k] >= inside[k - m.w] &&
              inside[k] >= inside[k + m.w]) {
            ridge.add(inside[k]);
          }
        }
      }
      final letters = texts[i].replaceAll(' ', '').length + texts[i].split(' ').length * 0.4;
      final wgt = m.w.toDouble();
      density += m.ink / (m.w * m.h) * wgt;
      perLetter += m.w / h / math.max(1, letters) * wgt;
      slant += _slant(m) * wgt;
      weight += wgt;
    }
    ridge.sort();
    stroke.sort();
    double q(List<double> v, double f) => v.isEmpty ? 1 : v[(f * (v.length - 1)).round()];
    final width = q(ridge, 0.5) * 2 / 40;
    final contrast = (q(ridge, 0.9) - q(ridge, 0.2)) / math.max(0.5, q(ridge, 0.5));
    return [width, contrast, density / weight, perLetter / weight, slant / weight];
  }

  static double _slant(_Mask m) {
    var best = 0.0, bestScore = -1.0;
    for (var s = -0.4; s <= 0.41; s += 0.05) {
      final cols = List<int>.filled(m.w + m.h, 0);
      for (var y = 0; y < m.h; y++) {
        final shift = (s * (m.h - y)).round() + m.h ~/ 2;
        for (var x = 0; x < m.w; x++) {
          if (m.a[y * m.w + x] == 1) {
            final c = x - shift + m.h;
            if (c >= 0 && c < cols.length) cols[c]++;
          }
        }
      }
      final score = cols.fold(0.0, (t, c) => t + c * c);
      if (score > bestScore) {
        bestScore = score;
        best = s;
      }
    }
    return best;
  }

  double _featureDistance(List<double> a, List<double> b) {
    double lr(double x, double y) => (math.log(math.max(1e-3, x) / math.max(1e-3, y))).abs();
    return lr(a[0], b[0]) / 0.15 +
        (a[1] - b[1]).abs() / 0.3 +
        lr(a[2], b[2]) / 0.15 +
        lr(a[3], b[3]) / 0.10 +
        (a[4] - b[4]).abs() / 0.08;
  }
}

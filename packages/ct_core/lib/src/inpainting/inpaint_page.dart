/// Page-level inpainting: fast flat fill of uniform speech bubbles, then the
/// network on what remains, by patches or on the whole page. Port of
/// `InpaintingHandler.inpaint_image` and its helpers (`pipeline/inpainting.py`,
/// `pipeline/inpainting_boxes.py`).
library;

import 'dart:math' as math;
import 'dart:typed_data';

import '../image/raster.dart';
import '../imaging/contours.dart';
import '../imaging/mahotas.dart';
import '../imaging/morphology.dart';
import '../imaging/pil.dart';
import '../imaging/py_compat.dart';
import '../model/geometry.dart';
import '../model/text_block.dart';
import '../plugins/engines.dart';
import 'flat_background.dart';
import 'mask.dart';
import 'plain_fill.dart';

const fastFillBubbleInset = 7;
const fastFillUniformColorTolerance = 12;
const fastFillMinUniformCoverage = 0.94;

final _f32 = Float32List(1);
double _fround(double v) {
  _f32[0] = v;
  return _f32[0];
}

/// Runs the inpainting network on an image region (`inpainter_cache(...)`).
typedef InpaintRegion = Future<RgbImage> Function(RgbImage image, GrayImage mask);

/// Blocks whose text is removed (`inpaint_blk_list` of the original batch
/// run): with translations, blocks that have text and a renderable
/// translation; otherwise blocks with text; otherwise every block (e.g.
/// straight from detection). Blocks the translator left out
/// ([TextBlock.untranslated]) keep their lettering.
List<TextBlock> selectInpaintBlocks(List<TextBlock> all) {
  final blocks = [
    for (final b in all)
      if (!b.untranslated) b,
  ];
  bool hasRenderable(TextBlock b) => b.translation.trim().isNotEmpty && _alnum.hasMatch(b.translation);
  if (blocks.any((b) => b.translation.trim().isNotEmpty)) {
    return [
      for (final b in blocks)
        if (b.text.trim().isNotEmpty && hasRenderable(b)) b,
    ];
  }
  if (blocks.any((b) => b.text.trim().isNotEmpty)) {
    return [
      for (final b in blocks)
        if (b.text.trim().isNotEmpty) b,
    ];
  }
  return [for (final b in blocks) b.copy()..text = 'text'];
}

final _alnum = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// What [inpaintPage] did, for logs and tests.
class InpaintReport {
  int fastFilledBlocks = 0;

  /// Texts on one-colour paper filled without the network ([fillPlainTexts]).
  int plainFilledTexts = 0;
  String mode = 'none';
  int patches = 0;
  final List<String> notes = [];
}

/// `merge_overlapping_padded_boxes`: pads `(x, y, w, h)` boxes and merges
/// those that touch, returning `(x1, y1, x2, y2)`.
List<(int, int, int, int)> mergeOverlappingPaddedBoxes(
  Iterable<(int, int, int, int)> boxes,
  int width,
  int height, {
  int pad = 32,
}) {
  final merged = <(int, int, int, int)>[];
  for (final (x, y, w, h) in boxes) {
    final x1 = math.max(0, x - pad), y1 = math.max(0, y - pad);
    final x2 = math.min(width, x + w + pad), y2 = math.min(height, y + h + pad);
    var done = false;
    for (var i = 0; i < merged.length; i++) {
      final (mx1, my1, mx2, my2) = merged[i];
      if (!(x2 < mx1 || x1 > mx2 || y2 < my1 || y1 > my2)) {
        merged[i] = (math.min(x1, mx1), math.min(y1, my1), math.max(x2, mx2), math.max(y2, my2));
        done = true;
        break;
      }
    }
    if (!done) merged.add((x1, y1, x2, y2));
  }
  var changed = true;
  while (changed) {
    changed = false;
    for (var i = 0; i < merged.length; i++) {
      for (var j = merged.length - 1; j > i; j--) {
        final (mx1, my1, mx2, my2) = merged[i];
        final (nx1, ny1, nx2, ny2) = merged[j];
        if (!(mx2 < nx1 || mx1 > nx2 || my2 < ny1 || my1 > ny2)) {
          merged[i] = (math.min(mx1, nx1), math.min(my1, ny1), math.max(mx2, nx2), math.max(my2, ny2));
          merged.removeAt(j);
          changed = true;
        }
      }
    }
  }
  return merged;
}

/// `inpaint_image`: cleans [mask]ed text from [image]. Uniform bubbles are
/// filled with their background colour; the rest goes to [inpainter], by
/// patches when that costs less than a full-page pass, and what it redrew
/// over a flat background is evened out ([snapToFlatBackground]). Returns the cleaned
/// page (pixels outside the mask unchanged).
Future<RgbImage> inpaintPage(
  RgbImage image,
  GrayImage mask,
  InpaintConfig config,
  InpaintRegion inpainter, {
  List<TextBlock>? blocks,
  InpaintReport? report,
}) async {
  report ??= InpaintReport();
  if (!mask.data.any((v) => v != 0)) return image.clone();

  final (workingImage, workingMask, cleaned) = applyFastBubbleCleanup(image, mask, blocks, report: report);
  report.fastFilledBlocks = cleaned;
  // A two-value mask (see generateMask): the network gets the letters only.
  for (var i = 0; i < mask.data.length; i++) {
    if (!isNetworkMaskValue(mask.data[i])) workingMask.data[i] = 0;
  }
  if (config.plainFill) report.plainFilledTexts = fillPlainTexts(workingImage, workingMask, mask, blocks: blocks);
  if (!workingMask.data.any((v) => v != 0)) {
    report.mode = 'fast-fill-only';
    return workingImage;
  }
  final contours = findContours(workingMask);
  if (contours.isEmpty) return workingImage;

  final boxes = [for (final c in contours) boundingRect(c)];
  final merged = mergeOverlappingPaddedBoxes(boxes, workingImage.width, workingImage.height);
  if (merged.isEmpty) return workingImage;

  // Cost model of the original: patch pixels (min 128 px, multiple of 8,
  // plus a per-patch overhead) against one pass over the scaled page.
  final hImg = workingImage.height, wImg = workingImage.width;
  final maxSize = switch (config.strategy) {
    HdStrategy.resize => config.resizeLimit,
    HdStrategy.original => math.max(hImg, wImg),
    HdStrategy.crop => 1024,
  };
  final scale = math.min(1.0, maxSize / math.max(hImg, wImg));
  final fullPixels = math.max(1, pyRound(wImg * scale)) * math.max(1, pyRound(hImg * scale));
  var patchPixels = 0;
  for (final (x1, y1, x2, y2) in merged) {
    final w = math.max(0, x2 - x1), h = math.max(0, y2 - y1);
    patchPixels += math.max(128, (w / 8.0).ceil() * 8) * math.max(128, (h / 8.0).ceil() * 8);
  }
  final usePatches = patchPixels + (merged.length - 1) * 50000 < fullPixels;

  if (!usePatches) {
    report.mode = 'full';
    final out = await inpainter(workingImage, workingMask);
    snapToFlatBackground(out, workingMask);
    return out;
  }
  report.mode = 'patches';
  report.patches = merged.length;
  final out = workingImage.clone();
  for (final (x1, y1, x2, y2) in merged) {
    final box = BBox(x1, y1, x2, y2);
    final patch = await inpainter(workingImage.crop(box), workingMask.crop(box));
    for (var y = y1; y < y2; y++) {
      out.data.setRange(out.offset(x1, y), out.offset(x2, y), patch.data, patch.offset(0, y - y1));
    }
  }
  snapToFlatBackground(out, workingMask);
  return out;
}

/// `_get_fast_fill_bounds`.
BBox? fastFillBounds(TextBlock block, int imageWidth, int imageHeight) {
  final bubble = block.bubbleXyxy;
  if (block.textClass == TextClass.bubble && bubble != null) {
    return adjustTextLineCoordinates(bubble, 10, 10, imageWidth, imageHeight);
  }
  return adjustTextLineCoordinates(block.xyxy, 10, 10, imageWidth, imageHeight);
}

GrayImage _sub(GrayImage m, BBox b) => m.crop(b);

void _putSub(GrayImage target, BBox b, GrayImage values) {
  for (var y = 0; y < values.height; y++) {
    target.data.setRange(
      (b.y1 + y) * target.width + b.x1,
      (b.y1 + y) * target.width + b.x1 + values.width,
      values.data,
      y * values.width,
    );
  }
}

int _count(GrayImage m) {
  var n = 0;
  for (final v in m.data) {
    if (v != 0) n++;
  }
  return n;
}

GrayImage _where(int w, int h, bool Function(int i) f) {
  final out = Uint8List(w * h);
  for (var i = 0; i < w * h; i++) {
    if (f(i)) out[i] = 1;
  }
  return GrayImage(w, h, out);
}

/// What one [applyFastBubbleCleanup] asks of the unchanged page several
/// times per block: the block masks and the bubble interiors.
class _PageCache {
  _PageCache(this.image);

  final RgbImage image;
  final _blocks = <TextBlock, BlockMask?>{};
  final _clips = <(TextBlock, BBox), GrayImage?>{};

  /// `build_block_mask_data(..., clip_to_bubble=True)`, null on errors too.
  BlockMask? blockMask(TextBlock block) => _blocks.putIfAbsent(block, () {
    try {
      return buildBlockMaskData(image, block, requireTextOrTranslation: false, clipToBubble: true);
    } catch (_) {
      return null;
    }
  });

  /// The fast-fill bubble interior of [block] placed at [bounds].
  GrayImage? bubbleClip(TextBlock block, BBox bounds) => _clips.putIfAbsent(
    (block, bounds),
    () => buildBubbleClipMask(
      bounds.width,
      bounds.height,
      bounds,
      block.bubbleXyxy,
      inset: fastFillBubbleInset,
      image: image,
      seedBbox: block.xyxy,
    ),
  );
}

/// `_apply_fast_bubble_cleanup`: fills uniform bubbles; returns the image,
/// the mask that still needs the network, and how many blocks were filled.
(RgbImage, GrayImage, int) applyFastBubbleCleanup(
  RgbImage image,
  GrayImage mask,
  List<TextBlock>? blocks, {
  InpaintReport? report,
}) {
  final cleaned = image.clone();
  final residual = GrayImage(mask.width, mask.height, Uint8List.fromList(mask.data));
  if (blocks == null || blocks.isEmpty || !mask.data.any((v) => v != 0)) return (cleaned, residual, 0);

  final cache = _PageCache(image);
  var cleanedBlocks = 0;
  final cleanedBubbles = <TextBlock>[];
  final fills = <TextBlock, List<double>>{};
  for (final (idx, block) in blocks.indexed) {
    if (block.textClass != TextClass.bubble || block.bubbleXyxy == null) continue;
    final bounds = fastFillBounds(block, image.width, image.height);
    if (bounds == null || bounds.isEmpty) continue;
    final residualCrop = _sub(residual, bounds);
    if (!residualCrop.data.any((v) => v != 0)) continue;
    var cropMask = toMask255(residualCrop);

    final bubbleClip = cache.bubbleClip(block, bounds);
    var (uniform, reason) = isFastFillBubbleBackgroundUniform(image, block, bounds, cropMask, bubbleClip: bubbleClip);
    if (uniform) {
      final routing = _fastFillUniformityMask(cache.blockMask(block), bounds, cropMask);
      (uniform, reason) = isFastFillBubbleBackgroundUniform(image, block, bounds, routing, bubbleClip: bubbleClip);
    }
    if (!uniform) {
      report?.notes.add('block[$idx] routed to NN ($reason)');
      continue;
    }

    cropMask = clipMaskComponentsToBubble(
      cropMask,
      bounds,
      block.bubbleXyxy,
      inset: fastFillBubbleInset,
      image: image,
      seedBbox: block.xyxy,
      clip: bubbleClip,
    );
    if (_count(cropMask) <= 0) continue;
    var (ok, why, fill) = _fastFillBlock(cleaned, residual, block, bounds, cropMask);
    if (!ok) {
      final fallback = cache.blockMask(block);
      if (fallback == null) {
        report?.notes.add('block[$idx] fast fill failed without fallback ($why)');
        continue;
      }
      final (fbOk, fbWhy, fbFill) = _fastFillBlock(cleaned, residual, block, fallback.bounds, fallback.mask);
      if (!fbOk) {
        report?.notes.add('block[$idx] fast fill failed ($why; fallback $fbWhy)');
        continue;
      }
      why = 'fallback:$fbWhy';
      fill = fbFill;
      if (fallback.bounds != bounds) {
        final retry = _sub(residual, bounds);
        if (retry.data.any((v) => v != 0)) {
          final (rOk, rWhy, _) = _fastFillBlock(cleaned, residual, block, bounds, toMask255(retry));
          why = rOk ? '$why+retry:$rWhy' : '$why+retry_failed:$rWhy';
        }
      }
      ok = true;
    }
    cleanedBlocks++;
    cleanedBubbles.add(block);
    if (fill != null) fills[block] = fill;
    report?.notes.add('block[$idx] fast-filled ($why)');
  }

  if (cleanedBlocks > 0) {
    // Drop residual mask that spilled outside the cleaned bubbles' interiors.
    final w = mask.width, h = mask.height;
    final scope = Uint8List(w * h), allowed = Uint8List(w * h);
    for (final b in cleanedBubbles) {
      final bb = fastFillBounds(b, image.width, image.height);
      if (bb == null) continue;
      final clip = cache.bubbleClip(b, bb);
      for (var y = bb.y1; y < bb.y2; y++) {
        for (var x = bb.x1; x < bb.x2; x++) {
          scope[y * w + x] = 1;
          if (clip != null && clip.data[(y - bb.y1) * bb.width + (x - bb.x1)] != 0) allowed[y * w + x] = 1;
        }
      }
      // Letters in the bubble's own text box stay for the network: by the
      // bubble's edge they fall outside its interior, so they were neither
      // filled nor cleaned (the owner's phone, 2026-12-09: bits of "F" and
      // "a" left in a bubble of Pepper&Carrot E06P05). The outline is not
      // a letter: it still goes.
      final t = b.xyxy.clampTo(w, h);
      for (var y = t.y1; y < t.y2; y++) {
        for (var x = t.x1; x < t.x2; x++) {
          if (isNetworkMaskValue(mask.data[y * w + x])) allowed[y * w + x] = 1;
        }
      }
    }
    // Unlike the original, the letters of blocks left to the network stay:
    // a touching bubble's box often covers part of them.
    for (final b in blocks) {
      if (cleanedBubbles.contains(b)) continue;
      final own = cache.blockMask(b);
      if (own == null) continue;
      final ob = own.bounds;
      for (var y = ob.y1; y < ob.y2; y++) {
        for (var x = ob.x1; x < ob.x2; x++) {
          if (own.mask.data[(y - ob.y1) * own.mask.width + (x - ob.x1)] != 0) allowed[y * w + x] = 1;
        }
      }
    }
    for (var i = 0; i < w * h; i++) {
      if (residual.data[i] != 0 && scope[i] != 0 && allowed[i] == 0) residual.data[i] = 0;
    }
    // The letters left by the edge: the network paints them grey when the
    // bubble's border or the art behind it is near (the owner's phone,
    // 2026-12-09: a smudge under "people" in Pepper&Carrot E06P05). Those
    // with only the bubble's colour around get it as the rest of the bubble.
    for (final b in cleanedBubbles) {
      final fill = fills[b];
      if (fill == null) continue;
      final filled = fillEdgeLetters(image, cleaned, mask, residual, b.xyxy.clampTo(w, h), fill);
      if (filled > 0) report?.notes.add('block[${blocks.indexOf(b)}] edge letters filled ($filled px)');
    }
  }
  return (cleaned, residual, cleanedBlocks);
}

/// How far around a letter by a bubble's edge must be the bubble's colour
/// alone for [fillEdgeLetters] to paint it (pixels, beyond the mask).
const edgeLetterRing = 3;

/// How close to the bubble's colour a pixel around such a letter must be.
const edgeLetterTolerance = 40;

/// Paints with [fill] the letters still left to the network in [box] (a
/// flat-filled bubble's text box) whose surroundings in [image] — the
/// [edgeLetterRing] pixels beyond the mask — are all of that colour (a few
/// strays aside): no border, no art next to them. Their margin goes too.
/// Returns the pixels painted; those leave [residual].
int fillEdgeLetters(RgbImage image, RgbImage cleaned, GrayImage mask, GrayImage residual, BBox box, List<double> fill) {
  final w = mask.width, h = mask.height;
  if (box.isEmpty) return 0;
  final colour = [for (final c in fill) c.round().clamp(0, 255)];
  bool candidate(int i) => residual.data[i] != 0 && isNetworkMaskValue(mask.data[i]);
  final seen = Uint8List(box.width * box.height);
  var painted = 0;
  for (var y0 = box.y1; y0 < box.y2; y0++) {
    for (var x0 = box.x1; x0 < box.x2; x0++) {
      final start = y0 * w + x0;
      if (seen[(y0 - box.y1) * box.width + x0 - box.x1] != 0 || !candidate(start)) continue;
      // One letter (or piece of one): 8-connected, inside the box.
      final letter = <int>[start];
      seen[(y0 - box.y1) * box.width + x0 - box.x1] = 1;
      for (var k = 0; k < letter.length; k++) {
        final x = letter[k] % w, y = letter[k] ~/ w;
        for (var dy = -1; dy <= 1; dy++) {
          for (var dx = -1; dx <= 1; dx++) {
            final nx = x + dx, ny = y + dy;
            if (nx < box.x1 || ny < box.y1 || nx >= box.x2 || ny >= box.y2) continue;
            final s = (ny - box.y1) * box.width + nx - box.x1;
            if (seen[s] != 0 || !candidate(ny * w + nx)) continue;
            seen[s] = 1;
            letter.add(ny * w + nx);
          }
        }
      }
      // The letter with its mask around it (margin, neighbours), then the
      // ring beyond: a local grid of distances.
      var lx1 = w, ly1 = h, lx2 = 0, ly2 = 0;
      for (final i in letter) {
        lx1 = math.min(lx1, i % w);
        lx2 = math.max(lx2, i % w + 1);
        ly1 = math.min(ly1, i ~/ w);
        ly2 = math.max(ly2, i ~/ w + 1);
      }
      const reach = letterMaskMargin + 1 + edgeLetterRing;
      final gx1 = math.max(0, lx1 - reach), gy1 = math.max(0, ly1 - reach);
      final gx2 = math.min(w, lx2 + reach), gy2 = math.min(h, ly2 + reach);
      final gw = gx2 - gx1, gh = gy2 - gy1;
      // Chebyshev distance from the letter, up to reach + 1.
      final dist = Uint8List(gw * gh)..fillRange(0, gw * gh, reach + 1);
      for (final i in letter) {
        dist[(i ~/ w - gy1) * gw + i % w - gx1] = 0;
      }
      for (var pass = 0; pass < reach; pass++) {
        for (var y = 0; y < gh; y++) {
          for (var x = 0; x < gw; x++) {
            if (dist[y * gw + x] != pass) continue;
            for (var dy = -1; dy <= 1; dy++) {
              for (var dx = -1; dx <= 1; dx++) {
                final nx = x + dx, ny = y + dy;
                if (nx < 0 || ny < 0 || nx >= gw || ny >= gh) continue;
                if (dist[ny * gw + nx] > pass + 1) dist[ny * gw + nx] = pass + 1;
              }
            }
          }
        }
      }
      var ring = 0, same = 0;
      final paint = <int>[];
      for (var y = 0; y < gh; y++) {
        for (var x = 0; x < gw; x++) {
          final d = dist[y * gw + x];
          if (d > reach) continue;
          final i = (gy1 + y) * w + gx1 + x;
          // The letter's margin and its own soft edge, which the mask may
          // miss: painted with it.
          if (d <= letterMaskMargin || (d == letterMaskMargin + 1 && mask.data[i] != 0)) {
            paint.add(i);
            continue;
          }
          // Other letters are not what is around; masked art is (a margin
          // spilled over the art must not turn it into the bubble).
          if (isNetworkMaskValue(mask.data[i])) continue;
          ring++;
          var near = true;
          for (var c = 0; c < 3; c++) {
            if ((image.data[i * 3 + c] - colour[c]).abs() > edgeLetterTolerance) near = false;
          }
          if (near) same++;
        }
      }
      if (ring < 8 || same < ring * 0.95) continue;
      for (final i in paint) {
        cleaned.data[i * 3] = colour[0];
        cleaned.data[i * 3 + 1] = colour[1];
        cleaned.data[i * 3 + 2] = colour[2];
        residual.data[i] = 0;
      }
      painted += paint.length;
    }
  }
  return painted;
}

/// `_is_fast_fill_bubble_background_uniform`: flat fill only when the bubble
/// background has one colour everywhere (no artwork showing through).
/// [bubbleClip], when given, is this bubble's interior at [bounds] already
/// built by [buildBubbleClipMask].
(bool, String) isFastFillBubbleBackgroundUniform(
  RgbImage image,
  TextBlock block,
  BBox bounds,
  GrayImage cropMask, {
  GrayImage? bubbleClip,
}) {
  final crop = image.crop(bounds);
  final cw = crop.width, ch = crop.height;
  if (cw == 0 || ch == 0) return (false, 'bubble-background-invalid');
  final bubble =
      bubbleClip ??
      buildBubbleClipMask(
        cw,
        ch,
        bounds,
        block.bubbleXyxy,
        inset: fastFillBubbleInset,
        image: image,
        seedBbox: block.xyxy,
      );
  if (bubble == null) return (false, 'bubble-background-unavailable');

  final binary = toMask01(cropMask);
  final halo = imkDilate(binary, StructuringElement.rect(5, 5), iterations: 2);
  final sample = _where(cw, ch, (i) => bubble.data[i] != 0 && halo.data[i] == 0);
  final sampleCount = _count(sample);
  if (sampleCount < 64) return (false, 'bubble-background-too-small:$sampleCount');

  // Channel histograms of the crop where [m] (and [m2]) is set, within the
  // given rows and columns.
  List<ByteHistogram> histograms(Uint8List m, {Uint8List? m2, int x1 = 0, int y1 = 0, int? x2, int? y2}) {
    final hs = [ByteHistogram(), ByteHistogram(), ByteHistogram()];
    final d = crop.data;
    for (var y = y1; y < (y2 ?? ch); y++) {
      for (var x = x1; x < (x2 ?? cw); x++) {
        final i = y * cw + x;
        if (m[i] == 0 || (m2 != null && m2[i] == 0)) continue;
        hs[0].add(d[i * 3]);
        hs[1].add(d[i * 3 + 1]);
        hs[2].add(d[i * 3 + 2]);
      }
    }
    return hs;
  }

  List<double> median(List<ByteHistogram> hs) => [for (final h in hs) h.median()];

  final med = median(histograms(sample.data));
  var close = 0;
  for (var i = 0; i < cw * ch; i++) {
    if (sample.data[i] == 0) continue;
    var ok = true;
    for (var c = 0; c < 3; c++) {
      if ((crop.data[i * 3 + c] - med[c]).abs() > fastFillUniformColorTolerance) {
        ok = false;
        break;
      }
    }
    if (ok) close++;
  }
  final coverage = close / sampleCount;
  if (coverage < fastFillMinUniformCoverage) return (false, 'bubble-background-nonuniform:coverage=$coverage');

  var bx1 = cw, by1 = ch, bx2 = -1, by2 = -1;
  for (var y = 0; y < ch; y++) {
    for (var x = 0; x < cw; x++) {
      if (bubble.data[y * cw + x] == 0) continue;
      if (x < bx1) bx1 = x;
      if (x > bx2) bx2 = x;
      if (y < by1) by1 = y;
      if (y > by2) by2 = y;
    }
  }
  if (bx2 >= 0) {
    by2 += 1;
    bx2 += 1;
    final minCount = math.max(64, pyRound(sampleCount * 0.015));
    for (var gy = 0; gy < 3; gy++) {
      final cy1 = by1 + pyRound(gy * (by2 - by1) / 3), cy2 = by1 + pyRound((gy + 1) * (by2 - by1) / 3);
      for (var gx = 0; gx < 3; gx++) {
        final cx1 = bx1 + pyRound(gx * (bx2 - bx1) / 3), cx2 = bx1 + pyRound((gx + 1) * (bx2 - bx1) / 3);
        final cell = histograms(
          sample.data,
          x1: math.max(0, cx1),
          y1: math.max(0, cy1),
          x2: math.min(cw, cx2),
          y2: math.min(ch, cy2),
        );
        if (cell[0].length < minCount) continue;
        final cm = median(cell);
        final shift = [for (var c = 0; c < 3; c++) (cm[c] - med[c]).abs()].reduce(math.max);
        if (shift > fastFillUniformColorTolerance) {
          return (false, 'bubble-background-nonuniform:spatial-color-shift=$shift,cell=$gy:$gx');
        }
      }
    }
  }

  final maskedHist = histograms(bubble.data, m2: binary.data);
  final maskedCount = maskedHist[0].length;
  final bubbleCount = _count(bubble);
  final maskedCoverage = maskedCount / math.max(1, bubbleCount);
  if (maskedCount >= 64 && maskedCoverage >= 0.20) {
    final mm = median(maskedHist);
    final shift = [for (var c = 0; c < 3; c++) (mm[c] - med[c]).abs()].reduce(math.max);
    if (shift > fastFillUniformColorTolerance) {
      return (false, 'bubble-background-nonuniform:expanded-mask-color-shift=$shift');
    }
  }
  return (true, 'bubble-background-uniform:coverage=$coverage,mask-coverage=$maskedCoverage');
}

/// `_get_fast_fill_uniformity_mask`: the block's own mask [bm] placed in
/// [bounds].
GrayImage _fastFillUniformityMask(BlockMask? bm, BBox bounds, GrayImage fallback) {
  if (bm == null || !bm.mask.data.any((v) => v != 0)) return fallback;
  final b = bm.bounds;
  final ix1 = math.max(bounds.x1, b.x1), iy1 = math.max(bounds.y1, b.y1);
  final ix2 = math.min(bounds.x2, b.x2), iy2 = math.min(bounds.y2, b.y2);
  if (ix2 <= ix1 || iy2 <= iy1) return fallback;
  final routing = GrayImage.zeros(fallback.width, fallback.height);
  for (var y = iy1; y < iy2; y++) {
    for (var x = ix1; x < ix2; x++) {
      routing.data[(y - bounds.y1) * routing.width + (x - bounds.x1)] =
          bm.mask.data[(y - b.y1) * bm.mask.width + (x - b.x1)];
    }
  }
  return routing.data.any((v) => v != 0) ? routing : fallback;
}

/// `_fast_fill_block`: paints the masked text of one bubble with its
/// background colour (soft edge) and clears it from the residual mask.
(bool, String, List<double>?) _fastFillBlock(
  RgbImage cleaned,
  GrayImage residual,
  TextBlock block,
  BBox bounds,
  GrayImage cropMask,
) {
  final crop = cleaned.crop(bounds);
  final residualCrop = _sub(residual, bounds);
  final regions = _fastFillRegions(block, bounds, cropMask, residualCrop);
  if (regions == null) return (false, 'invalid-regions', null);
  final (masked, background) = regions;

  final (fill, colorReason) = _estimateFastFillColor(crop, masked, background);
  if (fill == null) return (false, colorReason, null);

  final w = crop.width, h = crop.height;
  final fillRegion = _associatedResidualComponents(residualCrop, masked);
  var applied = fillRegion;
  GrayImage? bubble;
  if (block.textClass == TextClass.bubble && block.bubbleXyxy != null) {
    bubble = buildBubbleClipMask(
      w,
      h,
      bounds,
      block.bubbleXyxy,
      inset: fastFillBubbleInset,
      image: cleaned,
      seedBbox: block.xyxy,
    );
    if (bubble != null) {
      final cc = connectedComponentsWithStats(fillRegion, connectivity: 4);
      final labels = cc.labels;
      final keep = List<bool>.filled(cc.count, false);
      for (var i = 0; i < w * h; i++) {
        if (bubble.data[i] != 0 && labels[i] > 0) keep[labels[i]] = true;
      }
      applied = _where(w, h, (i) => keep[labels[i]] && bubble!.data[i] != 0);
    }
  }

  final blurred = pilGaussianBlurGray(toMask255(applied), 1.0);
  for (var i = 0; i < w * h; i++) {
    // Weight 0 keeps the pixel as it is.
    if (blurred.data[i] == 0 || (bubble != null && bubble.data[i] == 0)) continue;
    var soft = _fround(blurred.data[i] / 255.0);
    soft = soft.clamp(0.0, 1.0);
    final inv = _fround(1.0 - soft);
    for (var c = 0; c < 3; c++) {
      final v = _fround(_fround(crop.data[i * 3 + c] * inv) + _fround(fill[c] * soft));
      final r = npRint(v);
      crop.data[i * 3 + c] = r < 0 ? 0 : (r > 255 ? 255 : r.toInt());
    }
  }
  // Write back (numpy views).
  for (var y = 0; y < h; y++) {
    cleaned.data.setRange(
      cleaned.offset(bounds.x1, bounds.y1 + y),
      cleaned.offset(bounds.x1 + w, bounds.y1 + y),
      crop.data,
      crop.offset(0, y),
    );
  }
  for (var i = 0; i < w * h; i++) {
    if (applied.data[i] != 0) residualCrop.data[i] = 0;
  }
  _putSub(residual, bounds, residualCrop);
  return (true, colorReason, fill);
}

/// `_get_fast_fill_regions`: masked pixels and background sample pixels.
(GrayImage, GrayImage)? _fastFillRegions(TextBlock block, BBox bounds, GrayImage cropMask, GrayImage residualCrop) {
  if (block.textClass != TextClass.bubble) return null;
  final w = cropMask.width, h = cropMask.height;
  final masked = _where(w, h, (i) => cropMask.data[i] != 0 && residualCrop.data[i] != 0);
  if (_count(masked) == 0) return null;
  var background = _where(w, h, (i) => cropMask.data[i] == 0);

  final t = block.xyxy;
  final lx1 = (t.x1 - bounds.x1).clamp(0, w), ly1 = (t.y1 - bounds.y1).clamp(0, h);
  final lx2 = math.max(lx1, math.min(w, t.x2 - bounds.x1)), ly2 = math.max(ly1, math.min(h, t.y2 - bounds.y1));
  if (lx2 > lx1 && ly2 > ly1) {
    final maskedPixels = _count(masked);
    var maskedInText = 0;
    for (var y = ly1; y < ly2; y++) {
      for (var x = lx1; x < lx2; x++) {
        if (masked.data[y * w + x] != 0) maskedInText++;
      }
    }
    final ratio = maskedPixels > 0 ? maskedInText / maskedPixels : 0.0;
    if (maskedInText >= 8 && ratio >= 0.6) {
      final blockBackground = GrayImage.zeros(w, h);
      for (var y = ly1; y < ly2; y++) {
        for (var x = lx1; x < lx2; x++) {
          if (background.data[y * w + x] != 0) blockBackground.data[y * w + x] = 1;
        }
      }
      if (_count(blockBackground) >= 32) background = blockBackground;
    }
  }

  // Leave out a thin halo so antialiased glyph edges do not vote.
  final halo = imkDilate(toMask01(cropMask), StructuringElement.rect(3, 3));
  final safe = _where(w, h, (i) => background.data[i] != 0 && halo.data[i] == 0);
  if (_count(safe) >= 32) background = safe;
  if (_count(background) < 32) return null;
  return (masked, background);
}

/// `_estimate_fast_fill_color`: the dominant (preferably bright) background
/// colour, or null when the background is not one clear colour.
(List<double>?, String) _estimateFastFillColor(RgbImage crop, GrayImage masked, GrayImage background) {
  final n = crop.width * crop.height;
  final bgIdx = [
    for (var i = 0; i < n; i++)
      if (background.data[i] != 0) i,
  ];
  if (bgIdx.isEmpty || _count(masked) == 0) return (null, 'empty-crop-or-regions');
  if (bgIdx.length < 64) return (null, 'background-too-small:${bgIdx.length}');
  var union = 0;
  for (var i = 0; i < n; i++) {
    if (masked.data[i] != 0 || background.data[i] != 0) union++;
  }
  final maskedRatio = _count(masked) / union;
  if (maskedRatio > 0.90) return (null, 'masked-ratio-too-high:$maskedRatio');

  // Quantise to 16 levels per channel; np.unique sorts the keys.
  final byKey = <int, List<int>>{};
  for (final i in bgIdx) {
    final o = i * 3;
    final key = ((crop.data[o] >> 4) << 8) | ((crop.data[o + 1] >> 4) << 4) | (crop.data[o + 2] >> 4);
    (byKey[key] ??= []).add(o);
  }
  final keys = byKey.keys.toList()..sort();
  final counts = [for (final k in keys) byKey[k]!.length];
  final minCluster = math.max(48, (bgIdx.length * 0.015).toInt());
  // np.argsort(counts)[::-1][:16] (ties: reversed index order).
  final order = List.generate(keys.length, (i) => i)
    ..sort((a, b) {
      final c = counts[a].compareTo(counts[b]);
      return c != 0 ? c : a.compareTo(b);
    });
  final top = order.reversed.take(16);

  final candidates = <({int count, double coverage, List<double> median, double brightness, double spread})>[];
  for (final k in top) {
    final count = counts[k];
    if (count < minCluster) continue;
    final offs = byKey[keys[k]]!;
    final median = <double>[], spread = <double>[];
    for (var c = 0; c < 3; c++) {
      final v = ByteHistogram();
      for (final o in offs) {
        v.add(crop.data[o + c]);
      }
      median.add(v.median());
      spread.add(v.percentile(90) - v.percentile(10));
    }
    final brightness = _fround(_fround(_fround(median[0] + median[1]) + median[2]) / 3);
    candidates.add((
      count: count,
      coverage: count / bgIdx.length,
      median: median,
      brightness: brightness,
      spread: spread.reduce(math.max),
    ));
  }
  if (candidates.isEmpty) return (null, 'no-candidates:min_cluster=$minCluster');

  // Stable sort by count, descending.
  final sorted = [...candidates.indexed]
    ..sort((a, b) {
      final c = b.$2.count.compareTo(a.$2.count);
      return c != 0 ? c : a.$1.compareTo(b.$1);
    });
  final cands = [for (final e in sorted) e.$2];
  final largest = cands.first;
  final bright = [
    for (final c in cands)
      if (c.brightness >= 150.0 && c.count >= math.max(minCluster, (largest.count * 0.12).toInt())) c,
  ];
  var selected = largest;
  if (bright.isNotEmpty) {
    selected = bright.first;
    for (final c in bright) {
      if (c.count > selected.count) selected = c;
    }
  }

  var valid = bgIdx;
  if (selected.brightness >= 80.0) {
    valid = [
      for (final i in bgIdx)
        if (0.299 * crop.data[i * 3 + 2] + 0.587 * crop.data[i * 3 + 1] + 0.114 * crop.data[i * 3] >= 50.0) i,
    ];
  }
  if (valid.isEmpty) valid = bgIdx;
  var close = 0;
  for (final i in valid) {
    var ok = true;
    for (var c = 0; c < 3; c++) {
      if ((crop.data[i * 3 + c] - selected.median[c]).abs() > 15) {
        ok = false;
        break;
      }
    }
    if (ok) close++;
  }
  final neighbourhood = close / valid.length;
  if (neighbourhood < 0.55) return (null, 'selected-too-low-coverage:coverage=$neighbourhood');
  if (selected.count < 96 && selected.coverage < 0.03) return (null, 'selected-too-small:count=${selected.count}');
  if (selected.spread > 48.0) return (null, 'selected-too-wide:spread=${selected.spread}');
  return (selected.median, 'ok:count=${selected.count},brightness=${selected.brightness}');
}

/// `_get_associated_residual_components`: residual components within 8 px
/// of the masked region.
GrayImage _associatedResidualComponents(GrayImage residualCrop, GrayImage masked) {
  final w = residualCrop.width, h = residualCrop.height;
  final binary = toMask01(residualCrop);
  if (!binary.data.any((v) => v != 0)) return masked;
  final cc = connectedComponentsWithStats(binary, connectivity: 8);
  if (cc.count <= 1) return binary;
  final near = imkDilate(masked, StructuringElement.rect(17, 17));
  final keep = List<bool>.filled(cc.count, false);
  var any = false;
  for (var i = 0; i < w * h; i++) {
    if (near.data[i] != 0 && cc.labels[i] > 0) keep[cc.labels[i]] = any = true;
  }
  if (!any) return masked;
  return _where(w, h, (i) => keep[cc.labels[i]]);
}

/// "Watch" of the Screen Translator: tells cheaply whether the picture in an
/// area changed and settled, so that text is read only when it is new
/// (LunaTranslator's way: compare frames, not OCR every frame; Translumo's
/// wait for text that is still being typed).
library;

import 'dart:math' as math;
import 'dart:typed_data';

/// A small grey copy of a screen picture.
class Thumb {
  Thumb(this.width, this.height, this.gray);

  final int width;
  final int height;
  final Uint8List gray;
}

/// [bgra] (top row first, [width] × [height]) shrunk to at most [maxWidth]
/// pixels wide, grey, by averaging blocks of pixels.
Thumb thumbOf(Uint8List bgra, int width, int height, {int maxWidth = 96}) {
  final step = math.max(1, (width / maxWidth).ceil());
  final w = math.max(1, width ~/ step), h = math.max(1, height ~/ step);
  final out = Uint8List(w * h);
  for (var ty = 0; ty < h; ty++) {
    for (var tx = 0; tx < w; tx++) {
      var sum = 0, n = 0;
      for (var y = ty * step; y < math.min(height, (ty + 1) * step); y++) {
        for (var x = tx * step; x < math.min(width, (tx + 1) * step); x++) {
          final o = (y * width + x) * 4;
          // BGRA: luma from R, G, B.
          sum += (bgra[o + 2] * 299 + bgra[o + 1] * 587 + bgra[o] * 114) ~/ 1000;
          n++;
        }
      }
      out[ty * w + tx] = n == 0 ? 0 : sum ~/ n;
    }
  }
  return Thumb(w, h, out);
}

/// How different two thumbs are: the mean absolute difference of their
/// pixels (0 = the same, 255 = opposite); 255 when their sizes differ.
double frameDiff(Thumb a, Thumb b) {
  if (a.width != b.width || a.height != b.height) return 255;
  var sum = 0;
  for (var i = 0; i < a.gray.length; i++) {
    sum += (a.gray[i] - b.gray[i]).abs();
  }
  return sum / a.gray.length;
}

/// What a watched area should do with a new frame.
enum WatchStep {
  /// Same as what was read last: nothing to do.
  same,

  /// Changed, but may still be changing (text being typed): look again.
  settling,

  /// Changed and settled: read it now.
  read,
}

/// The frames a watched area compares (see [WatchStep]).
class WatchState {
  /// Above this the picture changed (text came or went).
  static const changed = 2.0;

  /// Below this two frames in a row are the same (the text settled).
  static const settled = 1.0;

  /// The frame the last reading was made of.
  Thumb? done;

  /// A changed frame waiting for the next one to tell whether it settled.
  Thumb? pending;

  WatchStep next(Thumb now) {
    final last = done;
    if (last != null && frameDiff(now, last) < changed) {
      pending = null;
      return WatchStep.same;
    }
    final before = pending;
    pending = now;
    if (before != null && frameDiff(now, before) < settled) return WatchStep.read;
    return WatchStep.settling;
  }

  /// [frame] was read (its translation is shown).
  void read(Thumb frame) {
    done = frame;
    pending = null;
  }
}

/// BF16 weights as F16, for processors without BF16 instructions.
///
/// PaddleOCR-VL comes in BF16 only (the model and the picture encoder). On
/// the owner's phone (Snapdragon, no `bf16` among its features) ggml
/// multiplies BF16 by a slow fallback: 76 s to encode a 253×93 crop, against
/// about 5 s a block on the PC (2026-12-09, the log of 03a9cc7/d6b4a10).
/// F16 is computed with the processor's half-precision vector instructions.
///
/// A GGUF keeps its layout when BF16 becomes F16: both take two bytes, so
/// the header changes only in the tensor types (and `general.file_type`),
/// and the data tensor by tensor through a table of all 65536 values.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

const ggmlTypeF16 = 1;
const ggmlTypeBf16 = 30;

/// `general.file_type` of a model mostly in F16 / BF16 (`llama_ftype`).
const _fileTypeF16 = 1;
const _fileTypeBf16 = 32;

/// The F16 of every BF16 value: rounded to nearest even; beyond F16's range
/// the largest F16 of that sign (weights are never that large; an infinity
/// would spoil a whole row); infinities and NaN stay what they are.
final Uint16List bf16ToF16Table = () {
  final table = Uint16List(65536);
  final f32 = ByteData(4);
  for (var b = 0; b < 65536; b++) {
    f32.setUint32(0, b << 16);
    table[b] = _halfOf(f32.getUint32(0));
  }
  return table;
}();

int _halfOf(int bits) {
  final sign = (bits >> 16) & 0x8000;
  final exp = (bits >> 23) & 0xff;
  final mant = bits & 0x7fffff;
  if (exp == 0xff) return sign | 0x7c00 | (mant != 0 ? 0x200 : 0);
  final e = exp - 127 + 15;
  if (e >= 0x1f) return sign | 0x7bff;
  if (e <= 0) {
    // Subnormal or zero in F16.
    if (e < -10) return sign;
    final m = mant | 0x800000;
    final shift = 14 - e;
    var half = m >> shift;
    final rest = m & ((1 << shift) - 1);
    final halfway = 1 << (shift - 1);
    if (rest > halfway || (rest == halfway && (half & 1) == 1)) half++;
    return sign | half;
  }
  var half = (e << 10) | (mant >> 13);
  final rest = mant & 0x1fff;
  if (rest > 0x1000 || (rest == 0x1000 && (half & 1) == 1)) half++;
  // Rounding up into the infinity: the largest finite instead.
  if ((half & 0x7c00) == 0x7c00) return sign | 0x7bff;
  return sign | half;
}

/// What [readGgufLayout] finds.
class GgufLayout {
  GgufLayout({required this.header, required this.dataStart, required this.tensors, this.fileTypeAt});

  /// The bytes before the data.
  final Uint8List header;
  final int dataStart;
  final List<GgufTensor> tensors;

  /// Where `general.file_type` (a uint32) is in [header], if it is there.
  final int? fileTypeAt;
}

class GgufTensor {
  GgufTensor(this.name, this.type, this.typeAt, this.offset, this.elements);

  final String name;
  final int type;

  /// Where the type (a uint32) is in the header.
  final int typeAt;

  /// From the start of the data.
  final int offset;
  final int elements;
}

/// The header of the GGUF [file] (version 2 or 3).
GgufLayout readGgufLayout(File file) {
  final raf = file.openSync();
  try {
    var size = 1 << 20;
    while (true) {
      final length = raf.lengthSync();
      raf.setPositionSync(0);
      final bytes = raf.readSync(size < length ? size : length);
      try {
        return _parse(bytes);
      } on RangeError {
        if (size >= length) rethrow;
        size *= 4;
      }
    }
  } finally {
    raf.closeSync();
  }
}

GgufLayout _parse(Uint8List bytes) {
  final d = ByteData.sublistView(bytes);
  var pos = 0;
  int u32() => d.getUint32((pos += 4) - 4, Endian.little);
  int u64() => d.getUint64((pos += 8) - 8, Endian.little);
  String str() {
    final n = u64();
    final s = utf8.decode(Uint8List.sublistView(bytes, pos, pos + n), allowMalformed: true);
    pos += n;
    return s;
  }

  const sizes = {0: 1, 1: 1, 2: 2, 3: 2, 4: 4, 5: 4, 6: 4, 7: 1, 10: 8, 11: 8, 12: 8};
  void skip(int type) {
    if (type == 8) {
      // The length first: `pos += u64()` would add it to the old position.
      final n = u64();
      pos += n;
    } else if (type == 9) {
      final inner = u32();
      final n = u64();
      if (inner == 8 || inner == 9) {
        for (var i = 0; i < n; i++) {
          skip(inner);
        }
      } else {
        pos += n * sizes[inner]!;
      }
    } else {
      pos += sizes[type] ?? (throw FormatException('unknown GGUF value type $type'));
    }
  }

  if (u32() != 0x46554747) throw const FormatException('not a GGUF file');
  final version = u32();
  if (version < 2) throw FormatException('GGUF version $version');
  final nTensors = u64();
  final nKv = u64();
  var alignment = 32;
  int? fileTypeAt;
  for (var i = 0; i < nKv; i++) {
    final key = str();
    final type = u32();
    if (key == 'general.alignment' && type == 4) {
      alignment = d.getUint32(pos, Endian.little);
    } else if (key == 'general.file_type' && type == 4) {
      fileTypeAt = pos;
    }
    skip(type);
  }
  final tensors = <GgufTensor>[];
  for (var i = 0; i < nTensors; i++) {
    final name = str();
    final dims = u32();
    var n = 1;
    for (var k = 0; k < dims; k++) {
      n *= u64();
    }
    final typeAt = pos;
    final type = u32();
    tensors.add(GgufTensor(name, type, typeAt, u64(), n));
  }
  final dataStart = (pos + alignment - 1) ~/ alignment * alignment;
  if (dataStart > bytes.length) throw RangeError('header longer than read');
  return GgufLayout(
    header: Uint8List.fromList(Uint8List.sublistView(bytes, 0, dataStart)),
    dataStart: dataStart,
    tensors: tensors,
    fileTypeAt: fileTypeAt,
  );
}

/// Whether [file] holds BF16 tensors.
bool ggufHasBf16(File file) => readGgufLayout(file).tensors.any((t) => t.type == ggmlTypeBf16);

/// Writes [src] as [dst] with its BF16 tensors in F16 (the rest as it is);
/// [progress] gets the share done. Written beside [dst] first, then renamed:
/// a cut-off conversion leaves no [dst].
Future<void> convertGgufBf16ToF16(File src, File dst, {void Function(double done)? progress}) async {
  final layout = readGgufLayout(src);
  final header = Uint8List.fromList(layout.header);
  final h = ByteData.sublistView(header);
  final ranges = <(int, int)>[];
  for (final t in layout.tensors) {
    if (t.type != ggmlTypeBf16) continue;
    h.setUint32(t.typeAt, ggmlTypeF16, Endian.little);
    final start = layout.dataStart + t.offset;
    ranges.add((start, start + t.elements * 2));
  }
  final at = layout.fileTypeAt;
  if (at != null && h.getUint32(at, Endian.little) == _fileTypeBf16) h.setUint32(at, _fileTypeF16, Endian.little);
  ranges.sort((a, b) => a.$1.compareTo(b.$1));

  final part = File('${dst.path}.part');
  final input = await src.open();
  final output = await part.open(mode: FileMode.write);
  try {
    await output.writeFrom(header);
    final total = await input.length();
    final table = bf16ToF16Table;
    var pos = layout.dataStart;
    var r = 0;
    const chunk = 8 << 20;
    while (pos < total) {
      final len = (total - pos) < chunk ? total - pos : chunk;
      await input.setPosition(pos);
      final bytes = await input.read(len);
      final words = bytes.buffer.asByteData(bytes.offsetInBytes, bytes.length);
      // The BF16 ranges in this chunk (ranges start at even offsets).
      while (r < ranges.length && ranges[r].$2 <= pos) {
        r++;
      }
      for (var k = r; k < ranges.length && ranges[k].$1 < pos + len; k++) {
        final from = (ranges[k].$1 > pos ? ranges[k].$1 : pos) - pos;
        final to = (ranges[k].$2 < pos + len ? ranges[k].$2 : pos + len) - pos;
        for (var i = from; i < to; i += 2) {
          words.setUint16(i, table[words.getUint16(i, Endian.little)], Endian.little);
        }
      }
      await output.writeFrom(bytes);
      pos += len;
      progress?.call(pos / total);
    }
  } finally {
    await input.close();
    await output.close();
  }
  if (await dst.exists()) await dst.delete();
  await part.rename(dst.path);
}

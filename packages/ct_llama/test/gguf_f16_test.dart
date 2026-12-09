// BF16 weights as F16 for processors without BF16 instructions (the phone
// read a PaddleOCR-VL block in 70-90 s from BF16, 2026-12-09).

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:ct_llama/ct_llama.dart';
import 'package:path/path.dart' as p;
import 'package:test/test.dart';

/// A small GGUF: a few values of every kind, a BF16 tensor and an F32 one.
Uint8List _gguf(List<int> bf16, List<double> f32) {
  final b = BytesBuilder();
  void u32(int v) => b.add((ByteData(4)..setUint32(0, v, Endian.little)).buffer.asUint8List());
  void u64(int v) => b.add((ByteData(8)..setUint64(0, v, Endian.little)).buffer.asUint8List());
  void str(String s) {
    final bytes = utf8.encode(s);
    u64(bytes.length);
    b.add(bytes);
  }

  b.add(ascii.encode('GGUF'));
  u32(3);
  u64(2); // tensors
  u64(4); // values
  str('general.name');
  u32(8);
  str('Тест');
  str('general.file_type');
  u32(4);
  u32(32);
  str('tokenizer.ggml.tokens');
  u32(9);
  u32(8);
  u64(2);
  str('a');
  str('bb');
  str('general.alignment');
  u32(4);
  u32(32);
  // Tensors: the BF16 one second in the data.
  str('w.f32');
  u32(1);
  u64(f32.length);
  u32(0);
  u64(0);
  str('w.bf16');
  u32(1);
  u64(bf16.length);
  u32(ggmlTypeBf16);
  u64(32);
  while (b.length % 32 != 0) {
    b.addByte(0);
  }
  final data = ByteData(64);
  for (final (i, v) in f32.indexed) {
    data.setFloat32(i * 4, v, Endian.little);
  }
  for (final (i, v) in bf16.indexed) {
    data.setUint16(32 + i * 2, v, Endian.little);
  }
  b.add(data.buffer.asUint8List());
  return b.toBytes();
}

void main() {
  test('BF16 to F16: exact where F16 holds it, the largest F16 beyond, special values kept', () {
    final t = bf16ToF16Table;
    expect(t[0x3f80], 0x3c00, reason: '1.0');
    expect(t[0xc000], 0xc000, reason: '-2.0');
    expect(t[0x3e80], 0x3400, reason: '0.25');
    expect(t[0x0000], 0x0000);
    expect(t[0x8000], 0x8000, reason: '-0');
    expect(t[0x47c3], 0x7bff, reason: '99840 is beyond F16');
    expect(t[0xc7c3], 0xfbff);
    expect(t[0x7f80], 0x7c00, reason: 'infinity');
    expect(t[0x7fc0] & 0x7c00, 0x7c00);
    expect(t[0x7fc0] & 0x3ff, isNot(0), reason: 'NaN');
    expect(t[0x3380], 0x0001, reason: '2^-24, the smallest F16');
    expect(t[0x3300], 0x0000, reason: '2^-25 rounds to even: zero');
  });

  test('a GGUF keeps its layout; only the BF16 tensors and the file type change', () async {
    final dir = Directory.systemTemp.createTempSync('ct_llama_gguf_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final src = File(p.join(dir.path, 'm.gguf'))..writeAsBytesSync(_gguf([0x3f80, 0xc000, 0x3e80, 0x47c3], [1.5, -3]));
    expect(ggufHasBf16(src), isTrue);
    final dst = File(p.join(dir.path, 'm.f16.gguf'));
    final seen = <double>[];
    await convertGgufBf16ToF16(src, dst, progress: seen.add);
    expect(seen.last, 1.0);
    expect(dst.lengthSync(), src.lengthSync());
    expect(File('${dst.path}.part').existsSync(), isFalse);

    final layout = readGgufLayout(dst);
    expect([for (final t in layout.tensors) (t.name, t.type)], [('w.f32', 0), ('w.bf16', ggmlTypeF16)]);
    expect(ggufHasBf16(dst), isFalse);
    final h = ByteData.sublistView(layout.header);
    expect(h.getUint32(layout.fileTypeAt!, Endian.little), 1);
    final data = ByteData.sublistView(dst.readAsBytesSync(), layout.dataStart);
    expect([data.getFloat32(0, Endian.little), data.getFloat32(4, Endian.little)], [1.5, -3]);
    expect([for (var i = 0; i < 4; i++) data.getUint16(32 + i * 2, Endian.little)], [0x3c00, 0xc000, 0x3400, 0x7bff]);
  });
}

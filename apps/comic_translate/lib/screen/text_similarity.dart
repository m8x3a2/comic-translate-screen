/// Whether two readings of the same area are the same text: OCR shakes by a
/// letter or two between frames (Translumo compares with Jaro, Luna with an
/// edit distance), and such a reading is not translated again.
library;

import 'dart:math' as math;

final _noise = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// [text] for comparing: lower case, letters and digits only.
String comparable(String text) => text.toLowerCase().replaceAll(_noise, '');

/// 1 for the same text, 0 for nothing alike (1 − edit distance / length).
double textSimilarity(String a, String b) {
  final x = comparable(a), y = comparable(b);
  if (x.isEmpty && y.isEmpty) return 1;
  if (x.isEmpty || y.isEmpty) return 0;
  final longest = math.max(x.length, y.length);
  return 1 - _distance(x, y) / longest;
}

/// The same text as far as translating goes: a letter off in a short line,
/// two in a longer one, a tenth of a long text (Luna allows less than 3).
bool sameText(String a, String b) {
  final x = comparable(a), y = comparable(b);
  if (x == y) return true;
  if (x.isEmpty || y.isEmpty) return false;
  final length = math.max(x.length, y.length);
  final allowed = length < 8 ? 1 : (length < 20 ? 2 : length ~/ 10);
  return _distance(x, y) <= allowed;
}

int _distance(String a, String b) {
  var previous = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final current = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
      current[j] = math.min(math.min(current[j - 1] + 1, previous[j] + 1), previous[j - 1] + cost);
    }
    previous = current;
  }
  return previous[b.length];
}

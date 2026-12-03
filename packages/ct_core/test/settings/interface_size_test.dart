// The interface size and Android's full screen: kept, and only known values.

import 'package:ct_core/ct_core.dart';
import 'package:test/test.dart';

void main() {
  test('kept and read back; the usual values are not written', () {
    final s = AppSettings()
      ..uiScale = 0.7
      ..immersive = true;
    final back = AppSettings.fromJson(s.toJson());
    expect((back.uiScale, back.immersive), (0.7, true));
    final plain = AppSettings().toJson().toString();
    expect(plain, isNot(contains('ui_scale')));
    expect(plain, isNot(contains('immersive')));
  });

  test('a size the settings do not offer goes back to 100 %', () {
    for (final v in [0.1, 3, 'big', null]) {
      final json = AppSettings().toJson();
      (json['ui'] as Map<String, Object?>?)?['ui_scale'] = v;
      json.putIfAbsent('ui', () => {'ui_scale': v});
      expect(AppSettings.fromJson(json).uiScale, 1.0, reason: '$v');
    }
    expect(AppSettings.uiScales, contains(1.0));
  });
}

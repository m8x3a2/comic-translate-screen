// The interface size and Android's full screen: kept, and only known values.

import 'package:ct_core/ct_core.dart';
import 'package:test/test.dart';

void main() {
  test('kept and read back; the usual values are not written', () {
    final s = AppSettings()
      ..uiScale = 0.7
      ..immersive = false
      ..orientation = 'portrait';
    final back = AppSettings.fromJson(s.toJson());
    expect(back.uiScale, 0.7);
    expect(back.immersive, isFalse);
    expect(back.orientation, 'portrait');
    final plain = AppSettings().toJson().toString();
    expect(plain, isNot(contains('ui_scale')));
    expect(plain, isNot(contains('immersive')));
    expect(plain, isNot(contains('orientation')));
  });

  test('full screen is on by default, as in games (a wish of 2026-12-05); a turn not offered is auto', () {
    expect(AppSettings().immersive, isTrue);
    expect(AppSettings.fromJson(AppSettings().toJson()).immersive, isTrue);
    expect(AppSettings.fromJson(const {}).immersive, isTrue);
    final json = AppSettings().toJson();
    (json.putIfAbsent('ui', () => <String, Object?>{}) as Map<String, Object?>)['orientation'] = 'upside';
    expect(AppSettings.fromJson(json).orientation, 'auto');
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

  test('the Screen Translator shows in screenshots once after the update; a later choice stays', () {
    final old = AppSettings().toJson()
      ..['schema_version'] = 3
      ..['screen_tool'] = {...(AppSettings().toJson()['screen_tool'] as Map), 'show_in_shots': false};
    expect(AppSettings.fromJson(old).screenTool.showInShots, isTrue);
    final now = AppSettings()..screenTool = AppSettings().screenTool.copyWith(showInShots: false);
    expect(AppSettings.fromJson(now.toJson()).screenTool.showInShots, isFalse);
  });

  test('the copy for a crash: a minute by default, a chosen time kept, another one goes back to a minute', () {
    expect(AppSettings().recoverySeconds, 60);
    expect(AppSettings().toJson().toString(), isNot(contains('recovery_seconds')));
    expect(AppSettings.fromJson((AppSettings()..recoverySeconds = 15).toJson()).recoverySeconds, 15);
    final odd = AppSettings().toJson();
    (odd['projects'] as Map<String, Object?>)['recovery_seconds'] = 7;
    expect(AppSettings.fromJson(odd).recoverySeconds, 60);
  });
}

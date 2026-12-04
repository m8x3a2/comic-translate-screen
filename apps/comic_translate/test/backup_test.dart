// "Everything to a file": settings and keys under a password; the device's
// own settings stay.

import 'dart:convert';

import 'package:comic_translate/state/backup.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('locked with the password, opened with it only; the keys come back', () async {
    final settings = AppSettings(translator: 'openrouter', theme: 'light')
      ..plugins['openai_compatible'] = {'api_url': 'https://example.org/v1'};
    const secrets = {'plugin.openrouter.api_key': 'fictional-key-1', 'own.server.key': 'fictional-key-2'};
    final text = await encodeBackup(settings: settings, secrets: secrets, password: 'right horse', iterations: 10000);
    expect(text, isNot(contains('fictional-key')));
    expect(text, isNot(contains('openrouter')));
    final back = await decodeBackup(text, 'right horse');
    expect(back.secrets, secrets);
    final restored = AppSettings.fromJson(back.settings);
    expect((restored.translator, restored.theme), ('openrouter', 'light'));
    expect(restored.plugins['openai_compatible'], {'api_url': 'https://example.org/v1'});
    await expectLater(decodeBackup(text, 'wrong horse'), throwsA(isA<BackupPasswordException>()));
    // Changed by a byte: not opened.
    final file = (jsonDecode(text) as Map).cast<String, Object?>();
    final data = base64Decode(file['data']! as String)..[0] ^= 1;
    file['data'] = base64Encode(data);
    await expectLater(decodeBackup(jsonEncode(file), 'right horse'), throwsA(isA<BackupPasswordException>()));
    for (final bad in ['', 'not json', '{"format": "other"}', '{"format": "cts-backup", "version": 1}']) {
      await expectLater(decodeBackup(bad, 'x'), throwsA(isA<BackupFormatException>()), reason: bad);
    }
  });

  test('what belongs to the device stays: models folder, graphics card, recent projects, the phone’s layout', () {
    final from = AppSettings(translator: 'openrouter', modelsDir: r'C:\models', useGpu: true)
      ..uiScale = 0.7
      ..phoneUi = 'desktop'
      ..recentProjects.add(r'C:\a.ctsproj');
    final here = AppSettings(modelsDir: '/data/models', useGpu: false)
      ..uiScale = 1.1
      ..recentProjects.add('/b.ctsproj');
    final next = settingsFromBackup(from.toJson(), here);
    expect(next.translator, 'openrouter');
    expect((next.modelsDir, next.useGpu, next.uiScale, next.phoneUi), ('/data/models', false, 1.1, 'phone'));
    expect(next.recentProjects, ['/b.ctsproj']);
  });
}

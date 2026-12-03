import 'package:ct_core/ct_core.dart';
import 'package:test/test.dart';

void main() {
  test('the languages chosen last: newest first, three at most, "Auto" not kept, saved in the file', () {
    final s = AppSettings()
      ..rememberLanguages(source: 'Japanese', target: 'Russian')
      ..rememberLanguages(source: Languages.auto)
      ..rememberLanguages(source: 'Korean', target: 'English')
      ..rememberLanguages(source: 'Chinese')
      ..rememberLanguages(source: 'Japanese');
    expect(s.recentSources, ['Japanese', 'Chinese', 'Korean']);
    expect(s.recentTargets, ['English', 'Russian']);
    final back = AppSettings.fromJson(s.toJson());
    expect(back.recentSources, s.recentSources);
    expect(back.recentTargets, s.recentTargets);
    expect(AppSettings().toJson()['ui'], isNot(contains('recent_sources')), reason: 'nothing written when empty');
  });
}

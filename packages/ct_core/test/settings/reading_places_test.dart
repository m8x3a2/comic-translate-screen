import 'package:ct_core/ct_core.dart';
import 'package:test/test.dart';

void main() {
  test('where reading stopped: kept for the recent projects only, saved in the file', () {
    final s = AppSettings(recentProjects: ['a.ctsproj', 'b.ctsproj'])
      ..putReadingPlace('a.ctsproj', '3')
      ..putReadingPlace('gone.ctsproj', '1');
    expect(s.readingPlaces, {'a.ctsproj': '3'});
    expect(AppSettings.fromJson(s.toJson()).readingPlaces, {'a.ctsproj': '3'});
    expect(AppSettings().toJson()['projects'], isNot(contains('reading_places')), reason: 'nothing written when empty');
  });
}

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

  test('the memory runs took: the newest sets kept, saved in the file', () {
    final s = AppSettings();
    for (var i = 0; i < AppSettings.learnedMemoryKeep + 2; i++) {
      s.putLearnedMemory('set$i', 1000 + i);
    }
    s.putLearnedMemory('set5', 777);
    expect(s.learnedMemoryMb, hasLength(AppSettings.learnedMemoryKeep));
    expect(s.learnedMemoryMb.keys.first, 'set2', reason: 'the oldest went');
    expect(s.learnedMemoryMb.keys.last, 'set5', reason: 'a run again is the newest');
    expect(AppSettings.fromJson(s.toJson()).learnedMemoryMb, s.learnedMemoryMb);
    expect(AppSettings().toJson()['tools'], isNot(contains('memory_learned')));
  });

  test('the slow reader reads where it is made for and registered', () {
    final registry = PluginRegistry();
    expect(slowReaderHere(registry, os: 'windows'), isFalse, reason: 'not registered');
    registry.register(
      PluginFactory<OcrEngine>(
        const PluginInfo(
          id: vlmReaderId,
          displayName: 'vl',
          kind: PluginKind.reader,
          privacy: Privacy.local,
          platforms: {PlatformId.windows},
        ),
        (c, e) async => throw UnimplementedError(),
      ),
    );
    expect(slowReaderHere(registry, os: 'windows'), isTrue);
    expect(slowReaderHere(registry, os: 'android'), isFalse);
  });
}

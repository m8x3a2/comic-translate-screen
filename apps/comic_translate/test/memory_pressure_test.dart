// The owner, 2026-12-09: models not in use are released at once when the
// device is short of memory: Android tells it; on Windows the free memory is
// looked at (10 % of all, at most 1 GB).


import 'package:comic_translate/services/live_log.dart';
import 'package:comic_translate/ui/shell_full/main_screen.dart' show memoryShortNow, memoryShortBelowMb;
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('short of memory: under 10 % free, at most 1 GB', () {
    expect(memoryShortBelowMb(const SystemMemory(totalMb: 8192, freeMb: 0)), 819);
    expect(memoryShortBelowMb(const SystemMemory(totalMb: 32768, freeMb: 0)), 1024);
    expect(memoryShortNow(const SystemMemory(totalMb: 8192, freeMb: 288)), isTrue);
    expect(memoryShortNow(const SystemMemory(totalMb: 8192, freeMb: 2000)), isFalse);
    expect(memoryShortNow(const SystemMemory(totalMb: 32768, freeMb: 2000)), isFalse);
  });

  test('the live log tells each event written after listening, none missed', () async {
    final live = LiveLog();
    final log = EventLog([live])..info('before');
    final seen = <String>[];
    final sub = live.listen((e) => seen.add(e.event));
    log
      ..info('one')
      ..info('two')
      ..info('three');
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(seen, ['one', 'two', 'three']);
  });
}

// Android's full screen: asked of the activity's insets controller; a swipe
// shows the bars, they go again a moment later, unless full screen was turned
// off meanwhile (then the waiting hiding is dropped).

import 'package:comic_translate/ui/system_bars.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const after = Duration(milliseconds: 30);

  ({SystemBars bars, List<Object?> calls}) make({bool android = true}) {
    final calls = <Object?>[];
    final bars = SystemBars(
      android: android,
      hideAgainAfter: after,
      invoke: (method, argument) async {
        expect(method, 'setFullScreen');
        calls.add(argument);
        return true;
      },
    );
    addTearDown(bars.dispose);
    return (bars: bars, calls: calls);
  }

  test('on: the bars hidden; swiped in, hidden again a moment later', () async {
    final (:bars, :calls) = make();
    await bars.set(true);
    expect(calls, [true]);
    bars.barsChanged(barsShown: true);
    expect(bars.hidingAgain, isTrue);
    await Future<void>.delayed(after * 3);
    expect(calls, [true, true]);
    expect(bars.hidingAgain, isFalse);
  });

  test('turned off while the hiding waits: the old timer does not turn it on again', () async {
    final (:bars, :calls) = make();
    await bars.set(true);
    bars.barsChanged(barsShown: true);
    await bars.set(false);
    expect(bars.hidingAgain, isFalse);
    await Future<void>.delayed(after * 3);
    expect(calls, [true, false]);
  });

  test('off, or the bars hidden: nothing waits; not Android: nothing is asked', () async {
    final (:bars, :calls) = make();
    bars.barsChanged(barsShown: true);
    await bars.set(true);
    bars.barsChanged(barsShown: false);
    expect(bars.hidingAgain, isFalse);
    expect(calls, [true]);
    final desktop = make(android: false);
    await desktop.bars.set(true);
    expect(desktop.calls, isEmpty);
  });
}

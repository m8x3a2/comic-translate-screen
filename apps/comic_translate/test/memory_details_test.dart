// "Memory in detail": the span picked, its peak, the marks of what happened.

import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/ui/common/memory_button.dart';
import 'package:comic_translate/ui/settings/memory_details.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

final _now = DateTime(2026, 12, 8, 12);

MemorySample _s(int minutesAgo, int used, int app) =>
    MemorySample(usedMb: used, totalMb: 11000, appMb: app, at: _now.subtract(Duration(minutes: minutesAgo)));

final _samples = [_s(90, 3000, 200), _s(30, 9000, 6500), _s(10, 7000, 4000), _s(0, 5000, 500)];

class _Watch extends MemoryWatch {
  @override
  List<MemorySample> build() => _samples;
}

class _Marks extends MemoryMarks {
  @override
  List<MemoryMark> build() => [
    MemoryMark(_now.subtract(const Duration(minutes: 31)), 'loaded', 'opus_mt'),
    MemoryMark(_now.subtract(const Duration(minutes: 5)), 'unloaded'),
  ];
}

void main() {
  test('the span keeps its own samples; the peak is the most of each, with its time', () {
    final span = memoryInSpan(_samples, 60, now: _now);
    expect(span, hasLength(3));
    final peak = memoryPeak(span)!;
    expect((peak.device.usedMb, peak.app.appMb), (9000, 6500));
    expect(memoryInSpan(_samples, 15, now: _now), hasLength(2));
    expect(memoryPeak(const []), isNull);
  });

  testWidgets('the screen: spans to pick, the peak, the marks, a span of one\'s own', (tester) async {
    tester.view.physicalSize = const Size(1000, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          memoryWatchProvider.overrideWith(_Watch.new),
          memoryMarksProvider.overrideWith(_Marks.new),
        ],
        child: const MaterialApp(
          locale: Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: MemoryDetailsScreen(),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('15 мин'), findsOneWidget);
    expect(find.text('24 ч'), findsOneWidget);
    // 15 minutes: the unloading is in it, the loading is not.
    expect(find.textContaining('модели выгружены'), findsOneWidget);
    expect(find.textContaining('загружено: opus_mt'), findsNothing);
    await tester.tap(find.text('1 ч'));
    await tester.pump();
    expect(find.textContaining('загружено: opus_mt'), findsOneWidget);
    expect(find.textContaining('Устройство: 8.8 GB'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('memory-span-own')), '120');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}

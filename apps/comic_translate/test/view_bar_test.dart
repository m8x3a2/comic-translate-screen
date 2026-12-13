// The view's buttons over the page (the owner, 2026-12-09): on a phone held
// upright the fold button was pushed off the screen's left edge; the page
// arrows turn pages and can be hidden.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/pipeline/page_pipeline.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/state/page_layout.dart';
import 'package:comic_translate/state/workspace.dart';
import 'package:comic_translate/ui/app.dart';
import 'package:comic_translate/ui/common/panels.dart';
import 'package:comic_translate/ui/shell_full/page_viewer.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/fake_plugins.dart';

void main() {
  late Directory dir;
  late AppServices services;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cts_view_bar_test_');
    services = AppServices.create(
      dataDirOverride: dir.path,
      secretStore: MemorySecretStore(),
      registry: fakeRegistry(),
    );
  });

  tearDown(() async {
    await services.dispose();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Images shown by the widgets may still be open; the folder is in temp.
    }
  });

  Future<ProviderContainer> openPages(WidgetTester tester, Size screen, int count, {bool enlargeFirst = false}) async {
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final paths = [for (var i = 1; i <= count; i++) p.join(dir.path, 'page$i.png')];
    await tester.runAsync(() async {
      for (final path in paths) {
        await ImageCodec.writeFile(path, RgbImage.filled(60, 80, 255, 255, 255));
      }
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          servicesProvider.overrideWithValue(services),
          initialSettingsProvider.overrideWithValue(fakeSettings()),
          workerRegistryProvider.overrideWithValue(fakeRegistry),
          if (enlargeFirst)
            pageLayoutProvider.overrideWith((ref) {
              final current = ref.watch(workspaceProvider.select((s) => s.current));
              return RenderLayout(current == 0 ? 1.5 : 1, []);
            }),
        ],
        child: const ComicTranslateApp(),
      ),
    );
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    await tester.runAsync(() => container.read(workspaceProvider.notifier).addInputs(paths));
    await tester.pump();
    await tester.pump();
    return container;
  }

  test('the buttons kept first stay when the room is short; one place is left for "more"', () {
    expect(fitBarItems([0, 3, 3, 6, 1, 2, 4], 6 * 48), {0, 4, 5, 1, 2});
    expect(fitBarItems([0, 1], 1000), {0, 1});
    expect(fitBarItems([0, 1], 10), {0});
  });

  testWidgets('a phone held upright: the fold button on the screen, the rest in "more"; arrows turn pages', (
    tester,
  ) async {
    final container = await openPages(tester, const Size(384, 800), 3);
    final fold = find.byKey(const ValueKey('zoom-bar-hide'));
    expect(fold, findsOneWidget);
    expect(tester.getRect(fold).left, greaterThanOrEqualTo(0), reason: 'not off the left edge');
    expect(find.byKey(const ValueKey('zoom-bar-more')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.byKey(const ValueKey('page-next')));
    await tester.pump();
    expect(container.read(workspaceProvider).current, 1);
    await tester.tap(find.byKey(const ValueKey('page-back')));
    await tester.pump();
    expect(container.read(workspaceProvider).current, 0);

    // Hidden by the "more" menu, and remembered.
    await tester.tap(find.byKey(const ValueKey('zoom-bar-more')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('page-arrows-toggle')));
    await tester.pumpAndSettle();
    expect(container.read(settingsProvider).hiddenPanels, contains(Panels.pageArrows));
    expect(find.byKey(const ValueKey('page-next')), findsNothing);
  });

  testWidgets('a computer: every button in the bar, the arrows among them', (tester) async {
    await openPages(tester, const Size(1400, 900), 2);
    expect(find.byKey(const ValueKey('page-next')), findsOneWidget);
    expect(find.byKey(const ValueKey('open-reader')), findsOneWidget);
    expect(find.byIcon(Icons.crop_original), findsOneWidget);
  });

  testWidgets('on a phone, the reference layouts keep every control in place on both pages', (tester) async {
    final container = await openPages(tester, const Size(360, 800), 2, enlargeFirst: true);
    Finder control(String key) => find.byKey(ValueKey(key));
    List<Rect> checkRow(List<String> middle, {required int page}) {
      final keys = ['zoom-bar-hide', ...middle, 'zoom-fit', 'open-reader', 'zoom-bar-more'];
      final rects = [for (final key in keys) tester.getRect(control(key).hitTestable())];
      expect(rects.first.left, greaterThanOrEqualTo(12));
      expect(rects.last.right, lessThanOrEqualTo(348));
      for (final (index, rect) in rects.indexed.skip(1)) {
        expect(rect.left, greaterThanOrEqualTo(rects[index - 1].right - 0.01));
        expect(rect.center.dy, closeTo(rects.first.center.dy, 0.01));
      }
      expect(find.byIcon(Icons.zoom_out_map), page == 0 ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
      return rects;
    }

    const arrows = ['page-back', 'page-next', 'zoom-level'];
    final first = checkRow(arrows, page: 0);
    expect(tester.widget<IconButton>(control('page-back')).onPressed, isNull);
    expect(control('zoom-out'), findsNothing);
    await tester.tap(control('page-next'));
    await tester.pump();
    expect(container.read(workspaceProvider).current, 1);
    expect(checkRow(arrows, page: 1), first);
    expect(tester.widget<IconButton>(control('page-next')).onPressed, isNull);

    await tester.tap(control('zoom-bar-more'));
    await tester.pumpAndSettle();
    await tester.tap(control('page-arrows-toggle'));
    await tester.pumpAndSettle();
    const zoom = ['zoom-out', 'zoom-level', 'zoom-in'];
    expect(checkRow(zoom, page: 1), first);
    expect(control('page-next'), findsNothing);
    container.read(workspaceProvider.notifier).select(0);
    await tester.pump();
    expect(checkRow(zoom, page: 0), first);
  });
}

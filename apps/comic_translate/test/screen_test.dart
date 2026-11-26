// The Screen Translator's logic: frames compared, readings compared, plates
// laid out, areas read once or watched (with a fake screen and reader).

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:comic_translate/screen/frame_diff.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/screen/overlay_painter.dart';
import 'package:comic_translate/screen/screen_controller.dart';
import 'package:comic_translate/screen/screen_history.dart';
import 'package:comic_translate/screen/screen_native.dart';
import 'package:comic_translate/screen/screen_pipeline.dart';
import 'package:comic_translate/screen/screen_session.dart';
import 'package:comic_translate/screen/text_similarity.dart';
import 'package:ct_core/ct_core.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';

/// A BGRA picture of [w] × [h] filled with [v], with a bright bar of [bar]
/// rows at the top (the "text").
Uint8List _bgra(int w, int h, {int v = 40, int bar = 0}) {
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final c = y < bar ? 230 : v;
      out.fillRange((y * w + x) * 4, (y * w + x) * 4 + 3, c);
      out[(y * w + x) * 4 + 3] = 255;
    }
  }
  return out;
}

class _FakeScreen implements ScreenNative {
  var picture = _bgra(200, 100);
  final overlays = <int, ScreenRect>{};
  var visible = true;
  var excluded = true;
  var captures = 0;
  final visibleAtCapture = <bool>[];

  @override
  Future<ScreenShot> capture(ScreenRect rect) async {
    captures++;
    visibleAtCapture.add(visible);
    return ScreenShot(200, 100, picture);
  }

  @override
  Future<bool> showOverlay(int id, ScreenRect rect, Uint8List rgba, {bool interactive = false}) async {
    overlays[id] = rect;
    if (interactive) this.interactive.add(id);
    return excluded;
  }

  @override
  Future<void> removeOverlay(int id) async => overlays.remove(id);

  @override
  Future<void> removeAllOverlays() async => overlays.clear();

  @override
  Future<void> setOverlaysVisible(bool v) async => visible = v;

  @override
  Future<void> setHotKeys(bool on) async {}

  final shown = <int, bool>{};

  @override
  Future<void> setOverlayShown(int id, bool v) async => shown[id] = v;

  @override
  Future<ScreenRect> dragOverlay(int id) async => const ScreenRect(0, 0, 56, 56);

  final widgets = StreamController<WidgetEvent>.broadcast();
  final chooser = StreamController<ChooserEvent>.broadcast();
  final keys = StreamController<int>.broadcast();
  final calls = <String>[];
  int? outside;
  var escape = false;
  var active = false;
  var chooserOpen = false;
  final interactive = <int>{};

  @override
  Stream<WidgetEvent> get widgetEvents => widgets.stream;

  @override
  Stream<ChooserEvent> get chooserEvents => chooser.stream;

  @override
  Future<void> setActive(bool on) async => active = on;

  @override
  Future<void> showProgram(bool show) async => calls.add('program $show');

  @override
  Future<void> watchOutside(int? id) async => outside = id;

  @override
  Future<void> setEscape(bool on) async => escape = on;

  @override
  Future<ScreenRect> openChooser({required bool multi, String hint = '', int? bar}) async {
    calls.add('chooser multi=$multi');
    chooserOpen = true;
    return const ScreenRect(0, 0, 1920, 1080);
  }

  @override
  Future<void> closeChooser() async => chooserOpen = false;

  @override
  Future<void> setExcludeFromCapture(bool on) async => excluded = on;

  @override
  Stream<int> get hotKeys => keys.stream;

  @override
  Future<MonitorInfo> monitor({int? x, int? y}) async =>
      const MonitorInfo(ScreenRect(0, 0, 1920, 1080), ScreenRect(0, 0, 1920, 1040), 96);
}

class _FakeHost implements ScreenHost {
  _FakeHost(this.screen);

  final _FakeScreen screen;
  var tool = const ScreenToolSettings(watchMs: 200);
  final opened = <bool>[];
  var off = false;

  @override
  AppLocalizations get l => lookupAppLocalizations(const Locale('en'));

  @override
  ScreenToolSettings get settings => tool;

  @override
  Future<void> change(ScreenToolSettings Function(ScreenToolSettings s) change) async => tool = change(tool);

  @override
  String translatorName(String id) => id;

  @override
  String get programTranslator => 'google';

  @override
  Future<bool> translatorApproved() async => true;

  @override
  void resetPipeline() {}

  @override
  ScreenSession newSession(void Function(ScreenSessionState state) onChange) => ScreenSession(
    native: screen,
    reader: (image, cancel, whole) async => [
      TextBlock(xyxy: const BBox(5, 5, 50, 30), text: 'Hi', translation: 'Привет'),
    ],
    painter: (blocks, w, h, look, area) async => Uint8List(w * h * 4),
    settings: tool,
    onChange: onChange,
  );

  @override
  void openProgram({required bool settings}) => opened.add(settings);

  @override
  void turnOff() => off = true;
}

void main() {
  test('frames: the same picture differs by nothing, a new line of text by a lot', () {
    final a = thumbOf(_bgra(200, 100), 200, 100);
    final b = thumbOf(_bgra(200, 100, bar: 20), 200, 100);
    expect(a.width, lessThanOrEqualTo(96));
    expect(frameDiff(a, thumbOf(_bgra(200, 100), 200, 100)), 0);
    expect(frameDiff(a, b), greaterThan(WatchState.changed));
    expect(frameDiff(a, thumbOf(_bgra(100, 100), 100, 100)), 255);
  });

  test('watch: a change is read once it settles; the same picture is not read again', () {
    final w = WatchState();
    final blank = thumbOf(_bgra(200, 100), 200, 100);
    final text = thumbOf(_bgra(200, 100, bar: 20), 200, 100);
    final more = thumbOf(_bgra(200, 100, bar: 40), 200, 100);
    expect(w.next(blank), WatchStep.settling);
    expect(w.next(blank), WatchStep.read);
    w.read(blank);
    expect(w.next(blank), WatchStep.same);
    // Text being typed: changes twice, then stays.
    expect(w.next(text), WatchStep.settling);
    expect(w.next(more), WatchStep.settling);
    expect(w.next(more), WatchStep.read);
    w.read(more);
    expect(w.next(more), WatchStep.same);
  });

  test('readings that differ by a letter are the same text; another line is not', () {
    expect(sameText('Hello, Ash! Run!', 'Hello Ash! Run.'), isTrue);
    expect(sameText('Hello, Ash! Run!', 'He11o, Ash! Run!'), isTrue);
    expect(sameText('Hello, Ash! Run!', 'Where is the key?'), isFalse);
    expect(textSimilarity('', ''), 1);
    expect(textSimilarity('abc', ''), 0);
  });

  test('plates: the biggest size that fits; too long a text grows the plate down', () {
    // A fake font: every character 0.6 of the size wide, lines 1.2 of the size.
    double measure(String text, double size, double width) {
      final perLine = (width / (size * 0.6)).floor().clamp(1, 1 << 20);
      return ((text.length / perLine).ceil()) * size * 1.2;
    }

    final block = TextBlock(xyxy: const BBox(10, 10, 210, 50), translation: 'Привет!')
      ..lines = [const TextLine.box(BBox(10, 10, 210, 50))];
    final plates = layoutPlates([block], 400, 300, measure);
    expect(plates.single.fits, isTrue);
    expect(plates.single.fontSize, greaterThan(minPlateFont));
    expect(plates.single.box, const BBox(7, 7, 213, 53));

    final long = TextBlock(xyxy: const BBox(10, 10, 60, 30), translation: 'Очень длинный перевод ' * 6);
    final grown = layoutPlates([long], 400, 300, measure).single;
    expect(grown.fits, isFalse);
    expect(grown.fontSize, minPlateFont);
    expect(grown.box.y2, greaterThan(33));
    // Untranslated blocks get no plate.
    expect(layoutPlates([TextBlock(xyxy: const BBox(0, 0, 50, 20))], 100, 100, measure), isEmpty);
  });

  test('pieces of one paragraph share a font size; a long word widens the plate, it is never broken', () {
    double measure(String text, double size, double width) {
      final perLine = (width / (size * 0.6)).floor().clamp(1, 1 << 20);
      return ((text.length / perLine).ceil()) * size * 1.2;
    }

    TextBlock piece(int y1, int y2, String t) =>
        TextBlock(xyxy: BBox(40, y1, 120, y2), translation: t)..lines = [TextLine.box(BBox(40, y1, 120, y2))];
    // "STOP / AND / HIDE!" found as three pieces, one under the other.
    final pieces = [piece(10, 40, 'СТОЙ'), piece(42, 72, 'И'), piece(74, 90, 'прячься!')];
    final shared = layoutPlates(pieces, 300, 200, measure);
    expect({for (final p in shared) p.fontSize}, hasLength(1));
    final each = layoutPlates(pieces, 300, 200, measure, sizeEach: true);
    expect({for (final p in each) p.fontSize}.length, greaterThan(1));
    // Far apart: their own sizes.
    final apart = layoutPlates([piece(10, 40, 'СТОЙ'), piece(150, 166, 'прячься!')], 300, 200, measure);
    expect(apart.first.fontSize, isNot(apart.last.fontSize));
    // A piece that does not fit at all (a long text in a one-line box) does not shrink its neighbours.
    final crowded = layoutPlates(
      [
        piece(10, 40, 'Оса атакует'),
        TextBlock(xyxy: const BBox(40, 42, 120, 56), translation: 'Очень длинный перевод ' * 8)
          ..lines = [const TextLine.box(BBox(40, 42, 120, 56))],
      ],
      300,
      200,
      measure,
    );
    expect(crowded.first.fontSize, greaterThan(minPlateFont));
    expect(crowded.last.fits, isFalse);
    // A word wider than its block: the plate widens instead of breaking it.
    final narrow = TextBlock(xyxy: const BBox(100, 10, 120, 30), translation: 'Использовать');
    final plate = layoutPlates([narrow], 300, 200, measure).single;
    expect(plate.box.width - 2 * plateInset, greaterThanOrEqualTo(roughWidth('Использовать', minPlateFont)));
  });

  test('in place: the paper colour around the block and a text colour that reads on it', () {
    final area = RgbImage.filled(60, 40, 250, 250, 240);
    final (paper, ink) = inPlaceColours(area, const BBox(10, 10, 50, 30));
    expect(paper.toARGB32(), 0xFFFAFAF0);
    expect(ink.computeLuminance(), lessThan(0.1));
    final dark = RgbImage.filled(60, 40, 20, 20, 30);
    expect(inPlaceColours(dark, const BBox(10, 10, 50, 30)).$2.computeLuminance(), greaterThan(0.8));
  });

  group('session', () {
    late _FakeScreen screen;
    late List<String> reads;
    late String text;
    late ScreenSession session;

    setUp(() {
      screen = _FakeScreen();
      reads = [];
      text = 'Hello!';
      session = ScreenSession(
        native: screen,
        reader: (image, cancel, whole) async {
          reads.add(text);
          if (text.isEmpty) return const [];
          return [TextBlock(xyxy: const BBox(5, 5, 150, 30), text: text, translation: 'Привет: $text')];
        },
        painter: (blocks, w, h, look, area) async => Uint8List(w * h * 4),
        settings: const ScreenToolSettings(watchMs: 200),
        onChange: (_) {},
      );
    });

    tearDown(() => session.dispose());

    test('once: read, shown over the area; again; original; clear', () async {
      await session.addArea(const ScreenRect(100, 100, 200, 100), watch: false);
      expect(reads, ['Hello!']);
      final area = session.state.areas.single;
      expect(area.status, AreaStatus.shown);
      expect(area.translation, 'Привет: Hello!');
      expect(screen.overlays[area.id], const ScreenRect(100, 100, 200, 100));

      text = 'Bye!';
      expect(session.canRepeat, isTrue);
      await session.again();
      expect(reads, ['Hello!', 'Bye!']);
      expect(session.state.areas.single.translation, 'Привет: Bye!');
      expect(screen.overlays, hasLength(1));

      await session.showOriginal(true);
      expect(screen.visible, isFalse);
      expect(session.state.originalShown, isTrue);
      await session.showOriginal(false);
      expect(screen.visible, isTrue);

      await screen.showOverlay(ballOverlayId, const ScreenRect(0, 0, 40, 40), Uint8List(40 * 40 * 4));
      await session.clear();
      expect(session.state.areas, isEmpty);
      // The ball is not a frame: it stays.
      expect(screen.overlays.keys, [ballOverlayId]);
    });

    test('each translation shown is told (the history)', () async {
      final told = <(String, String)>[];
      final session2 = ScreenSession(
        native: screen,
        reader: (image, cancel, whole) async => [
          TextBlock(xyxy: const BBox(5, 5, 150, 30), text: 'Hi', translation: 'Привет'),
          TextBlock(xyxy: const BBox(5, 40, 150, 60), text: 'you', translation: 'ты'),
        ],
        painter: (blocks, w, h, look, area) async => Uint8List(w * h * 4),
        settings: const ScreenToolSettings(),
        onChange: (_) {},
        onTranslated: (text, translation) => told.add((text, translation)),
      );
      await session2.addArea(const ScreenRect(0, 0, 200, 100), watch: false);
      expect(told, [('Hi\nyou', 'Привет\nты')]);
      await session2.dispose();
    });

    test('frames on the screen are kept and shown again; "whole" reaches the reader', () async {
      final wholes = <bool>[];
      final session2 = ScreenSession(
        native: screen,
        reader: (image, cancel, whole) async {
          wholes.add(whole);
          return [TextBlock(xyxy: const BBox(5, 5, 150, 30), text: 'Hi', translation: 'Привет')];
        },
        painter: (blocks, w, h, look, area) async => Uint8List(w * h * 4),
        settings: const ScreenToolSettings(),
        onChange: (_) {},
      );
      await session2.addArea(const ScreenRect(0, 0, 200, 100), watch: false, whole: true);
      final frames = session2.frames;
      expect(frames.single.whole, isTrue);
      expect(frames.single.w, 200);
      await session2.showFrames([...frames, const ScreenFrame(300, 0, 100, 50)]);
      expect(session2.state.areas, hasLength(2));
      expect(wholes, [true, true, false]);
      await session2.dispose();
    });

    test('no text: nothing over the area', () async {
      text = '';
      await session.addArea(const ScreenRect(0, 0, 200, 100), watch: false);
      expect(session.state.areas.single.status, AreaStatus.empty);
      expect(screen.overlays, isEmpty);
    });

    test('watch: read again only when the picture changed and settled', () {
      fakeAsync((async) {
        unawaited(session.addArea(const ScreenRect(0, 0, 200, 100), watch: true));
        async.flushMicrotasks();
        expect(reads, ['Hello!']);
        // The same picture for a while: no new reading.
        async.elapse(const Duration(seconds: 2));
        expect(reads, hasLength(1));
        // New text: read after it settles (two looks), once.
        screen.picture = _bgra(200, 100, bar: 30);
        text = 'Where is the key?';
        async.elapse(const Duration(seconds: 2));
        expect(reads, ['Hello!', 'Where is the key?']);
        expect(session.state.areas.single.translation, 'Привет: Where is the key?');
        // Paused: the picture changes, nothing is read.
        session.setPaused(true);
        screen.picture = _bgra(200, 100, bar: 60);
        async.elapse(const Duration(seconds: 2));
        expect(reads, hasLength(2));
      });
    });

    test('a reading that differs by a letter keeps the translation', () {
      fakeAsync((async) {
        unawaited(session.addArea(const ScreenRect(0, 0, 200, 100), watch: true));
        async.flushMicrotasks();
        screen.picture = _bgra(200, 100, bar: 30);
        text = 'Hel1o!';
        async.elapse(const Duration(seconds: 2));
        expect(reads, ['Hello!', 'Hel1o!']);
        expect(session.state.areas.single.translation, 'Привет: Hello!');
      });
    });

    test('overlays that get into screen pictures are hidden while the screen is pictured', () async {
      screen.excluded = false;
      await session.addArea(const ScreenRect(0, 0, 200, 100), watch: false);
      await session.addArea(const ScreenRect(0, 0, 100, 50), watch: false);
      expect(screen.visibleAtCapture, [isTrue, isFalse]);
      expect(screen.visible, isTrue, reason: 'shown again after the picture');
    });
  });

  test('history: kept in order, the same reading twice in a row once, the oldest go past the limit', () async {
    final dir = await Directory.systemTemp.createTemp('cts_history');
    addTearDown(() => dir.delete(recursive: true));
    final history = ScreenHistory(File('${dir.path}/h/screen_history.jsonl'));
    expect(await history.read(), isEmpty);
    final t = DateTime(2026, 11, 20, 12);
    await history.add(ScreenHistoryEntry(t, 'Hi', 'Привет'));
    await history.add(ScreenHistoryEntry(t, 'Hi', 'Привет'));
    await history.add(ScreenHistoryEntry(t, '', '   '));
    await history.add(ScreenHistoryEntry(t, '', 'Только перевод'));
    final all = await history.read();
    expect([for (final e in all) e.translation], ['Привет', 'Только перевод']);
    expect(all.first.text, 'Hi');
    expect(all.first.time, t);

    // A broken line (a crash while writing) is skipped.
    await history.file.writeAsString('{"t": "x"\n', mode: FileMode.append);
    expect(await history.read(), hasLength(2));

    await history.file.writeAsString(
      [for (var i = 0; i < ScreenHistory.maxEntries; i++) '{"t":"2026-11-20T12:00:00.000","text":"","tr":"n$i"}']
          .join('\n'),
    );
    await history.add(ScreenHistoryEntry(t, '', 'new'));
    final trimmed = await history.read();
    expect(trimmed, hasLength(ScreenHistory.maxEntries));
    expect(trimmed.first.translation, 'n1');
    expect(trimmed.last.translation, 'new');

    await history.clear();
    expect(await history.read(), isEmpty);
  });

  test('untranslated text gets no plate; the "(англ.)" of OPUS-MT goes', () {
    expect(cleanScreenTranslation('SAVE', 'Сохранить'), 'Сохранить');
    expect(cleanScreenTranslation('Kanon', 'Kanon'), '');
    expect(cleanScreenTranslation('1', '1 (англ.)'), '');
    expect(cleanScreenTranslation('Bahnschrift rocks', 'Bahnschrift (англ.) рулит'), 'Bahnschrift рулит');
    expect(cleanScreenTranslation('Hi', ''), '');
  });

  test('the screen reads as "Sites and games"; its translator: as in the program, or offline always Low and quick', () {
    final s = AppSettings()..translator = 'openrouter';
    s.plugins['opus_mt'] = {'level': 'medium'};
    // The default: as in the program.
    var screen = screenSettings(s);
    expect(screen.contentKind, ContentKind.screens);
    expect(screen.translator, 'openrouter');
    expect(screenTranslatorId(s), 'openrouter');
    // Offline: Low and quick on the screen, whatever the program's level.
    s.screenTool = const ScreenToolSettings(translator: 'opus_mt');
    screen = screenSettings(s);
    expect(screen.translator, 'opus_mt');
    expect(screen.plugins['opus_mt'], {'level': 'low', 'quick': true});
    expect(s.translator, 'openrouter', reason: 'the program keeps its own');
    expect(s.plugins['opus_mt'], {'level': 'medium'});
  });

  test('a frame as one text: every block in reading order, one box around them all', () {
    final a = TextBlock(xyxy: const BBox(10, 10, 100, 30), text: 'Hello,')
      ..lines = [const TextLine.box(BBox(10, 10, 100, 30))];
    final b = TextBlock(xyxy: const BBox(20, 40, 180, 60), text: 'my friend!')
      ..lines = [const TextLine.box(BBox(20, 40, 180, 60))];
    final one = wholeFrameBlock([a, b]).single;
    expect(one.text, 'Hello, my friend!');
    expect(one.xyxy, const BBox(10, 10, 180, 60));
    expect(one.lines, hasLength(2));
    expect(wholeFrameBlock([a]), [a]);
  });

  test('frame sets are saved with their frames; broken ones are dropped', () {
    final s = AppSettings()
      ..screenTool = const ScreenToolSettings(
        whole: true,
        sets: [
          ScreenFrameSet('Game', [ScreenFrame(10, 20, 300, 100, watch: true), ScreenFrame(0, 0, 50, 40, whole: true)]),
        ],
      );
    final back = AppSettings.fromJson(s.toJson()).screenTool;
    expect(back.whole, isTrue);
    expect(back.sets.single.name, 'Game');
    expect(back.sets.single.frames.first.watch, isTrue);
    expect(back.sets.single.frames.last.whole, isTrue);
    expect(
      ScreenToolSettings.fromJson({
        'sets': [
          {
            'name': 'Bad',
            'frames': [
              {'x': 1},
            ],
          },
          'nonsense',
        ],
      }).sets,
      isEmpty,
    );
  });

  test('the settings of the Screen Translator are saved and read back', () {
    final s = AppSettings()
      ..screenTool = const ScreenToolSettings(look: ScreenLook.inPlace, watchMs: 800, ballRight: false, ballY: 0.7);
    final back = AppSettings.fromJson(s.toJson()).screenTool;
    expect(back.look, ScreenLook.inPlace);
    expect(back.watchMs, 800);
    expect(back.ballRight, isFalse);
    expect(back.ballY, 0.7);
    expect(back.translator, ScreenToolSettings.sameTranslator);
    expect(back.showInShots, isFalse);
    expect(AppSettings().screenTool.look, ScreenLook.plate);
    // One size per paragraph and a history by default; both kept when changed.
    expect(back.sizeEach, isFalse);
    expect(back.history, isTrue);
    final changed = ScreenToolSettings.fromJson(const ScreenToolSettings(sizeEach: true, history: false).toJson());
    expect(changed.sizeEach, isTrue);
    expect(changed.history, isFalse);
    // The first version saved 'opus_mt' by itself under another key: now as in the program.
    expect(ScreenToolSettings.fromJson({'translator': 'opus_mt'}).translator, ScreenToolSettings.sameTranslator);
    expect(
      ScreenToolSettings.fromJson(const ScreenToolSettings(translator: 'opus_mt', showInShots: true).toJson())
          .showInShots,
      isTrue,
    );
  });

  group('controller', () {
    late _FakeScreen screen;
    late _FakeHost host;
    late ScreenController c;

    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

    Future<void> click(int id, double x, double y) async {
      screen.widgets.add(WidgetEvent(id, 'down', x.round(), y.round()));
      screen.widgets.add(WidgetEvent(id, 'up', x.round(), y.round()));
      await settle();
    }

    Future<void> tap(String item) async {
      final r = c.menuLayout.byId(item)!.rect;
      await click(menuOverlayId, r.center.dx, r.center.dy);
    }

    Future<void> start() async {
      screen = _FakeScreen();
      host = _FakeHost(screen);
      c = ScreenController(screen, host);
      await c.start();
      await settle();
    }

    testWidgets('the ball: a click opens the menu, a press outside or Esc closes it; the program window untouched', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start();
        expect(screen.active, isTrue);
        expect(screen.interactive, contains(ballOverlayId));
        await click(ballOverlayId, 20, 20);
        await Future<void>.delayed(doubleClickTime * 2);
        expect(c.menuOpen, isTrue);
        expect(screen.overlays, contains(menuOverlayId));
        expect(screen.outside, menuOverlayId);
        expect(screen.escape, isTrue);
        // Beside the ball (at the right edge: to its left), inside the work area.
        final menu = screen.overlays[menuOverlayId]!;
        expect(menu.right, lessThanOrEqualTo(screen.overlays[ballOverlayId]!.x));
        expect(menu.bottom, lessThanOrEqualTo(1040));

        screen.widgets.add(const WidgetEvent(menuOverlayId, 'outside', 0, 0));
        await settle();
        expect(c.menuOpen, isFalse);
        expect(screen.shown[menuOverlayId], isFalse);
        expect(screen.outside, isNull);

        await c.openMenu();
        screen.keys.add(10);
        await settle();
        expect(c.menuOpen, isFalse);
        expect(screen.calls.where((x) => x.startsWith('program')), isEmpty);
        await c.dispose();
        expect(screen.active, isFalse);
        expect(screen.overlays, isEmpty);
      });
    });

    testWidgets('a double click on the ball translates the whole screen', (tester) async {
      await tester.runAsync(() async {
        await start();
        await click(ballOverlayId, 20, 20);
        await click(ballOverlayId, 20, 20);
        await Future<void>.delayed(doubleClickTime * 2);
        expect(c.menuOpen, isFalse);
        expect(c.state.areas.single.rect, const ScreenRect(0, 0, 1920, 1080));
        await c.dispose();
      });
    });

    testWidgets('menu, Area: the chooser opens, the frame drawn is read', (tester) async {
      await tester.runAsync(() async {
        await start();
        await c.openMenu();
        await tap('once');
        expect(c.menuOpen, isFalse);
        expect(c.choosing, isTrue);
        expect(screen.calls, contains('chooser multi=false'));
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 200, 80)]));
        await settle();
        expect(c.choosing, isFalse);
        expect(c.state.areas.single.rect, const ScreenRect(100, 100, 200, 80));
        expect(c.state.areas.single.watch, isFalse);
        // Its buttons over the frame.
        expect(screen.interactive, contains(chipOverlayBase + c.state.areas.single.id));
        await c.dispose();
      });
    });

    testWidgets('several frames: the bar counts them, "Remember" reads them all and keeps a set', (tester) async {
      await tester.runAsync(() async {
        await start();
        await c.choose(watch: false, multi: true);
        expect(screen.overlays, contains(barOverlayId));
        const a = ScreenRect(10, 10, 100, 40), b = ScreenRect(300, 300, 120, 50);
        screen.chooser.add(const ChooserEvent('rect', [a]));
        screen.chooser.add(const ChooserEvent('rect', [a, b]));
        await settle();
        final remember = c.barLayout!.byId('bar:remember')!.rect;
        await click(barOverlayId, remember.center.dx, remember.center.dy);
        expect(screen.chooserOpen, isFalse);
        expect(screen.overlays, isNot(contains(barOverlayId)));
        expect([for (final x in c.state.areas) x.rect], unorderedEquals([a, b]));
        expect(host.tool.sets.single.frames, hasLength(2));
        await c.dispose();
      });
    });

    testWidgets('menu: plate, translator, settings, off', (tester) async {
      await tester.runAsync(() async {
        await start();
        await c.openMenu();
        await tap('look');
        expect(host.tool.look, ScreenLook.inPlace);
        await tap('translator');
        expect(host.tool.translator, 'opus_mt');
        await tap('translator');
        expect(host.tool.translator, ScreenToolSettings.sameTranslator);
        await tap('settings');
        expect(host.opened, [true]);
        expect(c.menuOpen, isFalse);
        await c.openMenu();
        await tap('off');
        expect(host.off, isTrue);
        await c.dispose();
      });
    });
  });
}

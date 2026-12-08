// The Screen Translator's pictures of the screen and its history (the review
// of 2026-11-28), with a screen that answers late on purpose:
// - with our windows in screen pictures (the setting, or Windows could not
//   keep them out), pictures taken at once share one hiding: none of them
//   has our own translation or notice in it, and they show again after;
// - "Original" turned off while a picture is taken waits for its end; the
//   end of the session never leaves the next one's translations hidden;
// - a frame moved while it is read does not show the old answer;
// - the history keeps every reading added at once, at its limit too, and a
//   clearing is not undone by a reading being added;
// - the remembered translations do not grow without end.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:comic_translate/screen/screen_history.dart';
import 'package:comic_translate/screen/screen_native.dart';
import 'package:comic_translate/screen/screen_pipeline.dart';
import 'package:comic_translate/screen/screen_session.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// A screen whose calls take a while (in the order made, as the platform
/// channel takes them); it tells whether our windows were shown when each
/// picture was taken.
class _SlowScreen implements ScreenNative {
  var visible = true;
  final shownAtCapture = <bool>[];
  final shownAt = <ScreenRect>[];
  final calls = <String>[];
  Duration delay = const Duration(milliseconds: 15);

  @override
  Future<ScreenShot> capture(ScreenRect rect) async {
    calls.add('capture');
    await Future<void>.delayed(delay);
    shownAtCapture.add(visible);
    final w = rect.w, h = rect.h;
    final bgra = Uint8List(w * h * 4);
    // Not of one colour: a white line across black.
    for (var i = 0; i < w * h; i++) {
      bgra[i * 4 + 3] = 255;
    }
    bgra.fillRange((h ~/ 2) * w * 4, (h ~/ 2 + 1) * w * 4, 255);
    return ScreenShot(w, h, bgra);
  }

  @override
  Future<Set<int>?> hideOverlaysIn(ScreenRect rect) async => null;

  @override
  Future<void> endHideOverlaysIn() async {}

  // One switch, as on Windows.
  @override
  Future<void> setTranslationsVisible(bool v) => setOverlaysVisible(v);

  @override
  Future<void> setOverlaysVisible(bool v) async {
    calls.add(v ? 'show' : 'hide');
    await Future<void>.delayed(delay);
    visible = v;
  }

  @override
  Future<MonitorInfo> monitor({int? x, int? y}) async =>
      const MonitorInfo(ScreenRect(0, 0, 1920, 1080), ScreenRect(0, 0, 1920, 1040), 96);

  @override
  Future<bool> showOverlay(int id, ScreenRect rect, Uint8List rgba, {bool interactive = false}) async {
    shownAt.add(rect);
    return false;
  }

  @override
  Future<void> removeOverlay(int id) async => Future<void>.delayed(delay);

  @override
  Future<void> removeAllOverlays() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

ScreenReading _reading(String text) =>
    ScreenReading([TextBlock(xyxy: const BBox(2, 2, 40, 20), text: text, translation: 'перевод $text')]);

void main() {
  ScreenSession session(_SlowScreen screen, ScreenReader reader) => ScreenSession(
    native: screen,
    reader: reader,
    painter: (blocks, w, h, settings, area, scale) async => Uint8List(w * h * 4),
    settings: const ScreenToolSettings(showInShots: true),
    onChange: (_) {},
  );

  test('pictures taken at once share one hiding: none has our windows in it, they show again after', () async {
    final screen = _SlowScreen();
    final s = session(screen, (image, cancel, whole) async => _reading('A'))..noteExcluded(false);
    // Nothing translated yet (only notices and windows of ours could be in
    // the picture): hidden all the same.
    await s.addFrames(const [ScreenFrame(0, 0, 60, 30), ScreenFrame(100, 0, 60, 30), ScreenFrame(200, 0, 60, 30)]);
    expect(screen.shownAtCapture, [false, false, false]);
    expect(screen.visible, isTrue);
    expect(screen.calls.where((c) => c == 'hide'), hasLength(1), reason: 'one hiding for the three');
    // Read again: the same.
    screen.shownAtCapture.clear();
    await s.again();
    expect(screen.shownAtCapture, everyElement(isFalse));
    expect(screen.visible, isTrue);
  });

  test('kept out of pictures by Windows: nothing is hidden', () async {
    final screen = _SlowScreen();
    await session(screen, (image, cancel, whole) async => _reading('A')).addFrames(const [ScreenFrame(0, 0, 60, 30)]);
    expect(screen.calls, isNot(contains('hide')));
  });

  test('"Original" turned off while a picture is taken: shown when it ends; the end shows them again', () async {
    final screen = _SlowScreen()..delay = const Duration(milliseconds: 40);
    final s = session(screen, (image, cancel, whole) async => _reading('A'))..noteExcluded(false);
    await s.showOriginal(true);
    expect(screen.visible, isFalse);
    final reading = s.addFrames(const [ScreenFrame(0, 0, 60, 30)]);
    await Future<void>.delayed(const Duration(milliseconds: 10));
    await s.showOriginal(false);
    await reading;
    expect(screen.shownAtCapture, [false]);
    expect(screen.visible, isTrue);
    // A session that ends with "Original" on leaves them visible for the next.
    await s.showOriginal(true);
    await s.dispose();
    expect(screen.visible, isTrue);
  });

  test('a frame moved while it is read: the old answer is not shown, at the old place or the new', () async {
    final screen = _SlowScreen()..delay = const Duration(milliseconds: 5);
    final first = Completer<ScreenReading>();
    var calls = 0;
    final s = session(screen, (image, cancel, whole) {
      calls++;
      return calls == 1 ? first.future : Future.value(_reading('new place'));
    });
    unawaited(s.addFrames(const [ScreenFrame(0, 0, 60, 30)]));
    await Future<void>.delayed(const Duration(milliseconds: 30));
    final id = s.state.areas.single.id;
    final moving = s.moveArea(id, const ScreenRect(300, 300, 60, 30));
    first.complete(_reading('old place'));
    await moving;
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(screen.shownAt, isNot(contains(const ScreenRect(0, 0, 60, 30))));
    expect(s.state.areas.single.text, 'new place');
    expect(s.state.areas.single.rect, const ScreenRect(300, 300, 60, 30));
  });

  test('an error is told as the program tells it; an answer not whole is counted', () async {
    final screen = _SlowScreen()..delay = Duration.zero;
    final s = ScreenSession(
      native: screen,
      reader: (image, cancel, whole) async => throw ScreenStageException(ScreenStage.translate, StateError('boom')),
      painter: (blocks, w, h, settings, area, scale) async => Uint8List(w * h * 4),
      settings: const ScreenToolSettings(),
      onChange: (_) {},
      describeError: (e) => e is ScreenStageException ? 'перевод: ${e.cause}' : '$e',
    );
    await s.addFrames(const [ScreenFrame(0, 0, 60, 30)]);
    expect(s.state.areas.single.status, AreaStatus.failed);
    expect(s.state.areas.single.error, 'перевод: Bad state: boom');

    final partial = ScreenSession(
      native: screen,
      reader: (image, cancel, whole) async => ScreenReading([
        TextBlock(xyxy: const BBox(2, 2, 40, 20), text: 'one', translation: 'один'),
        TextBlock(xyxy: const BBox(2, 22, 40, 28), text: 'two'),
      ]),
      painter: (blocks, w, h, settings, area, scale) async => Uint8List(w * h * 4),
      settings: const ScreenToolSettings(),
      onChange: (_) {},
    );
    await partial.addFrames(const [ScreenFrame(0, 0, 60, 30)]);
    expect(partial.state.areas.single.status, AreaStatus.shown);
    expect(partial.state.areas.single.missing, 1);
  });

  test('frames merged: a failed request is told on each frame and they can be read apart', () async {
    final screen = _SlowScreen()..delay = Duration.zero;
    var packs = 0;
    final s = ScreenSession(
      native: screen,
      reader: (image, cancel, whole) async => _reading('alone'),
      packReader: (pictures, cancel, {each}) async {
        packs++;
        throw const SocketException('connection reset');
      },
      painter: (blocks, w, h, settings, area, scale) async => Uint8List(w * h * 4),
      settings: const ScreenToolSettings(),
      onChange: (_) {},
      describeError: (e) => e is ScreenPackFailed ? 'together ${e.frames}: ${e.cause}' : '$e',
    );
    await s.addFrames(const [ScreenFrame(0, 0, 60, 30), ScreenFrame(100, 0, 60, 30)], together: true);
    expect(packs, 1);
    expect(s.state.areas.map((a) => a.status), everyElement(AreaStatus.failed));
    expect(s.state.areas.map((a) => a.apart), everyElement(isTrue));
    expect(s.state.areas.first.error, startsWith('together 2: SocketException'));
    await s.readApart();
    expect(packs, 1, reason: 'one by one, not together again');
    expect(s.state.areas.map((a) => a.text), ['alone', 'alone']);
    expect(s.state.areas.map((a) => a.apart), everyElement(isFalse));
  });

  test('frames merged: one frame failing alone leaves the others shown', () async {
    final screen = _SlowScreen()..delay = Duration.zero;
    final s = ScreenSession(
      native: screen,
      reader: (image, cancel, whole) async => _reading('alone'),
      packReader: (pictures, cancel, {each}) async => [
        _reading('first'),
        ScreenReading(const [], found: 0, error: StateError('no picture')),
      ],
      painter: (blocks, w, h, settings, area, scale) async => Uint8List(w * h * 4),
      settings: const ScreenToolSettings(),
      onChange: (_) {},
    );
    await s.addFrames(const [ScreenFrame(0, 0, 60, 30), ScreenFrame(100, 0, 60, 30)], together: true);
    expect(s.state.areas.first.status, AreaStatus.shown);
    expect(s.state.areas.first.text, 'first');
    expect(s.state.areas.last.status, AreaStatus.failed);
    expect(s.state.areas.last.apart, isTrue);
  });

  test('"seen in screen pictures" turned off: nothing is hidden any more', () async {
    final screen = _SlowScreen()..delay = Duration.zero;
    final s = session(screen, (image, cancel, whole) async => _reading('A'))..noteExcluded(false);
    await s.addFrames(const [ScreenFrame(0, 0, 60, 30)]);
    expect(screen.calls, contains('hide'));
    screen.calls.clear();
    s.overlaysKeptOut();
    await s.again();
    expect(screen.calls, isNot(contains('hide')));
  });

  test('a frame closed while it is read: its reading is stopped, nothing is shown or kept', () async {
    final screen = _SlowScreen()..delay = Duration.zero;
    final tokens = <CancelToken>[];
    final answer = Completer<ScreenReading>();
    final translated = <String>[];
    final s = ScreenSession(
      native: screen,
      reader: (image, cancel, whole) {
        tokens.add(cancel);
        return answer.future;
      },
      painter: (blocks, w, h, settings, area, scale) async => Uint8List(w * h * 4),
      settings: const ScreenToolSettings(),
      onChange: (_) {},
      onTranslated: (text, translation) => translated.add(translation),
    );
    unawaited(s.addFrames(const [ScreenFrame(0, 0, 60, 30), ScreenFrame(100, 0, 60, 30)]));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(tokens, hasLength(2));
    await s.remove(s.state.areas.first.id);
    expect(tokens.first.isCancelled, isTrue, reason: 'its own reading stops');
    expect(tokens.last.isCancelled, isFalse, reason: 'the other frame goes on');
    answer.complete(_reading('late'));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(s.state.areas.single.text, 'late');
    expect(translated, ['перевод late'], reason: 'the closed frame kept nothing');
    expect(screen.shownAt, hasLength(1));
  });

  test('frames read together: closing one stops its part, closing all stops the request', () async {
    final screen = _SlowScreen()..delay = Duration.zero;
    late CancelToken group;
    late List<CancelToken> parts;
    final answer = Completer<List<ScreenReading>>();
    final s = ScreenSession(
      native: screen,
      reader: (image, cancel, whole) async => _reading('alone'),
      packReader: (pictures, cancel, {each}) {
        group = cancel;
        parts = each!;
        return answer.future;
      },
      painter: (blocks, w, h, settings, area, scale) async => Uint8List(w * h * 4),
      settings: const ScreenToolSettings(),
      onChange: (_) {},
    );
    unawaited(s.addFrames(const [ScreenFrame(0, 0, 60, 30), ScreenFrame(100, 0, 60, 30)], together: true));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    await s.remove(s.state.areas.first.id);
    expect(parts.first.isCancelled, isTrue);
    expect(parts.last.isCancelled, isFalse);
    expect(group.isCancelled, isFalse, reason: 'the other frame goes on');
    answer.complete([_reading('closed'), _reading('open')]);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(s.state.areas.single.text, 'open');
    await s.remove(s.state.areas.single.id);
    expect(group.isCancelled, isTrue, reason: 'every frame of it closed');
  });

  test('waiting for the worker is told, then reading as usual', () async {
    final screen = _SlowScreen()..delay = Duration.zero;
    final s = session(screen, (image, cancel, whole) async => _reading('A'));
    s.waiting(ScreenWait.editor);
    expect(s.state.wait, ScreenWait.editor);
    await s.addFrames(const [ScreenFrame(0, 0, 60, 30)]);
    expect(s.state.wait, ScreenWait.editor, reason: 'kept across other changes');
    s.waiting(null);
    expect(s.state.wait, isNull);
  });

  test('the remembered translations keep the newest used', () {
    final m = <String, String>{};
    for (var i = 0; i < 10; i++) {
      ScreenPipeline.remember(m, 'k$i', 'v$i', max: 4);
    }
    expect(m.keys, ['k6', 'k7', 'k8', 'k9']);
    ScreenPipeline.remember(m, 'k6', 'v6', max: 4);
    ScreenPipeline.remember(m, 'k10', 'v10', max: 4);
    expect(m.keys, ['k8', 'k9', 'k6', 'k10']);
  });

  group('history', () {
    late Directory dir;
    late File file;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('cts_screen_history_');
      file = File('${dir.path}/h/screen_history.jsonl');
    });
    tearDown(() => dir.deleteSync(recursive: true));

    ScreenHistoryEntry entry(int i) => ScreenHistoryEntry(DateTime(2026, 11, 28), 't$i', 'п$i');

    test('readings added at once (one per frame) are all kept, at the limit too', () async {
      // Each frame adds through a history of its own, as the screen does.
      await Future.wait([for (var i = 0; i < 40; i++) ScreenHistory(file).add(entry(i))]);
      expect((await ScreenHistory(file).read()).map((e) => e.text).toSet(), {for (var i = 0; i < 40; i++) 't$i'});

      await file.writeAsString(
        [for (var i = 0; i < ScreenHistory.maxEntries; i++) '{"t":"2026-11-20T12:00:00.000","text":"","tr":"n$i"}']
            .join('\n'),
      );
      await Future.wait([for (var i = 0; i < 300; i++) ScreenHistory(file).add(entry(1000 + i))]);
      final all = await ScreenHistory(file).read();
      expect(all, hasLength(ScreenHistory.maxEntries));
      expect(all.where((e) => e.text.startsWith('t1')).length, 300, reason: 'none lost');
      expect(all.last.text, 't1299');
      // The same reading twice in a row, across the cut: once.
      await ScreenHistory(file).add(entry(1299));
      expect((await ScreenHistory(file).read()).last.text, 't1299');
      expect((await ScreenHistory(file).read()).where((e) => e.text == 't1299'), hasLength(1));
      expect(file.readAsLinesSync().length, lessThanOrEqualTo(ScreenHistory.maxEntries + ScreenHistory.slack));
    });

    test('a failed reading is kept with its error (the owner\'s wish, 2026-12-08); old lines still read', () async {
      final history = ScreenHistory(file);
      await history.add(entry(1));
      await history.add(ScreenHistoryEntry(DateTime(2026, 12, 8), '', '', error: 'reading failed: HTTP 503'));
      // Nothing at all is not kept.
      await history.add(ScreenHistoryEntry(DateTime(2026, 12, 8), '', ''));
      final all = await ScreenHistory(file).read();
      expect([for (final e in all) (e.translation, e.error)], [('п1', ''), ('', 'reading failed: HTTP 503')]);
    });

    test('a clearing while readings are added is not undone', () async {
      await file.parent.create(recursive: true);
      await file.writeAsString(
        '${[for (var i = 0; i < ScreenHistory.maxEntries + ScreenHistory.slack; i++) '{"t":"2026-11-20T12:00:00.000","text":"","tr":"old$i"}'].join('\n')}\n',
      );
      final picture = File('${dir.path}/screen_last_empty.png')..writeAsBytesSync([1, 2, 3]);
      final adding = ScreenHistory(file).add(entry(1));
      final clearing = ScreenHistory(file).clear(alsoFiles: [picture]);
      final after = ScreenHistory(file).add(entry(2));
      await Future.wait([adding, clearing, after]);
      final all = await ScreenHistory(file).read();
      expect(all.where((e) => e.translation.startsWith('old')), isEmpty);
      expect(all.map((e) => e.text), ['t2']);
      expect(picture.existsSync(), isFalse);
    });

    test('a last line cut by a crash does not take the next reading with it', () async {
      await file.parent.create(recursive: true);
      await file.writeAsString('{"t":"2026-11-20T12:00:00.000","text":"a","tr":"б"}\n{"t": "x"');
      await ScreenHistory(file).add(entry(5));
      expect((await ScreenHistory(file).read()).map((e) => e.text), ['a', 't5']);
    });
  });
}

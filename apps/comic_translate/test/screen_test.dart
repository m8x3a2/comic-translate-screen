// The Screen Translator's logic: frames compared, readings compared, plates
// laid out, areas read once or watched (with a fake screen and reader), why
// nothing is shown, the windows of translations, the keys.

import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:comic_translate/screen/frame_diff.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/screen/overlay_painter.dart';
import 'package:comic_translate/screen/screen_controller.dart';
import 'package:comic_translate/screen/screen_history.dart';
import 'package:comic_translate/screen/screen_keys.dart';
import 'package:comic_translate/screen/screen_native.dart';
import 'package:comic_translate/screen/screen_pipeline.dart';
import 'package:comic_translate/screen/screen_session.dart';
import 'package:comic_translate/screen/surface_ui.dart';
import 'package:comic_translate/screen/text_similarity.dart';
import 'package:comic_translate/screen/translation_window.dart';
import 'package:comic_translate/ui/common/key_bindings.dart' show KeyCombo;
import 'package:ct_core/ct_core.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter/painting.dart' as painting;
import 'package:flutter/services.dart' show FontLoader, LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show Color, Locale;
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

/// A picture with some "text" in it (not of one colour).
Uint8List _page({int bar = 6}) => _bgra(200, 100, bar: bar);

class _FakeScreen implements ScreenNative {
  var picture = _page();
  final overlays = <int, ScreenRect>{};

  /// The last picture of each overlay.
  final pictures = <int, Uint8List>{};
  var monitorInfo = const MonitorInfo(ScreenRect(0, 0, 1920, 1080), ScreenRect(0, 0, 1920, 1040), 96);
  var visible = true;
  var excluded = true;
  var captures = 0;
  ScreenRect? captureFailure;
  Future<ScreenShot>? nextCapture;
  final visibleAtCapture = <bool>[];
  final shows = <int>[];

  /// Where each picture was taken.
  final captured = <ScreenRect>[];

  /// A picture waits for this (null: none).
  Future<void>? captureGate;

  @override
  Future<ScreenShot> capture(ScreenRect rect) async {
    captures++;
    captured.add(rect);
    visibleAtCapture.add(visible);
    final gate = captureGate;
    captureGate = null;
    if (gate != null) await gate;
    if (rect == captureFailure) throw StateError('Capture failed');
    final pending = nextCapture;
    nextCapture = null;
    if (pending != null) return pending;
    return ScreenShot(200, 100, picture);
  }

  @override
  Future<bool> showTallOverlay(int id, ScreenRect rect, Uint8List rgba, {required int fullH, required int top}) async =>
      false;

  @override
  Future<void> scrollOverlay(int id, int top) async {}

  /// The next faint picture (a translation hidden while held) waits for this.
  Future<void>? faintGate;

  @override
  Future<bool> showOverlay(int id, ScreenRect rect, Uint8List rgba, {bool interactive = false}) async {
    final gate = faintGate;
    if (gate != null && rgba.length > 3 && rgba[3] == 1) {
      faintGate = null;
      await gate;
    }
    overlays[id] = rect;
    pictures[id] = rgba;
    shows.add(id);
    if (interactive) {
      this.interactive.add(id);
    } else {
      this.interactive.remove(id);
    }
    return excluded;
  }

  @override
  Future<void> removeOverlay(int id) async {
    overlays.remove(id);
    interactive.remove(id);
  }

  @override
  Future<void> removeAllOverlays() async => overlays.clear();

  bool translations = true;

  @override
  Future<void> setTranslationsVisible(bool v) async => translations = v;

  @override
  Future<void> setOverlaysVisible(bool v) async => visible = v;

  /// Where only the windows over a part were hidden (null: not done so).
  ScreenRect? hiddenIn;
  bool hidesIn = false;

  /// What [hideOverlaysIn] says it hid.
  Set<int> hidesIds = {};

  @override
  Future<Set<int>?> hideOverlaysIn(ScreenRect rect) async {
    if (!hidesIn) return null;
    hiddenIn = rect;
    return hidesIds;
  }

  var endedHideIn = 0;

  @override
  Future<void> endHideOverlaysIn() async {
    endedHideIn++;
    hiddenIn = null;
  }

  var keys = <ScreenHotKey>[];
  var refuse = <int>[];

  @override
  Future<List<int>> setHotKeys(List<ScreenHotKey> keys) async {
    this.keys = keys;
    return [
      for (final k in keys)
        if (refuse.contains(k.id)) k.id,
    ];
  }

  final shown = <int, bool>{};

  @override
  Future<void> setOverlayShown(int id, bool v) async => shown[id] = v;

  ScreenRect? dragTo;
  ScreenRect? outlinedDuringDrag;
  Completer<void>? dragFinished;

  @override
  Future<ScreenRect> dragOverlay(int id, {ScreenRect? frame}) async {
    final start = overlays[id] ?? const ScreenRect(0, 0, 56, 56);
    final end = dragTo ?? start;
    outlinedDuringDrag = frame;
    await dragFinished?.future;
    outlinedDuringDrag = null;
    if (frame == null) return end;
    return ScreenRect(frame.x + end.x - start.x, frame.y + end.y - start.y, frame.w, frame.h);
  }

  final widgets = StreamController<WidgetEvent>.broadcast();
  final chooser = StreamController<ChooserEvent>.broadcast();
  final hotKeys$ = StreamController<int>.broadcast();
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
  Future<ScreenRect> openChooser({required bool multi, String hint = '', int? bar, bool edit = false}) async {
    calls.add('chooser multi=$multi');
    chooserOpen = true;
    chooserEdit = edit;
    chooserRects = [];
    return const ScreenRect(0, 0, 1920, 1080);
  }

  /// Whether the chooser opened lets its frames be changed.
  var chooserEdit = false;

  /// The frames the chooser was last given ([setChooserRects]).
  var chooserRects = <ScreenRect>[];

  @override
  Future<void> setChooserRects(List<ScreenRect> rects) async => chooserRects = [...rects];

  @override
  Future<void> closeChooser() async => chooserOpen = false;

  @override
  Future<void> setExcludeFromCapture(bool on) async => excluded = on;

  @override
  Stream<int> get hotKeys => hotKeys$.stream;

  @override
  Future<MonitorInfo> monitor({int? x, int? y}) async => monitorInfo;
}

/// What the fake translator gives for a frame.
typedef _Read = Future<ScreenReading> Function(RgbImage image, CancelToken cancel, bool whole);

class _FakeHost implements ScreenHost {
  _FakeHost(this.screen);

  final _FakeScreen screen;
  // The screen's own settings (the menu switches its way and translator);
  // "as in the editor" has tests of its own.
  var tool = const ScreenToolSettings(watchMs: 200, profile: ScreenProfile.own);
  final opened = <bool>[];
  var off = false;
  final copied = <String>[];
  var reports = 0;
  var refused = <ScreenKeyAction>[];
  _Read read = (image, cancel, whole) async =>
      ScreenReading([TextBlock(xyxy: const BBox(5, 5, 50, 30), text: 'Hi', translation: 'Привет')]);

  var locale = const Locale('en');

  @override
  AppLocalizations get l => lookupAppLocalizations(locale);

  @override
  ScreenToolSettings get settings => tool;

  /// The translation profiles, the one in use, and those put in place.
  var profileList = <TranslationProfile>[];
  TranslationProfile? active;
  final used = <String>[];

  @override
  List<TranslationProfile> get profiles => profileList;

  @override
  TranslationProfile? get activeProfile => active;

  @override
  Future<void> useProfile(TranslationProfile p) async {
    used.add(p.name);
    active = p;
  }

  @override
  Future<void> change(ScreenToolSettings Function(ScreenToolSettings s) change) async => tool = change(tool);

  @override
  String translatorName(String id) => id;

  @override
  String get programTranslator => 'google';

  @override
  ScreenOcrSettings get ocr => tool.ocr ?? const ScreenOcrSettings();

  @override
  String? spendLine;

  @override
  bool hasKeyStatus = false;

  @override
  Future<({String text, bool error})> keyStatusLine() async => (text: 'Balance: 99.79 CNY', error: false);

  @override
  ScreenOcrLabel get ocrLabel => ocr.byModel
      ? ScreenOcrLabel(
          'Own server',
          model: ocr.model,
          connection: 'LM Studio',
          byModel: true,
          together: ocr.together,
          maxPictures: 10,
          problem: ocr.model.isEmpty ? 'no model chosen' : null,
        )
      : const ScreenOcrLabel('PP-OCR');

  /// The pages of the settings opened.
  final pages = <ScreenSettingsPage>[];

  @override
  void openSettings(ScreenSettingsPage page) {
    pages.add(page);
    opened.add(true);
  }

  @override
  Future<bool> translatorApproved() async => true;

  @override
  void resetPipeline() {}

  @override
  ScreenSession newSession(void Function(ScreenSessionState state) onChange) => ScreenSession(
    native: screen,
    reader: (image, cancel, whole) => read(image, cancel, whole),
    painter: (blocks, w, h, settings, area, scale) async => Uint8List(w * h * 4),
    settings: tool,
    onChange: onChange,
  );

  @override
  void openProgram({required bool settings}) => opened.add(settings);

  @override
  void turnOff() => off = true;

  @override
  void copyText(String text) => copied.add(text);

  @override
  Future<void> bugReport() async => reports++;

  @override
  void keysRefused(List<ScreenKeyAction> actions) => refused = actions;
}

/// A fake reader of [text]: the block's translation is "Привет: text".
ScreenReader _reader(String Function() text, List<String> reads) => (image, cancel, whole) async {
  final t = text();
  reads.add(t);
  if (t.isEmpty) return const ScreenReading([], found: 0);
  return ScreenReading([TextBlock(xyxy: const BBox(5, 5, 150, 30), text: t, translation: 'Привет: $t')]);
};

Future<Uint8List> _paint(List<TextBlock> b, int w, int h, ScreenToolSettings s, RgbImage area, double scale) async =>
    Uint8List(w * h * 4);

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

  test('a picture of one colour is blank; a line of text in it is not', () {
    expect(isBlankShot(ScreenShot(200, 100, _bgra(200, 100))), isTrue);
    expect(isBlankShot(ScreenShot(200, 100, _bgra(200, 100, v: 0))), isTrue, reason: 'a protected window: black');
    expect(isBlankShot(ScreenShot(200, 100, _bgra(200, 100, bar: 1))), isFalse);
  });

  test('plates: the biggest size that fits; long text wraps within the original bounds', () {
    // A fake font: every character 0.6 of the size wide, lines 1.2 of the size.
    double measure(String text, double size, double width, {String? family}) {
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
    final dense = layoutPlates([long], 400, 300, measure).single;
    expect(dense.fits, isTrue);
    expect(dense.fontSize, lessThan(minPlateFont));
    expect(dense.box, const BBox(7, 7, 63, 33));
    expect(dense.text, long.translation.trim());
    // Untranslated blocks get no plate.
    expect(layoutPlates([TextBlock(xyxy: const BBox(0, 0, 50, 20))], 100, 100, measure), isEmpty);
  });

  test('plates: a long word is broken by syllables with the sign, or kept whole and smaller; never cut anywhere '
      '(phone, 2026-12-06: "вчетв|ером", ", что так")', () {
    // A fake font: every character 0.6 of the size wide, lines 1.2 of the size.
    double lineWidth(String text, double size, {String? family}) => text.length * size * 0.6;
    double measure(String text, double size, double width, {String? family}) =>
        text.split('\n').length * size * 1.2 +
        (text.split('\n').any((l) => lineWidth(l, size) > width + 0.01) ? 1e9 : 0);

    final block = TextBlock(xyxy: const BBox(10, 10, 70, 70), translation: 'Простите, вчетвером');
    final broken = layoutPlates([block], 400, 300, measure, lineWidth: lineWidth, style: const PlateStyle(minFont: 4));
    final lines = broken.single.text.split('\n');
    expect(lines.where((l) => RegExp(r'^[,.!?…:;]').hasMatch(l)), isEmpty, reason: 'punctuation stays with its word');
    expect(lines.any((l) => l.endsWith('-')), isTrue, reason: '"вчетвером" broken with a sign: ${broken.single.text}');
    expect(broken.single.text.replaceAll('-\n', '').replaceAll('\n', ' '), 'Простите, вчетвером');

    final marked = layoutPlates(
      [block],
      400,
      300,
      measure,
      lineWidth: lineWidth,
      style: const PlateStyle(minFont: 4, hyphenMark: '='),
    );
    expect(marked.single.text, contains('=\n'));

    final whole = layoutPlates(
      [block],
      400,
      300,
      measure,
      lineWidth: lineWidth,
      style: const PlateStyle(minFont: 4, hyphenate: false),
    );
    expect(whole.single.text.split('\n'), ['Простите,', 'вчетвером']);
    expect(whole.single.fontSize, lessThanOrEqualTo(broken.single.fontSize));
    for (final l in whole.single.text.split('\n')) {
      expect(lineWidth(l, whole.single.fontSize), lessThanOrEqualTo(60.01), reason: 'no line wider than the plate');
    }
  });

  test('A+ past the frame: larger text makes the plate wider, then taller (idea 25); A− gives the frame back', () {
    double lineWidth(String text, double size, {String? family}) => text.length * size * 0.6;
    double measure(String text, double size, double width, {String? family}) =>
        text.split('\n').length * size * 1.2 +
        (text.split('\n').any((l) => lineWidth(l, size) > width + 0.01) ? 1e9 : 0);
    final block = TextBlock(xyxy: const BBox(100, 100, 180, 130), translation: 'Привет, как дела')
      ..lines = [const TextLine.box(BBox(100, 100, 180, 130))];
    List<ScreenPlate> at(double scale) => layoutPlates(
      [block],
      400,
      300,
      measure,
      lineWidth: lineWidth,
      style: PlateStyle(fontScale: scale, minFont: 4),
    );
    final normal = at(1).single;
    expect(normal.box, const BBox(97, 97, 183, 133));
    final bigger = at(1.6).single;
    expect(bigger.fontSize, greaterThan(normal.fontSize));
    expect(bigger.box.width, greaterThan(normal.box.width));
    expect(bigger.box.x1 + bigger.box.x2, closeTo(normal.box.x1 + normal.box.x2, 2), reason: 'about the same middle');
    expect(bigger.fits, isTrue);
  });

  test('plates follow the preferred font size as far as the frame allows', () {
    double measure(String text, double size, double width, {String? family}) {
      final perLine = (width / (size * 0.6)).floor().clamp(1, 1 << 20);
      return ((text.length / perLine).ceil()) * size * 1.2;
    }

    TextBlock block() =>
        TextBlock(xyxy: const BBox(10, 10, 410, 40), translation: 'Привет')
          ..lines = [const TextLine.box(BBox(10, 10, 410, 24)), const TextLine.box(BBox(10, 25, 410, 40))];
    final normal = layoutPlates([block()], 600, 300, measure).single.fontSize;
    final larger = layoutPlates(
      [block()],
      600,
      300,
      measure,
      style: PlateStyle.of(const ScreenToolSettings(fontScale: 1.5)),
    ).single;
    expect(larger.fontSize, greaterThan(normal));
    // A size of its own is also capped by the available space.
    final own = layoutPlates(
      [block()],
      600,
      300,
      measure,
      style: PlateStyle.of(const ScreenToolSettings(fontSize: 40)),
    ).single;
    expect(own.fontSize, closeTo(25, 0.02));
    expect(own.box, const BBox(7, 7, 413, 43));
    // The smallest size is logical: twice as many pixels on a 200 % monitor.
    expect(PlateStyle.of(const ScreenToolSettings(minFont: 12), scale: 2).minFont, 24);
    final tiny = TextBlock(xyxy: const BBox(10, 10, 60, 18), translation: 'Слово')
      ..lines = [const TextLine.box(BBox(10, 10, 60, 18))];
    final tight = layoutPlates(
      [tiny],
      600,
      300,
      measure,
      style: PlateStyle.of(const ScreenToolSettings(minFont: 16)),
    ).single;
    expect(tight.fontSize, closeTo(8 / 1.2, 0.02));
    expect(tight.fits, isTrue);
  });

  test('letter case: capitals become sentences, the rest stays; or all capitals', () {
    expect(capsToSentences('ГДЕ ТЫ? ЖДУ У ВОРОТ.'), 'Где ты? Жду у ворот.');
    expect(capsToSentences('ЭТО... НЕ ТО.\nДА!'), 'Это... Не то.\nДа!');
    expect(capsToSentences('Т.Е.'), 'Т.е.', reason: 'a mark without a space after it ends no sentence');
    expect(capsToSentences('I THINK I CAN'), 'I think I can');
    expect(capsToSentences('2 ЯБЛОКА'), '2 яблока');
    expect(screenTextCase('ПРИВЕТ, МИР!', ScreenTextCase.normal), 'Привет, мир!');
    expect(screenTextCase('Привет, МИР!', ScreenTextCase.normal), 'Привет, МИР!', reason: 'not all capitals');
    expect(screenTextCase('Привет', ScreenTextCase.upper), 'ПРИВЕТ');
    expect(screenTextCase('ПРИВЕТ', ScreenTextCase.asIs), 'ПРИВЕТ');
    expect(screenTextCase('Привет, МИР', ScreenTextCase.lower), 'привет, мир');
    expect(screenTextCase('привет', ScreenTextCase.source, source: 'HELLO THERE'), 'ПРИВЕТ');
    expect(
      screenTextCase('ПРИВЕТ. КАК ДЕЛА?', ScreenTextCase.source, source: 'Hello. How are you?'),
      'Привет. Как дела?',
    );
    expect(screenTextCase('ПРИВЕТ', ScreenTextCase.source), 'ПРИВЕТ', reason: 'nothing read: as it came');
    final block = TextBlock(xyxy: const BBox(0, 0, 300, 40), translation: 'ГДЕ ТЫ?')
      ..lines = [const TextLine.box(BBox(0, 0, 300, 40))];
    expect(
      layoutPlates(
        [block],
        400,
        100,
        (t, s, w, {family}) => s * 1.2,
        style: const PlateStyle(textCase: ScreenTextCase.normal),
      ).single.text,
      'Где ты?',
    );
  });

  testWidgets('a long answer at 150 percent fits both display modes with a large preferred font', (tester) async {
    const text = 'Первая строка перевода, затем вторая.\nИ ещё оченьдлинноесловобезпробелов.';
    final style = PlateStyle.of(const ScreenToolSettings(fontSize: 72), scale: 1.5);
    final area = frameBlock(125, 44)..translation = text;
    final plate = layoutPlates([area], 125, 44, measureWithSystemFont, style: style).single;
    expect(plate.box, const BBox(0, 0, 125, 44));
    expect(plate.text, text);
    expect(plate.fontSize, lessThan(style.fontSize));
    expect(
      measureWithSystemFont(text, plate.fontSize, (plate.box.width - 2 * plateInset).toDouble()),
      lessThanOrEqualTo(plate.box.height - 2 * plateInset),
    );
    expect(plate.fits, isTrue);
    expect(windowFontSize(text, '原文', 125, 44, style, 1.5), lessThan(style.fontSize));
  });

  test('pieces of one paragraph share a font size without shrinking neighbours of a dense piece', () {
    double measure(String text, double size, double width, {String? family}) {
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
    expect(crowded.last.fontSize, lessThan(minPlateFont));
    expect(crowded.last.fits, isTrue);
    // A word wider than its block wraps in the available space.
    final narrow = TextBlock(xyxy: const BBox(100, 10, 120, 30), translation: 'Использовать');
    final plate = layoutPlates([narrow], 300, 200, measure).single;
    expect(plate.box, const BBox(97, 7, 123, 33));
    expect(plate.fits, isTrue);
  });

  test('in place: the paper colour around the block and a text colour that reads on it', () {
    final area = RgbImage.filled(60, 40, 250, 250, 240);
    final (paper, ink) = inPlaceColours(area, const BBox(10, 10, 50, 30));
    expect(paper.toARGB32(), 0xFFFAFAF0);
    expect(ink.computeLuminance(), lessThan(0.1));
    final dark = RgbImage.filled(60, 40, 20, 20, 30);
    expect(inPlaceColours(dark, const BBox(10, 10, 50, 30)).$2.computeLuminance(), greaterThan(0.8));
  });

  test('the whole screen: the user\'s area for its shape, else without the bars on a phone when asked, else all', () {
    const m = MonitorInfo(ScreenRect(0, 0, 1080, 2400), ScreenRect(0, 80, 1080, 2200), 264);
    const t = ScreenToolSettings();
    expect(wholeScreenArea(m, t, touch: true), m.bounds);
    expect(wholeScreenArea(m, t.copyWith(wholeNoBars: true), touch: true), m.work);
    expect(wholeScreenArea(m, t.copyWith(wholeNoBars: true), touch: false), m.bounds, reason: 'a phone\'s only');
    final upright = t.withWholeArea(1080, 2400, const ScreenShare(0, 0.1, 1, 0.5));
    expect(wholeScreenArea(m, upright, touch: true), const ScreenRect(0, 240, 1080, 1200));
    // On its side: another area (none here).
    const side = MonitorInfo(ScreenRect(0, 0, 2400, 1080), ScreenRect(80, 0, 2200, 1080), 264);
    expect(wholeScreenArea(side, upright, touch: true), side.bounds);
    // Too small once the screen is smaller: the whole screen.
    final tiny = t.withWholeArea(1080, 2400, const ScreenShare(0.5, 0.5, 0.001, 0.001));
    expect(wholeScreenArea(m, tiny, touch: true), m.bounds);
    // Kept through the settings file.
    final back = ScreenToolSettings.fromJson(upright.copyWith(wholeNoBars: true).toJson());
    expect(back.wholeAreaFor(1080, 2400), const ScreenShare(0, 0.1, 1, 0.5));
    expect(back.wholeNoBars, isTrue);
    expect(ScreenShare.fromJson([0.5, 0.5, 0.7, 0.2]), isNull, reason: 'past the edge');
  });

  test('the style of the settings: colours with their opacity', () {
    final style = PlateStyle.of(
      const ScreenToolSettings(plateColour: 0xFF102030, textColour: 0xFFFFEB3B, plateOpacity: 0.5),
    );
    expect(style.paper.a, closeTo(0.5, 0.01));
    expect(style.ink.toARGB32(), 0xFFFFEB3B);
    expect(inkOn(const Color(0xFFF7F7F2)).computeLuminance(), lessThan(0.1));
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
        reader: _reader(() => text, reads),
        painter: _paint,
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

      // "Original" hides only the translations: the ball under a finger held
      // on it stays (all our windows went before, the ball too, and its "up"
      // never came, 2026-12-08).
      await session.showOriginal(true);
      expect(screen.translations, isFalse);
      expect(screen.visible, isTrue, reason: 'the ball and the menu stay');
      expect(session.state.originalShown, isTrue);
      await session.showOriginal(false);
      expect(screen.translations, isTrue);
      expect(screen.visible, isTrue);

      await screen.showOverlay(ballOverlayId, const ScreenRect(0, 0, 40, 40), Uint8List(40 * 40 * 4));
      await session.clear();
      expect(session.state.areas, isEmpty);
      // The ball is not a frame: it stays.
      expect(screen.overlays.keys, [ballOverlayId]);
      // "Again" brings the one-time frame back where it was.
      await session.again();
      expect(session.state.areas.single.rect, const ScreenRect(100, 100, 200, 100));
    });

    test('each translation shown is told (the history)', () async {
      final told = <(String, String)>[];
      final session2 = ScreenSession(
        native: screen,
        reader: (image, cancel, whole) async => ScreenReading([
          TextBlock(xyxy: const BBox(5, 5, 150, 30), text: 'Hi', translation: 'Привет'),
          TextBlock(xyxy: const BBox(5, 40, 150, 60), text: 'you', translation: 'ты'),
        ]),
        painter: _paint,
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
          return ScreenReading([TextBlock(xyxy: const BBox(5, 5, 150, 30), text: 'Hi', translation: 'Привет')]);
        },
        painter: _paint,
        settings: const ScreenToolSettings(oneRequest: false),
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

    test('no text: nothing over the area, and it says why', () async {
      text = '';
      await session.addArea(const ScreenRect(0, 0, 200, 100), watch: false);
      expect(session.state.areas.single.status, AreaStatus.empty);
      expect(session.state.areas.single.reason, EmptyReason.noText);
      expect(screen.overlays, isEmpty);
    });

    test('a picture of one colour is not read at all: blank', () async {
      screen.picture = _bgra(200, 100, v: 0);
      final empty = <EmptyReason>[];
      final session2 = ScreenSession(
        native: screen,
        reader: _reader(() => text, reads),
        painter: _paint,
        settings: const ScreenToolSettings(),
        onChange: (_) {},
        onEmpty: (shot, reason) => empty.add(reason),
      );
      await session2.addArea(const ScreenRect(0, 0, 200, 100), watch: false);
      expect(reads, isEmpty);
      expect(session2.state.areas.single.reason, EmptyReason.blank);
      expect(empty, [EmptyReason.blank]);
      await session2.dispose();
    });

    test('why nothing is shown: found but not read, not translated, or translated as itself', () async {
      Future<EmptyReason?> reasonOf(ScreenReading reading) async {
        final s = ScreenSession(
          native: screen,
          reader: (image, cancel, whole) async => reading,
          painter: _paint,
          settings: const ScreenToolSettings(),
          onChange: (_) {},
        );
        await s.addArea(const ScreenRect(0, 0, 200, 100), watch: false);
        final reason = s.state.areas.single.reason;
        await s.dispose();
        return reason;
      }

      final read = TextBlock(xyxy: const BBox(0, 0, 50, 20), text: 'なのになぜ');
      expect(await reasonOf(const ScreenReading([], found: 3)), EmptyReason.unreadable);
      expect(await reasonOf(ScreenReading([read], found: 3)), EmptyReason.untranslated);
      expect(await reasonOf(ScreenReading([read], found: 3, unchanged: 1)), EmptyReason.sameText);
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
        screen.picture = _page(bar: 30);
        text = 'Where is the key?';
        async.elapse(const Duration(seconds: 2));
        expect(reads, ['Hello!', 'Where is the key?']);
        expect(session.state.areas.single.translation, 'Привет: Where is the key?');
        // Paused: the picture changes, nothing is read.
        session.setPaused(true);
        screen.picture = _page(bar: 60);
        async.elapse(const Duration(seconds: 2));
        expect(reads, hasLength(2));
      });
    });

    test('Codex: a watched frame read anew while a press holds it hidden stays hidden until let go', () {
      fakeAsync((async) {
        unawaited(session.addArea(const ScreenRect(0, 0, 200, 100), watch: true));
        async.flushMicrotasks();
        final id = session.state.areas.single.id;
        bool faint() {
          final p = screen.pictures[id]!;
          return p.length > 3 && p[3] == 1 && p.every((b) => b <= 1);
        }

        unawaited(session.peek(id, true));
        async.flushMicrotasks();
        expect(faint(), isTrue);
        // The text changes and is read while held.
        screen.picture = _page(bar: 30);
        text = 'Where is the key?';
        async.elapse(const Duration(seconds: 2));
        expect(session.state.areas.single.translation, 'Привет: Where is the key?');
        expect(faint(), isTrue, reason: 'still held: not drawn');
        // Let go: the newest translation shows.
        unawaited(session.peek(id, false));
        async.flushMicrotasks();
        expect(faint(), isFalse);
      });
    });

    test('Codex: a drawing begun before a press and done while it is held does not show the translation', () {
      fakeAsync((async) {
        Completer<void>? gate;
        final held = ScreenSession(
          native: screen,
          reader: _reader(() => text, reads),
          painter: (b, w, h, s, area, scale) async {
            final g = gate;
            if (g != null) await g.future;
            return _paint(b, w, h, s, area, scale);
          },
          settings: const ScreenToolSettings(watchMs: 200),
          onChange: (_) {},
        );
        addTearDown(held.dispose);
        unawaited(held.addArea(const ScreenRect(0, 0, 200, 100), watch: true));
        async.flushMicrotasks();
        final id = held.state.areas.single.id;
        bool faint() {
          final p = screen.pictures[id]!;
          return p.length > 3 && p[3] == 1 && p.every((b) => b <= 1);
        }

        expect(faint(), isFalse);
        // A new reading starts being drawn, and the drawing waits.
        gate = Completer<void>();
        screen.picture = _page(bar: 30);
        text = 'Where is the key?';
        async.elapse(const Duration(seconds: 2));
        expect(held.state.areas.single.translation, 'Привет: Where is the key?');
        // A press holds it hidden, then the drawing ends.
        unawaited(held.peek(id, true));
        async.flushMicrotasks();
        expect(faint(), isTrue);
        gate.complete();
        gate = null;
        async.flushMicrotasks();
        expect(faint(), isTrue, reason: 'still held: the late drawing is not shown');
        // Let go: the newest translation shows.
        unawaited(held.peek(id, false));
        async.flushMicrotasks();
        expect(faint(), isFalse);
      });
    });

    test('a reading that differs by a letter keeps the translation', () {
      fakeAsync((async) {
        unawaited(session.addArea(const ScreenRect(0, 0, 200, 100), watch: true));
        async.flushMicrotasks();
        screen.picture = _page(bar: 30);
        text = 'Hel1o!';
        async.elapse(const Duration(seconds: 2));
        expect(reads, ['Hello!', 'Hel1o!']);
        expect(session.state.areas.single.translation, 'Привет: Hello!');
      });
    });

    test('watch, "translation only" (no text, only ⋯): a new translation is shown', () {
      fakeAsync((async) {
        var translation = 'Привет';
        final s = ScreenSession(
          native: screen,
          reader: (image, cancel, whole) async => ScreenReading([
            TextBlock(xyxy: const BBox(5, 5, 150, 30), text: onlyTranslationText, translation: translation),
          ]),
          painter: _paint,
          settings: const ScreenToolSettings(watchMs: 200),
          onChange: (_) {},
        );
        unawaited(s.addArea(const ScreenRect(0, 0, 200, 100), watch: true));
        async.flushMicrotasks();
        expect(s.state.areas.single.translation, 'Привет');
        screen.picture = _page(bar: 30);
        translation = 'Где ключ?';
        async.elapse(const Duration(seconds: 2));
        expect(s.state.areas.single.translation, 'Где ключ?');
        unawaited(s.dispose());
        async.flushMicrotasks();
      });
    });

    test('watch "on request": no looking by itself; "Again" reads every frame', () {
      fakeAsync((async) {
        final s = ScreenSession(
          native: screen,
          reader: _reader(() => text, reads),
          painter: _paint,
          settings: const ScreenToolSettings(watchMs: 200, watchMode: ScreenWatchMode.manual),
          onChange: (_) {},
        );
        unawaited(s.addArea(const ScreenRect(0, 0, 200, 100), watch: true));
        async.flushMicrotasks();
        expect(reads, ['Hello!']);
        final looks = screen.captures;
        screen.picture = _page(bar: 30);
        text = 'New line';
        async.elapse(const Duration(seconds: 3));
        expect(screen.captures, looks, reason: 'no looking by itself');
        unawaited(s.again());
        async.flushMicrotasks();
        expect(reads, ['Hello!', 'New line']);
        // Back to "by themselves": the frame looks at the screen again.
        s.settings = const ScreenToolSettings(watchMs: 200);
        screen.picture = _page(bar: 50);
        text = 'Third';
        async.elapse(const Duration(seconds: 2));
        expect(reads.last, 'Third');
        unawaited(s.dispose());
        async.flushMicrotasks();
      });
    });

    test('several frames in one request: one reading for all; each its translation', () async {
      final packs = <int>[];
      final s = ScreenSession(
        native: screen,
        reader: _reader(() => text, reads),
        packReader: (pictures, cancel, {each}) async {
          packs.add(pictures.length);
          return [
            for (final (i, _) in pictures.indexed)
              ScreenReading([TextBlock(xyxy: const BBox(5, 5, 150, 30), text: 't$i', translation: 'п$i')]),
          ];
        },
        painter: _paint,
        settings: const ScreenToolSettings(),
        onChange: (_) {},
      );
      await s.addFrames(const [
        ScreenFrame(0, 0, 200, 100),
        ScreenFrame(300, 0, 200, 100),
        ScreenFrame(0, 300, 200, 100),
      ], together: true);
      expect(packs, [3]);
      expect(reads, isEmpty, reason: 'not one by one');
      expect([for (final a in s.state.areas) a.translation], ['п0', 'п1', 'п2']);
      expect(screen.overlays, hasLength(3));
      await s.dispose();
    });

    test('a failed capture in a group leaves the other frames readable', () async {
      screen.captureFailure = const ScreenRect(300, 0, 200, 100);
      final errors = <Object>[];
      final s = ScreenSession(
        native: screen,
        reader: _reader(() => text, reads),
        packReader: (pictures, cancel, {each}) async => [
          for (final _ in pictures)
            ScreenReading([TextBlock(xyxy: const BBox(5, 5, 150, 30), text: 'original', translation: 'перевод')]),
        ],
        painter: _paint,
        settings: const ScreenToolSettings(),
        onChange: (_) {},
        onError: (error, _) => errors.add(error),
      );
      await s.addFrames(const [
        ScreenFrame(0, 0, 200, 100),
        ScreenFrame(300, 0, 200, 100),
        ScreenFrame(0, 300, 200, 100),
      ], together: true);
      expect(s.state.areas.map((a) => a.status), [AreaStatus.shown, AreaStatus.failed, AreaStatus.shown]);
      expect(s.state.areas[1].error, contains('Capture failed'));
      expect(errors, hasLength(1));
      expect(screen.overlays.keys, unorderedEquals([1, 3]));
      screen.captureFailure = null;
      await s.readNow(2);
      expect(s.state.areas[1].status, AreaStatus.shown);
      await s.dispose();
    });

    test('an answer to an older request never replaces a newer one; "Again" reads while one goes on', () async {
      final answers = <Completer<ScreenReading>>[];
      final errors = <Object>[];
      ScreenReading said(String t) =>
          ScreenReading([TextBlock(xyxy: const BBox(5, 5, 150, 30), text: t, translation: 'перевод $t')]);
      final s = ScreenSession(
        native: screen,
        reader: (image, cancel, whole) {
          final c = Completer<ScreenReading>();
          answers.add(c);
          return c.future;
        },
        painter: _paint,
        settings: const ScreenToolSettings(),
        onChange: (_) {},
        onError: (e, _) => errors.add(e),
      );
      unawaited(s.addArea(const ScreenRect(0, 0, 200, 100), watch: true));
      while (answers.isEmpty) {
        await pumpEventQueue();
      }
      // Asked again (new settings) while the first request goes on.
      unawaited(s.again());
      while (answers.length < 2) {
        await pumpEventQueue();
      }
      answers[1].complete(said('new'));
      await pumpEventQueue();
      expect(s.state.areas.single.translation, 'перевод new');
      // The first answer comes late: left unshown.
      answers[0].complete(said('old'));
      await pumpEventQueue();
      expect(s.state.areas.single.translation, 'перевод new');
      expect(s.state.areas.single.status, AreaStatus.shown);
      // A late failure of an older request does not fail the frame either.
      final olderRequest = s.again();
      while (answers.length < 3) {
        await pumpEventQueue();
      }
      final newerRequest = s.again();
      while (answers.length < 4) {
        await pumpEventQueue();
      }
      answers[3].complete(said('newest'));
      await newerRequest;
      answers[2].completeError(StateError('the old server went away'));
      await olderRequest;
      expect(s.state.areas.single.status, AreaStatus.shown);
      expect(s.state.areas.single.translation, 'перевод newest');
      expect(errors, isEmpty);
      await s.dispose();
    });

    test('a delayed capture cannot replace the result of a newer reading', () async {
      await session.addArea(const ScreenRect(0, 0, 200, 100), watch: false);
      final id = session.state.areas.single.id;
      final capture = Completer<ScreenShot>();
      screen.nextCapture = capture.future;
      final older = session.readNow(id);
      text = 'Newer text';
      await session.readNow(id);
      final count = reads.length;
      text = 'Older text';
      capture.complete(ScreenShot(200, 100, _page()));
      await older;

      expect(reads, hasLength(count));
      expect(session.state.areas.single.text, 'Newer text');
    });

    test('an answer received after a settings change stays marked as read with the old settings', () async {
      final started = Completer<void>();
      final answer = Completer<ScreenReading>();
      final s = ScreenSession(
        native: screen,
        reader: (image, cancel, whole) {
          started.complete();
          return answer.future;
        },
        painter: _paint,
        settings: const ScreenToolSettings(),
        onChange: (_) {},
      );
      addTearDown(s.dispose);
      final reading = s.addArea(const ScreenRect(0, 0, 200, 100), watch: false);
      await started.future;
      s.readingChanged();
      answer.complete(ScreenReading([TextBlock(xyxy: const BBox(5, 5, 50, 30), text: 'hello', translation: 'привет')]));
      await reading;

      expect(s.state.areas.single.translation, 'привет');
      expect(s.outdated, isTrue);
    });

    test('new settings: nothing is read by itself; "Again" then shows the new translation of the same text', () async {
      var translation = 'один';
      var reads = 0;
      final s = ScreenSession(
        native: screen,
        reader: (image, cancel, whole) async {
          reads++;
          return ScreenReading([TextBlock(xyxy: const BBox(5, 5, 150, 30), text: 'Hello', translation: translation)]);
        },
        painter: _paint,
        settings: const ScreenToolSettings(watchMode: ScreenWatchMode.manual),
        onChange: (_) {},
      );
      await s.addArea(const ScreenRect(0, 0, 200, 100), watch: true);
      expect(s.state.areas.single.translation, 'один');
      expect(s.outdated, isFalse);
      translation = 'два';
      s.readingChanged();
      await pumpEventQueue();
      expect(reads, 1, reason: 'no request by itself');
      expect(s.outdated, isTrue, reason: 'the menu tells: from the next reading');
      await s.again();
      expect(reads, 2);
      expect(s.state.areas.single.translation, 'два', reason: 'the same text, read with the new settings');
      expect(s.outdated, isFalse);
      await s.dispose();
    });

    test('why nothing is shown: the detector, the model with the whole frame, translation only', () {
      final block = TextBlock(xyxy: const BBox(5, 5, 150, 30), text: 'Hi');
      expect(const ScreenReading([], found: 0).emptyReason, EmptyReason.noText);
      expect(const ScreenReading([], found: 2).emptyReason, EmptyReason.unreadable);
      // The frame sent whole: its block is not text found.
      expect(const ScreenReading([], found: 1, byFrame: true).emptyReason, EmptyReason.modelNoText);
      expect(
        const ScreenReading([], found: 1, byFrame: true, onlyTranslation: true).emptyReason,
        EmptyReason.modelNoTranslation,
      );
      expect(ScreenReading([block]).emptyReason, EmptyReason.untranslated);
      expect(ScreenReading([block], unchanged: 1).emptyReason, EmptyReason.sameText);
      expect(ScreenReading([block], onlyTranslation: true).emptyReason, EmptyReason.modelNoTranslation);
      final l = lookupAppLocalizations(const Locale('ru'));
      for (final r in EmptyReason.values) {
        expect(emptyReasonShort(l, r).length, lessThan(60), reason: '$r is short in the menu');
        expect(emptyReasonText(l, r), isNotEmpty);
      }
      expect(emptyReasonShort(l, EmptyReason.modelNoTranslation), contains('не вернула перевод'));
      expect(shortError('TranslationException: the answer was empty\nmore'), 'the answer was empty');
    });

    test('the look changed: the translations on the screen are drawn again; clicks per the settings', () async {
      final looks = <ScreenToolSettings>[];
      final s = ScreenSession(
        native: screen,
        reader: _reader(() => text, reads),
        painter: (blocks, w, h, settings, area, scale) async {
          looks.add(settings);
          return Uint8List(w * h * 4);
        },
        settings: const ScreenToolSettings(tapToClose: false),
        onChange: (_) {},
      );
      await s.addArea(const ScreenRect(0, 0, 200, 100), watch: false);
      final id = s.state.areas.single.id;
      expect(screen.interactive, isNot(contains(id)));
      s.settings = const ScreenToolSettings(plateColour: 0xFF1A237E, tapToClose: false);
      await Future<void>.delayed(Duration.zero);
      expect(looks.last.plateColour, 0xFF1A237E, reason: 'drawn again with the new plate');
      expect(reads, hasLength(1), reason: 'not read again');
      // "A click takes it away": the translation takes the mouse.
      s.settings = const ScreenToolSettings(plateColour: 0xFF1A237E);
      await Future<void>.delayed(Duration.zero);
      expect(screen.interactive, contains(id));
      // In a window: nothing over the text.
      s.settings = const ScreenToolSettings(display: ScreenDisplay.window);
      await Future<void>.delayed(Duration.zero);
      expect(screen.overlays, isNot(contains(id)));
      expect(s.blocksOf(id).single.translation, 'Привет: Hello!');
      await s.dispose();
    });

    test('a frame moved is read where it is now; Esc takes the one-time frames only', () async {
      await session.addArea(const ScreenRect(0, 0, 200, 100), watch: false);
      final id = session.state.areas.single.id;
      text = 'Moved';
      await session.moveArea(id, const ScreenRect(50, 60, 200, 100));
      expect(session.state.areas.single.rect, const ScreenRect(50, 60, 200, 100));
      expect(session.state.areas.single.translation, 'Привет: Moved');
      await session.addArea(const ScreenRect(400, 0, 200, 100), watch: true);
      await session.clearOnce();
      expect(session.state.areas.single.watch, isTrue);
    });

    test('overlays that get into screen pictures are hidden while the screen is pictured', () async {
      screen.excluded = false;
      await session.addArea(const ScreenRect(0, 0, 200, 100), watch: false);
      await session.addArea(const ScreenRect(0, 0, 100, 50), watch: false);
      expect(screen.visibleAtCapture, [isTrue, isFalse]);
      expect(screen.visible, isTrue, reason: 'shown again after the picture');
      // Where the system can (Android): only the windows over the part go,
      // the ball elsewhere does not blink.
      screen.hidesIn = true;
      await session.addArea(const ScreenRect(300, 0, 100, 50), watch: false);
      expect(screen.hiddenIn, const ScreenRect(300, 0, 100, 50));
      expect(screen.visibleAtCapture.last, isTrue, reason: 'not all of them hidden');
    });

    test('the ball hidden over the part pictured comes back even when "Original" was turned on meanwhile', () async {
      expect(screenBallId, ballOverlayId);
      screen.excluded = false;
      // A translation shown in screen pictures: from now on ours hide.
      await session.addArea(const ScreenRect(0, 0, 200, 100), watch: false);
      screen.hidesIn = true;
      screen.hidesIds = {ballOverlayId};
      // "Original" turned on while the screen is pictured.
      final gate = Completer<void>();
      screen.captureGate = gate.future;
      final adding = session.addArea(const ScreenRect(300, 0, 100, 50), watch: false);
      await pumpEventQueue();
      expect(screen.hiddenIn, isNotNull);
      final original = session.showOriginal(true);
      gate.complete();
      await adding;
      await original;
      expect(screen.endedHideIn, 1, reason: 'the ball and the menu back');
      expect(screen.translations, isFalse, reason: 'the translations stay hidden');
    });
  });

  group('the owner\'s case of 2026-11-26: four frames over Japanese manga, nothing shown', () {
    // The reader of the old pipeline: the translator gave the text back as
    // it was (told "English" for Japanese, the columns glued backwards), and
    // the screen hid a translation equal to the original without a word.
    ScreenReader echo(List<String> reads) => (image, cancel, whole) async {
      const text = 'なのになぜ三流大の推薦なんかを狙う？';
      reads.add(text);
      final translation = cleanScreenTranslation(text, text);
      return ScreenReading(
        [TextBlock(xyxy: const BBox(5, 5, 150, 90), text: text, translation: translation)],
        found: 3,
        unchanged: sameAsSource(text, text) ? 1 : 0,
      );
    };

    test('several frames: every frame read, none shown — each says "translated as itself"', () async {
      final screen = _FakeScreen();
      final reads = <String>[];
      final s = ScreenSession(
        native: screen,
        reader: echo(reads),
        painter: _paint,
        settings: const ScreenToolSettings(oneRequest: false),
        onChange: (_) {},
      );
      await s.addFrames(const [
        ScreenFrame(0, 0, 130, 240),
        ScreenFrame(200, 0, 130, 240),
        ScreenFrame(400, 0, 130, 240),
        ScreenFrame(600, 0, 130, 240),
      ]);
      expect(reads, hasLength(4), reason: 'capture, finding and reading went through');
      expect([for (final a in s.state.areas) a.status], everyElement(AreaStatus.empty));
      expect([for (final a in s.state.areas) a.reason], everyElement(EmptyReason.sameText));
      expect(screen.overlays, isEmpty);
      await s.dispose();
    });

    test('watch: the first reading is at once (no waiting for a still picture); a still page is not read again', () {
      fakeAsync((async) {
        final screen = _FakeScreen();
        final reads = <String>[];
        final s = ScreenSession(
          native: screen,
          reader: echo(reads),
          painter: _paint,
          settings: const ScreenToolSettings(watchMs: 200),
          onChange: (_) {},
        );
        unawaited(s.addArea(const ScreenRect(0, 0, 130, 240), watch: true));
        async.flushMicrotasks();
        expect(reads, hasLength(1));
        expect(s.state.areas.single.reason, EmptyReason.sameText);
        async.elapse(const Duration(seconds: 5));
        expect(reads, hasLength(1), reason: 'the picture did not change');
        unawaited(s.dispose());
        async.flushMicrotasks();
      });
    });

    test(
      'the fixes: the language told by the letters, vertical columns from the right, a model reads the frame itself',
      () {
        expect(sourceByLetters('なのになぜ三流大の推薦', 'English'), 'Japanese');
        expect(sourceByLetters('三流大', 'Japanese'), 'Japanese', reason: 'kanji alone are Japanese too');
        expect(sourceByLetters('三流大の推薦', 'Japanese'), 'Japanese');
        expect(sourceByLetters('Where is it?', 'Japanese'), Languages.auto);
        expect(sourceByLetters('Где ключ?', 'English'), 'Russian');
        expect(sourceByLetters('Where is it?', 'English'), 'English');
        expect(sourceByLetters('안녕하세요', 'Japanese'), 'Korean');
        // Three columns of a bubble, found left to right: read right to left.
        TextBlock column(int x, String t) => TextBlock(xyxy: BBox(x, 10, x + 24, 200), text: t);
        final ordered = screenOrder([column(10, 'なんかを狙う？'), column(40, '三流大の推薦'), column(70, 'なのになぜ')]);
        expect([for (final b in ordered) b.text], ['なのになぜ', '三流大の推薦', 'なんかを狙う？']);
        expect(wholeFrameBlock(ordered).single.text, 'なのになぜ 三流大の推薦 なんかを狙う？');
        // Lines of a site stay left to right, top to bottom.
        final lines = screenOrder([
          TextBlock(xyxy: const BBox(10, 40, 300, 60), text: 'second'),
          TextBlock(xyxy: const BBox(10, 10, 300, 30), text: 'first'),
        ]);
        expect([for (final b in lines) b.text], ['first', 'second']);
        final frame = frameBlock(130, 240);
        expect(frame.xyxy.width, greaterThan(120));
        expect(frame.lines, hasLength(1));
      },
    );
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

  test('untranslated text gets no plate; the "(англ.)" of OPUS-MT goes; one CJK character is a word', () {
    expect(cleanScreenTranslation('SAVE', 'Сохранить'), 'Сохранить');
    expect(cleanScreenTranslation('Kanon', 'Kanon'), '');
    expect(cleanScreenTranslation('1', '1 (англ.)'), '');
    expect(cleanScreenTranslation('Bahnschrift rocks', 'Bahnschrift (англ.) рулит'), 'Bahnschrift рулит');
    expect(cleanScreenTranslation('Hi', ''), '');
    expect(cleanScreenTranslation('夢', 'Мечта'), 'Мечта');
    expect(cleanScreenTranslation('I', 'Я'), '', reason: 'one Latin letter: more often a speck');
    expect(sameAsSource('Kanon', 'Kanon (англ.)'), isTrue);
    expect(sameAsSource('夢', 'Мечта'), isFalse);
  });

  test('read and translated at once: "translation only" blocks shown, the rest counted', () {
    final reading = togetherReading([
      TextBlock(xyxy: const BBox(0, 0, 10, 10), text: onlyTranslationText, translation: 'Почему?'),
      TextBlock(xyxy: const BBox(0, 0, 10, 10), text: '夢がない', translation: '夢がない'),
      TextBlock(xyxy: const BBox(0, 0, 10, 10)),
    ], 4);
    expect(reading.found, 4);
    expect(reading.blocks, hasLength(2));
    expect(reading.blocks.first.translation, 'Почему?');
    expect(reading.unchanged, 1);
  });

  test(
    'the screen reads as "Sites and games" (or comics); its translator: as in the program, offline, a connection',
    () {
      final s = AppSettings()..translator = 'openrouter';
      s.plugins['opus_mt'] = {'level': 'medium'};
      // A new profile: as in the editor (the program's content and translator).
      var screen = screenSettings(s);
      expect(s.screenTool.profile, ScreenProfile.editor);
      expect(screen.contentKind, s.contentKind);
      expect(screen.translator, 'openrouter');
      expect(screenTranslatorId(s), 'openrouter');
      // Own settings: "Sites and games" by default, as in the program.
      s.screenTool = const ScreenToolSettings(profile: ScreenProfile.own);
      screen = screenSettings(s);
      expect(screen.contentKind, ContentKind.screens);
      expect(screen.translator, 'openrouter');
      // Offline by name: the program's level (no more "Low" by force) ...
      s.screenTool = const ScreenToolSettings(profile: ScreenProfile.own, translator: 'opus_mt');
      screen = screenSettings(s);
      expect(screen.translator, 'opus_mt');
      expect(screen.plugins['opus_mt'], {'level': 'medium'});
      // ... or the screen's own, which leaves the program's as it is.
      s.screenTool = s.screenTool.withTranslatorValue('opus_mt', 'level', 'high');
      expect(screenSettings(s).plugins['opus_mt'], {'level': 'high'});
      expect(s.translator, 'openrouter', reason: 'the program keeps its own');
      expect(s.plugins['opus_mt'], {'level': 'medium'});
      // A connection of "Own server" by name; comics; the screen's own language.
      s.ownServerNames['42'] = 'LM Studio';
      s.screenTool = const ScreenToolSettings(
        profile: ScreenProfile.own,
        translator: '${ScreenToolSettings.ownServerPrefix}42',
        content: ScreenContent.comics,
        sourceLanguage: 'Japanese',
      );
      screen = screenSettings(s);
      expect(screen.translator, 'openai_compatible');
      expect(screen.ownServerProfile, '42');
      expect(screen.pluginStorageId('openai_compatible'), AppSettings.ownServerStorageId('42'));
      expect(screen.contentKind, ContentKind.comics);
      expect(screen.sourceLanguage, 'Japanese');
      expect(s.sourceLanguage, isNot('Japanese'), reason: 'the program keeps its own');
      // A connection that is gone: the first one.
      s.screenTool = const ScreenToolSettings(
        profile: ScreenProfile.own,
        translator: '${ScreenToolSettings.ownServerPrefix}gone',
      );
      expect(screenSettings(s).ownServerProfile, '');
    },
  );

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
    expect(back.showInShots, isTrue);
    expect(ScreenToolSettings.fromJson({}).showInShots, isTrue);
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
      ScreenToolSettings.fromJson(const ScreenToolSettings(translator: 'opus_mt', showInShots: false).toJson())
          .showInShots,
      isFalse,
    );
  });

  test('the look, the window, watching and the keys of 2026-11-26 are saved; old settings get the defaults', () {
    const t = ScreenToolSettings(
      plateColour: 0xFF1A237E,
      textColour: 0xFFFFEB3B,
      plateOpacity: 0.6,
      textCase: ScreenTextCase.upper,
      fontScale: 1.4,
      fontSize: 22,
      minFont: 14,
      alignLeft: true,
      display: ScreenDisplay.window,
      windowRect: ScreenFrame(100, 200, 400, 150),
      windowOriginal: true,
      frameButtons: false,
      tapToClose: false,
      escToClose: false,
      highlight: false,
      watchMode: ScreenWatchMode.manual,
      watchMs: 10000,
      oneRequest: false,
      sourceLanguage: Languages.auto,
      keys: {'once': 'Ctrl+Shift+F1', 'again': ''},
      content: ScreenContent.comics,
    );
    final back = ScreenToolSettings.fromJson(t.toJson());
    expect(back.plateColour, 0xFF1A237E);
    expect(back.textColour, 0xFFFFEB3B);
    expect(back.plateOpacity, 0.6);
    expect(back.textCase, ScreenTextCase.upper);
    expect(back.fontScale, 1.4);
    expect(back.fontSize, 22);
    expect(back.minFont, 14);
    expect(back.alignLeft, isTrue);
    expect(back.display, ScreenDisplay.window);
    expect(back.windowRect?.w, 400);
    expect(back.windowOriginal, isTrue);
    expect(back.frameButtons, isFalse);
    expect(back.tapToClose, isFalse);
    expect(back.escToClose, isFalse);
    expect(back.highlight, isFalse);
    expect(back.watchMode, ScreenWatchMode.manual);
    expect(back.watchMs, 10000, reason: 'any interval up to a minute');
    expect(back.oneRequest, isFalse);
    expect(back.sourceLanguage, Languages.auto);
    expect(back.keyOf(ScreenKeyAction.once), 'Ctrl+Shift+F1');
    expect(back.keyOf(ScreenKeyAction.again), '', reason: 'no key');
    expect(back.keyOf(ScreenKeyAction.watch), 'Alt+W', reason: 'the default');
    expect(back.content, ScreenContent.comics);
    // Settings of before: the defaults (a dark plate, letters as translated, buttons, Esc, outlines, one request).
    final old = ScreenToolSettings.fromJson({'look': 'plate', 'watch_ms': 500});
    expect(old.plateColour, ScreenToolSettings.darkPlate);
    expect(old.textCase, ScreenTextCase.asIs);
    // Quick plates (idea 14): dark and light at first, the user's kept; words broken with '-' at first.
    expect((old.quickPlate1, old.quickText1), (ScreenToolSettings.darkPlate, ScreenToolSettings.lightText));
    expect((old.quickPlate2, old.quickText2), (ScreenToolSettings.lightPlate, ScreenToolSettings.darkText));
    expect((old.hyphenate, old.hyphenMark), (true, '-'));
    final mine = ScreenToolSettings.fromJson(
      old.copyWith(quickPlate2: 0xFFFFEB3B, quickText2: 0xFF000000, hyphenate: false, hyphenMark: '=').toJson(),
    );
    expect((mine.quickPlate2, mine.quickText2, mine.hyphenate, mine.hyphenMark), (0xFFFFEB3B, 0xFF000000, false, '='));
    expect((mine.quickPlate1, mine.quickText1), (ScreenToolSettings.darkPlate, ScreenToolSettings.lightText));
    expect(old.frameButtons && old.tapToClose && old.escToClose && old.highlight && old.oneRequest, isTrue);
    expect(old.display, ScreenDisplay.over);
    expect(old.content, ScreenContent.screens);
    // Out of range: back within.
    final wild = ScreenToolSettings.fromJson({'watch_ms': 1, 'font_scale': 99, 'plate_opacity': 0, 'min_font': 1});
    expect(wild.watchMs, ScreenToolSettings.fastestWatch);
    expect(wild.fontScale, ScreenToolSettings.maxScale);
    expect(wild.plateOpacity, 0.3);
    expect(wild.minFont, ScreenToolSettings.smallestFont);
  });

  test(
    'keys: combinations become Windows hot keys; a key alone is refused; one action loses a key given to another',
    () {
      expect(screenHotKey(1, 'Alt+Q'), const ScreenHotKey(1, 0x1, 0x51));
      expect(screenHotKey(2, 'Ctrl+Shift+F5'), const ScreenHotKey(2, 0x6, 0x74));
      expect(screenHotKey(3, 'F9'), const ScreenHotKey(3, 0, 0x78));
      expect(screenHotKey(4, 'Q'), isNull, reason: 'it would take the letter from every program');
      expect(screenHotKey(5, ''), isNull);
      expect(screenKeyProblem(const KeyCombo(LogicalKeyboardKey.keyQ)), ScreenKeyProblem.needsModifier);
      expect(screenKeyProblem(const KeyCombo(LogicalKeyboardKey.escape)), ScreenKeyProblem.reserved);
      expect(screenKeyProblem(const KeyCombo(LogicalKeyboardKey.keyQ, alt: true)), isNull);
      final keys = screenHotKeys(const ScreenToolSettings());
      expect(
        [for (final k in keys) k.id],
        [1, 2, 3, 4, 5],
        reason: 'the defaults; whole screen and original have none',
      );
      expect(screenHotKeys(const ScreenToolSettings(hotKeys: false)), isEmpty);
      // Alt+Q given to "whole screen": "once" loses it.
      final moved = withScreenKey(
        const ScreenToolSettings(),
        ScreenKeyAction.whole,
        const KeyCombo(LogicalKeyboardKey.keyQ, alt: true),
      );
      expect(moved.keyOf(ScreenKeyAction.whole), 'Alt+Q');
      expect(moved.keyOf(ScreenKeyAction.once), '');
      // Back to the default: nothing stored.
      final back = withScreenKey(moved, ScreenKeyAction.whole, null);
      expect(back.keyOf(ScreenKeyAction.whole), '');
      expect(
        withScreenKey(
          const ScreenToolSettings(),
          ScreenKeyAction.once,
          const KeyCombo(LogicalKeyboardKey.keyQ, alt: true),
        ).keys,
        isEmpty,
      );
    },
  );

  test('the window of a translation: where it opens, its parts, its texts', () {
    const screen = ScreenFrame(0, 0, 1920, 1040);
    // Beside the frame, to its right.
    final beside = windowPlace(const ScreenFrame(100, 100, 300, 200), screen, 1);
    expect(beside.x, greaterThanOrEqualTo(400));
    // Where the last one was put; the next ones a little lower.
    const last = ScreenFrame(1000, 500, 500, 200);
    expect(windowPlace(const ScreenFrame(100, 100, 300, 200), screen, 1, last: last).x, 1000);
    expect(windowPlace(const ScreenFrame(100, 100, 300, 200), screen, 1, last: last, index: 1).y, greaterThan(500));
    // At the right edge: to the left of the frame, never off the screen.
    final left = windowPlace(const ScreenFrame(1700, 100, 200, 200), screen, 1);
    expect(left.x + left.w, lessThanOrEqualTo(1700));
    expect(windowPartAt(5, 5, 300, 120, 1), WindowPart.bar);
    expect(windowPartAt(290, 5, 300, 120, 1), WindowPart.close);
    expect(windowPartAt(265, 5, 300, 120, 1), WindowPart.copy);
    expect(windowPartAt(295, 115, 300, 120, 1), WindowPart.grip);
    expect(windowPartAt(100, 60, 300, 120, 1), WindowPart.body);
    final (translation, original) = windowTexts([
      TextBlock(xyxy: const BBox(0, 0, 1, 1), text: 'Hi', translation: 'ПРИВЕТ'),
      TextBlock(xyxy: const BBox(0, 0, 1, 1), text: onlyTranslationText, translation: 'Ты где?'),
    ], ScreenTextCase.normal);
    expect(translation, 'Привет\nТы где?');
    expect(original, 'Hi');
  });

  test('the outline of a frame being read goes around it, inside the monitor', () {
    final (x, y, w, h, inset) = readingOutlineRect(
      100,
      100,
      200,
      50,
      screenX: 0,
      screenY: 0,
      screenW: 1920,
      screenH: 1080,
      border: 3,
    );
    expect((x, y, w, h, inset), (97, 97, 206, 56, 3));
    // The whole monitor: along its edges.
    expect(readingOutlineRect(0, 0, 1920, 1080, screenX: 0, screenY: 0, screenW: 1920, screenH: 1080, border: 3), (
      0,
      0,
      1920,
      1080,
      0,
    ));
  });

  group('controller', () {
    late _FakeScreen screen;
    late _FakeHost host;
    late ScreenController c;

    Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 30));

    Future<void> waitFor(bool Function() ready, {Duration timeout = const Duration(seconds: 3)}) async {
      final timer = Stopwatch()..start();
      while (!ready() && timer.elapsed < timeout) {
        await settle();
      }
    }

    Future<void> click(int id, double x, double y) async {
      screen.widgets.add(WidgetEvent(id, 'down', x.round(), y.round()));
      screen.widgets.add(WidgetEvent(id, 'up', x.round(), y.round()));
      await settle();
    }

    Future<void> tap(String item) async {
      final r = c.menuLayout.byId(item)!.rect;
      await click(menuOverlayId, r.center.dx, r.center.dy);
    }

    // The screen's own settings: the menu switches its way and translator
    // ("as in the editor" has tests of its own).
    Future<void> start({
      ScreenToolSettings tool = const ScreenToolSettings(watchMs: 200, profile: ScreenProfile.own),
    }) async {
      screen = _FakeScreen();
      host = _FakeHost(screen)..tool = tool;
      c = ScreenController(screen, host);
      await c.start();
      await settle();
    }

    testWidgets('Android: capturing the screen stopped from the notification turns the Translator off', (tester) async {
      await tester.runAsync(() async {
        await start();
        expect(host.off, isFalse);
        screen.hotKeys$.add(captureStoppedKey);
        await settle();
        expect(host.off, isTrue);
        await c.dispose();
      });
    });

    testWidgets('show in screenshots updates existing overlays and is reapplied on restart', (tester) async {
      await tester.runAsync(() async {
        await start();
        expect(screen.excluded, isFalse);

        final before = host.tool;
        final hidden = before.copyWith(showInShots: false);
        host.tool = hidden;
        await c.settingsChanged(before, hidden);
        expect(screen.excluded, isTrue);

        await c.dispose();
        // The native state can outlive the Dart controller.
        screen.excluded = false;
        c = ScreenController(screen, host);
        await c.start();
        expect(screen.excluded, isTrue);
        await c.dispose();
      });
    });

    testWidgets('the ball: a click opens the menu, a press outside or Esc closes it; the program window untouched', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start();
        expect(screen.active, isTrue);
        expect(screen.interactive, contains(ballOverlayId));
        await click(ballOverlayId, 20, 20);
        await waitFor(
          () => screen.overlays.containsKey(menuOverlayId) && screen.outside == menuOverlayId && screen.escape,
        );
        expect(c.menuOpen, isTrue);
        expect(screen.overlays, contains(menuOverlayId));
        expect(screen.outside, menuOverlayId);
        expect(screen.escape, isTrue);
        // Beside the ball (at the right edge: to its left), inside the work area.
        final menu = screen.overlays[menuOverlayId]!;
        expect(menu.right, lessThanOrEqualTo(screen.overlays[ballOverlayId]!.x));
        expect(menu.bottom, lessThanOrEqualTo(1040));

        screen.widgets.add(const WidgetEvent(menuOverlayId, 'outside', 0, 0));
        await waitFor(() => screen.shown[menuOverlayId] == false && screen.outside == null && !screen.escape);
        expect(c.menuOpen, isFalse);
        expect(screen.shown[menuOverlayId], isFalse);
        expect(screen.outside, isNull);
        expect(screen.escape, isFalse, reason: 'Esc goes back to the game');

        await c.openMenu();
        screen.hotKeys$.add(escapeKey);
        await waitFor(() => !c.menuOpen);
        expect(c.menuOpen, isFalse);
        expect(screen.calls.where((x) => x.startsWith('program')), isEmpty);
        await c.dispose();
        expect(screen.active, isFalse);
        expect(screen.overlays, isEmpty);
        expect(screen.keys, isEmpty, reason: 'the keys let go');
      });
    });

    testWidgets('the keys of the settings are registered; refused ones are told; a key works', (tester) async {
      await tester.runAsync(() async {
        screen = _FakeScreen()..refuse = [2];
        host = _FakeHost(screen)..tool = const ScreenToolSettings(keys: {'whole': 'Ctrl+Alt+S'});
        c = ScreenController(screen, host);
        await c.start();
        await settle();
        expect(screen.keys.map((k) => k.id), containsAll([1, 2, 6]));
        expect(host.refused, [ScreenKeyAction.watch]);
        screen.hotKeys$.add(ScreenKeyAction.whole.hotKey);
        await settle();
        expect(c.state.areas.single.rect, const ScreenRect(0, 0, 1920, 1080));
        // Changed in the settings: registered again.
        final before = host.tool;
        host.tool = before.copyWith(hotKeys: false);
        await c.settingsChanged(before, host.tool);
        expect(screen.keys, isEmpty);
        await c.dispose();
      });
    });

    testWidgets('a double click on the ball translates the whole screen, outlined while it is read', (tester) async {
      await tester.runAsync(() async {
        await start(tool: const ScreenToolSettings(profile: ScreenProfile.own, whole: true));
        final gate = Completer<void>();
        host.read = (image, cancel, whole) async {
          await gate.future;
          return ScreenReading([TextBlock(xyxy: const BBox(5, 5, 50, 30), text: 'Hi', translation: 'Привет')]);
        };
        for (var i = 0; i < 2; i++) {
          screen.widgets.add(const WidgetEvent(ballOverlayId, 'down', 20, 20));
          screen.widgets.add(const WidgetEvent(ballOverlayId, 'up', 20, 20));
        }
        await waitFor(() {
          final area = c.state.areas.singleOrNull;
          return area != null && screen.overlays.containsKey(readingOverlayBase + area.id);
        });
        expect(c.menuOpen, isFalse);
        final id = c.state.areas.single.id;
        expect(c.state.areas.single.rect, const ScreenRect(0, 0, 1920, 1080));
        expect(c.state.areas.single.whole, isTrue);
        expect(screen.overlays, contains(readingOverlayBase + id), reason: 'what goes to reading is shown');
        gate.complete();
        await waitFor(() => !screen.overlays.containsKey(readingOverlayBase + id));
        expect(screen.overlays, isNot(contains(readingOverlayBase + id)));
        await c.dispose();
      });
    });

    testWidgets('the whole screen stands for an area of the user\'s: drawn with ✎ in the menu, read, reset', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start();
        await c.openMenu();
        await tap('wholeArea');
        await waitFor(() => c.choosing);
        expect(screen.calls, contains('chooser multi=false'), reason: 'one area');
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(0, 60, 1920, 960)]));
        await waitFor(() => !c.choosing);
        expect(c.state.areas, isEmpty, reason: 'kept, not read');
        final share = host.tool.wholeAreaFor(1920, 1080)!;
        expect(share.x, 0);
        expect(share.y, closeTo(60 / 1080, 1e-9));
        expect(share.h, closeTo(960 / 1080, 1e-9));
        expect(host.tool.wholeAreaFor(1080, 1920), isNull, reason: 'upright apart');
        // "The whole screen" now reads that area.
        await c.translateWholeScreen();
        await settle();
        expect(c.state.areas.single.rect, const ScreenRect(0, 60, 1920, 960));
        // Reset in the menu: the whole screen again.
        await c.openMenu();
        await tap('wholeAreaReset');
        expect(host.tool.wholeAreas, isEmpty);
        await c.dispose();
      });
    });

    testWidgets('menu, Area: the chooser opens, the frame drawn is read; its buttons work', (tester) async {
      await tester.runAsync(() async {
        await start();
        await c.openMenu();
        await tap('once');
        await waitFor(() => c.choosing && screen.calls.contains('chooser multi=false'));
        expect(c.menuOpen, isFalse);
        expect(c.choosing, isTrue);
        expect(screen.calls, contains('chooser multi=false'));
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 200, 80)]));
        await waitFor(() {
          final area = c.state.areas.singleOrNull;
          return area != null && screen.interactive.contains(chipOverlayBase + area.id);
        });
        expect(c.choosing, isFalse);
        final area = c.state.areas.single;
        expect(area.rect, const ScreenRect(100, 100, 200, 80));
        expect(area.watch, isFalse);
        // Its buttons over the frame: move, eye, again, remove.
        final chip = chipOverlayBase + area.id;
        expect(screen.interactive, contains(chip));
        expect(screen.overlays[chip]!.w, (chipWidth).round());
        var reads = 0;
        host.read = (image, cancel, whole) async {
          reads++;
          return ScreenReading([
            TextBlock(xyxy: const BBox(5, 5, 50, 30), text: 'Hi$reads', translation: 'Привет$reads'),
          ]);
        };
        // ⟳: read again.
        await click(chip, chipCellWidth * 3.5, 10);
        await waitFor(() => reads == 1 && c.state.areas.single.status == AreaStatus.shown);
        expect(reads, 1);
        // The eye: the translation hidden.
        await click(chip, chipCellWidth * 2.5, 10);
        await waitFor(() => screen.shown[area.id] == false);
        expect(screen.shown[area.id], isFalse);
        // ✥: keep the source region visible while dragging. Read the new position after release.
        final at = screen.overlays[chip]!;
        screen.dragTo = ScreenRect(at.x + 30, at.y + 20, at.w, at.h);
        final drag = screen.dragFinished = Completer<void>();
        screen.widgets.add(WidgetEvent(chip, 'down', (chipCellWidth * 0.5).round(), 10));
        await waitFor(() => screen.outlinedDuringDrag != null);
        expect(screen.outlinedDuringDrag, area.rect);
        expect(c.state.areas.single.rect, area.rect);
        expect(reads, 1);
        drag.complete();
        await waitFor(() => reads == 2 && c.state.areas.single.status == AreaStatus.shown);
        expect(screen.outlinedDuringDrag, isNull);
        expect(c.state.areas.single.rect, const ScreenRect(130, 120, 200, 80));
        expect(reads, 2);
        // ×: removed.
        await click(chip, chipCellWidth * 4.5, 10);
        await waitFor(() => c.state.areas.isEmpty);
        expect(c.state.areas, isEmpty);
        await c.dispose();
      });
    });

    testWidgets('a click on a one-time translation takes it away; Esc takes the rest', (tester) async {
      await tester.runAsync(() async {
        await start();
        await c.choose(watch: false, multi: true);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(10, 10, 100, 40), ScreenRect(300, 300, 120, 50)]));
        await waitFor(() {
          final first = c.state.areas.firstOrNull;
          return first != null && screen.interactive.contains(first.id) && screen.escape;
        });
        expect(c.state.areas, hasLength(2));
        final first = c.state.areas.first.id;
        expect(screen.interactive, contains(first), reason: 'the translation takes clicks');
        expect(screen.escape, isTrue, reason: 'one-time translations on the screen');
        await click(first, 20, 10);
        await waitFor(() => c.state.areas.length == 1);
        expect(c.state.areas, hasLength(1));
        screen.hotKeys$.add(escapeKey);
        await waitFor(() => c.state.areas.isEmpty && !screen.escape);
        expect(c.state.areas, isEmpty);
        expect(screen.escape, isFalse);
        await c.dispose();
      });
    });

    testWidgets('nothing to show: a notice over the frame says why, and the menu too', (tester) async {
      await tester.runAsync(() async {
        await start();
        host.read = (image, cancel, whole) async => const ScreenReading([], found: 0);
        await c.choose(watch: false);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 200)]));
        await waitFor(() {
          final area = c.state.areas.singleOrNull;
          return area != null && screen.overlays.containsKey(noticeOverlayBase + area.id);
        });
        final id = c.state.areas.single.id;
        expect(c.state.areas.single.reason, EmptyReason.noText);
        expect(screen.overlays, contains(noticeOverlayBase + id));
        await c.openMenu();
        // The menu tells it short; "Details" opens where the rest is.
        final status = c.menuLayout.items.firstWhere((i) => i.kind == PanelKind.text).label;
        expect(status, contains(host.l.screenEmptyShortNoText));
        expect(c.menuLayout.byId('details'), isNotNull);
        await tap('details');
        expect(host.pages, [ScreenSettingsPage.history]);
        expect(c.menuOpen, isFalse);
        await c.dispose();
      });
    });

    // The owner, 2026-12-09: the key's balance from the ball's menu; a
    // setting hides the button.
    testWidgets('"Key details" on the menu: the answer stays in its row; hidden when the setting is off', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start();
        host.hasKeyStatus = true;
        host.spendLine = 'За сеанс: запросов 2 · токенов 1 350';
        await c.openMenu();
        expect(c.menuLayout.byId('key')?.label, host.l.screenKeyStatus);
        expect(c.menuLayout.items.any((i) => i.label == host.spendLine), isTrue, reason: 'the spend near the menu');
        await tap('key');
        await waitFor(() => c.menuLayout.byId('key')?.label == 'Balance: 99.79 CNY');
        expect(c.menuOpen, isTrue, reason: 'it does not close the menu');
        host.hasKeyStatus = false;
        c.menuChanged();
        await waitFor(() => c.menuLayout.byId('key') == null);
        await c.dispose();
      });
    });

    testWidgets('one frame: the bar with Cancel over the chooser; Cancel or a chosen frame closes it', (tester) async {
      await tester.runAsync(() async {
        await start();
        await c.choose(watch: false);
        expect(screen.chooserOpen, isTrue);
        expect(screen.overlays, contains(barOverlayId));
        final cancel = c.barLayout!.byId('bar:cancel')!.rect;
        await click(barOverlayId, cancel.center.dx, cancel.center.dy);
        await waitFor(() => !screen.chooserOpen);
        expect(screen.overlays, isNot(contains(barOverlayId)));
        expect(c.state.areas, isEmpty);
        // A frame chosen: the chooser goes whoever ended it (the native one
        // too, never left over the screen).
        await c.choose(watch: false);
        expect(screen.chooserOpen, isTrue);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 200)]));
        await waitFor(() => !screen.chooserOpen && c.state.areas.isNotEmpty);
        expect(screen.overlays, isNot(contains(barOverlayId)));
        await c.dispose();
      });
    });

    testWidgets('a phone: the bar fits the screen, below the status bar; the hint speaks of a finger', (tester) async {
      await tester.runAsync(() async {
        touchScreen = true;
        addTearDown(() => touchScreen = false);
        await start();
        screen.monitorInfo = const MonitorInfo(ScreenRect(0, 0, 1080, 2400), ScreenRect(0, 100, 1080, 2200), 264);
        for (final multi in [false, true]) {
          await c.choose(watch: false, multi: multi);
          final bar = screen.overlays[barOverlayId]!;
          expect(bar.x, greaterThanOrEqualTo(0), reason: 'multi=$multi');
          expect(bar.right, lessThanOrEqualTo(1080), reason: 'multi=$multi');
          expect(bar.y, greaterThanOrEqualTo(100), reason: 'multi=$multi');
          final text = c.barLayout!.items.firstWhere((i) => i.kind == PanelKind.text).label;
          expect(text, contains(multi ? host.l.screenMultiHintTouch : host.l.screenChooseHintTouch));
          final cancel = c.barLayout!.byId('bar:cancel')!.rect;
          await click(barOverlayId, cancel.center.dx * 2.75, cancel.center.dy * 2.75);
          await waitFor(() => !screen.chooserOpen);
        }
        await c.dispose();
      });
    });

    testWidgets('"swipe up": a press held hides the translation while held, a swipe up takes it away', (tester) async {
      await tester.runAsync(() async {
        await start(tool: const ScreenToolSettings(watchMs: 200, profile: ScreenProfile.own, swipeToClose: true));
        await c.choose(watch: false);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 200)]));
        await waitFor(() {
          final a = c.state.areas.singleOrNull;
          return a != null && screen.overlays.containsKey(a.id) && screen.interactive.contains(a.id);
        });
        final id = c.state.areas.single.id;
        // Hidden: alpha 1 everywhere (not seen, still taking the press).
        bool faint() {
          final p = screen.pictures[id]!;
          return p.length > 3 && p[3] == 1 && p.every((b) => b <= 1);
        }

        expect(faint(), isFalse);
        // Held: hidden (the window stays, nearly see-through), back when let go.
        screen.widgets.add(WidgetEvent(id, 'down', 50, 50));
        await waitFor(faint);
        expect(screen.overlays, contains(id));
        screen.widgets.add(WidgetEvent(id, 'up', 50, 50));
        await waitFor(() => !faint());
        expect(c.state.areas, hasLength(1), reason: 'held, not taken away');
        // A tap does nothing in this way; a swipe up takes it away.
        await click(id, 60, 60);
        expect(c.state.areas, hasLength(1));
        screen.widgets
          ..add(WidgetEvent(id, 'down', 60, 150))
          ..add(WidgetEvent(id, 'move', 62, 90))
          ..add(WidgetEvent(id, 'up', 62, 40));
        await waitFor(() => c.state.areas.isEmpty);
        await c.dispose();
      });
    });

    testWidgets('"anywhere on the screen": a press held anywhere hides every translation, a swipe up takes them all', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start(
          tool: const ScreenToolSettings(
            watchMs: 200,
            profile: ScreenProfile.own,
            swipeToClose: true,
            wholeScreenTouch: true,
          ),
        );
        await c.choose(watch: false, multi: true);
        screen.chooser.add(
          const ChooserEvent('done', [ScreenRect(100, 100, 300, 200), ScreenRect(500, 500, 300, 200)]),
        );
        await waitFor(() => c.state.areas.length == 2 && c.state.areas.every((a) => screen.overlays.containsKey(a.id)));
        await waitFor(() => screen.overlays.containsKey(catcherOverlayId));
        // The catcher takes the presses, the translations too (so Android draws
        // them as opaque as set, not at 80 % as a window that lets touches by).
        expect(screen.interactive, contains(catcherOverlayId));
        for (final a in c.state.areas) {
          expect(screen.interactive, contains(a.id));
        }
        bool faint(int id) {
          final p = screen.pictures[id]!;
          return p.length > 3 && p[3] == 1 && p.every((b) => b <= 1);
        }

        final ids = [for (final a in c.state.areas) a.id];
        // Held anywhere (over neither translation): both hidden, back when let go.
        screen.widgets.add(const WidgetEvent(catcherOverlayId, 'down', 900, 50));
        await waitFor(() => ids.every(faint));
        screen.widgets.add(const WidgetEvent(catcherOverlayId, 'up', 900, 50));
        await waitFor(() => !ids.any(faint));
        expect(c.state.areas, hasLength(2));
        // A press held on one translation is one anywhere: both hidden.
        screen.widgets.add(WidgetEvent(ids.first, 'down', 20, 20));
        await waitFor(() => ids.every(faint));
        screen.widgets.add(WidgetEvent(ids.first, 'up', 20, 20));
        await waitFor(() => !ids.any(faint));
        // A swipe up anywhere: all of them go, the catcher too (the app gets its touches).
        screen.widgets
          ..add(const WidgetEvent(catcherOverlayId, 'down', 900, 900))
          ..add(const WidgetEvent(catcherOverlayId, 'move', 902, 800))
          ..add(const WidgetEvent(catcherOverlayId, 'up', 902, 700));
        await waitFor(() => c.state.areas.isEmpty);
        await waitFor(() => !screen.overlays.containsKey(catcherOverlayId));
        await c.dispose();
      });
    });

    testWidgets('Codex: let go while the first frame is still being hidden: none stays hidden', (tester) async {
      await tester.runAsync(() async {
        await start(
          tool: const ScreenToolSettings(
            watchMs: 200,
            profile: ScreenProfile.own,
            swipeToClose: true,
            wholeScreenTouch: true,
          ),
        );
        await c.choose(watch: false, multi: true);
        screen.chooser.add(
          const ChooserEvent('done', [ScreenRect(100, 100, 300, 200), ScreenRect(500, 500, 300, 200)]),
        );
        await waitFor(() => c.state.areas.length == 2 && c.state.areas.every((a) => screen.overlays.containsKey(a.id)));
        await waitFor(() => screen.overlays.containsKey(catcherOverlayId));
        final ids = [for (final a in c.state.areas) a.id];
        bool faint(int id) {
          final p = screen.pictures[id]!;
          return p.length > 3 && p[3] == 1 && p.every((b) => b <= 1);
        }

        // The first frame's hiding is slow; the finger lets go meanwhile.
        final slow = Completer<void>();
        screen.faintGate = slow.future;
        screen.widgets.add(const WidgetEvent(catcherOverlayId, 'down', 900, 50));
        await Future<void>.delayed(platePeekAfter + const Duration(milliseconds: 100));
        screen.widgets.add(const WidgetEvent(catcherOverlayId, 'up', 900, 50));
        await Future<void>.delayed(const Duration(milliseconds: 100));
        slow.complete();
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(ids.where(faint), isEmpty, reason: 'every translation back');
        await c.dispose();
      });
    });

    testWidgets('Codex: two holds in a row with a late answer: the older never shows a frame during the newer', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start(
          tool: const ScreenToolSettings(
            watchMs: 200,
            profile: ScreenProfile.own,
            swipeToClose: true,
            wholeScreenTouch: true,
          ),
        );
        await c.choose(watch: false, multi: true);
        screen.chooser.add(
          const ChooserEvent('done', [ScreenRect(100, 100, 300, 200), ScreenRect(500, 500, 300, 200)]),
        );
        await waitFor(() => c.state.areas.length == 2 && c.state.areas.every((a) => screen.overlays.containsKey(a.id)));
        await waitFor(() => screen.overlays.containsKey(catcherOverlayId));
        final ids = [for (final a in c.state.areas) a.id];
        bool faint(int id) {
          final p = screen.pictures[id]!;
          return p.length > 3 && p[3] == 1 && p.every((b) => b <= 1);
        }

        final slow = Completer<void>();
        screen.faintGate = slow.future;
        const wait = Duration(milliseconds: 100);
        screen.widgets.add(const WidgetEvent(catcherOverlayId, 'down', 900, 50));
        await Future<void>.delayed(platePeekAfter + wait);
        screen.widgets.add(const WidgetEvent(catcherOverlayId, 'up', 900, 50));
        await Future<void>.delayed(wait);
        // A new hold while the first answer is still late.
        screen.widgets.add(const WidgetEvent(catcherOverlayId, 'down', 900, 60));
        await Future<void>.delayed(platePeekAfter + wait);
        slow.complete();
        await waitFor(() => ids.every(faint));
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(ids.where(faint), unorderedEquals(ids), reason: 'the second hold still holds');
        screen.widgets.add(const WidgetEvent(catcherOverlayId, 'up', 900, 60));
        await waitFor(() => !ids.any(faint));
        await c.dispose();
      });
    });

    testWidgets('Codex: no catcher once nothing is seen: a watched frame swiped away, "Original", a window display', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start(
          tool: const ScreenToolSettings(
            watchMs: 60000,
            profile: ScreenProfile.own,
            swipeToClose: true,
            wholeScreenTouch: true,
          ),
        );
        await c.choose(watch: true);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 200)]));
        await waitFor(() => c.state.areas.singleOrNull?.status == AreaStatus.shown);
        await waitFor(() => screen.overlays.containsKey(catcherOverlayId));
        // The one watched frame swiped away: hidden until its text changes, the game free.
        screen.widgets
          ..add(const WidgetEvent(catcherOverlayId, 'down', 900, 900))
          ..add(const WidgetEvent(catcherOverlayId, 'move', 902, 800))
          ..add(const WidgetEvent(catcherOverlayId, 'up', 902, 700));
        await waitFor(() => !screen.overlays.containsKey(catcherOverlayId));
        expect(c.state.areas, hasLength(1), reason: 'watched: hidden, not removed');
        await c.dispose();
      });
    });

    testWidgets('Codex: "anywhere on the screen" does nothing with the translations in windows of their own', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start(
          tool: const ScreenToolSettings(
            watchMs: 200,
            profile: ScreenProfile.own,
            swipeToClose: true,
            wholeScreenTouch: true,
            display: ScreenDisplay.window,
          ),
        );
        await c.choose(watch: false);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 200)]));
        await waitFor(() => c.state.areas.singleOrNull?.status == AreaStatus.shown);
        await Future<void>.delayed(const Duration(milliseconds: 300));
        expect(screen.overlays.containsKey(catcherOverlayId), isFalse);
        await c.dispose();
      });
    });

    testWidgets('a phone turned: the ball is put by the new size, one-time translations go, a drag reads it anew', (
      tester,
    ) async {
      await tester.runAsync(() async {
        const upright = MonitorInfo(ScreenRect(0, 0, 1080, 2400), ScreenRect(0, 100, 1080, 2200), 264);
        const side = MonitorInfo(ScreenRect(0, 0, 2400, 1080), ScreenRect(0, 0, 2280, 1080), 264);
        screen = _FakeScreen()..monitorInfo = side;
        host = _FakeHost(screen)..tool = const ScreenToolSettings(watchMs: 200, profile: ScreenProfile.own, ballY: 0.9);
        c = ScreenController(screen, host);
        await c.start();
        await settle();
        await c.choose(watch: false);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 200)]));
        await waitFor(() => c.state.areas.isNotEmpty);
        // Turned upright: the ball low on the tall screen, the translation gone.
        screen.monitorInfo = upright;
        screen.hotKeys$.add(screenChangedKey);
        await waitFor(() => c.state.areas.isEmpty && screen.overlays[ballOverlayId]!.y > 1200);
        final ball = screen.overlays[ballOverlayId]!;
        expect(ball.right, lessThanOrEqualTo(1080));
        expect(ball.bottom, lessThanOrEqualTo(2300));
        // Turned on its side and back without a word: a drag reads the screen as it is.
        screen.monitorInfo = side;
        screen.hotKeys$.add(screenChangedKey);
        await settle();
        screen.monitorInfo = upright;
        screen.dragTo = const ScreenRect(20, 2000, 154, 154);
        screen.widgets
          ..add(const WidgetEvent(ballOverlayId, 'down', 20, 20))
          ..add(const WidgetEvent(ballOverlayId, 'move', 120, 120));
        await waitFor(() => host.tool.ballY > 0.8 && !host.tool.ballRight);
        expect(screen.overlays[ballOverlayId]!.y, greaterThan(1800));
        await c.dispose();
      });
    });

    testWidgets('only the system bars came or went (a game full screen): the translations stay, the ball follows', (
      tester,
    ) async {
      await tester.runAsync(() async {
        const bars = MonitorInfo(ScreenRect(0, 0, 2400, 1080), ScreenRect(94, 94, 2176, 986), 264);
        const full = MonitorInfo(ScreenRect(0, 0, 2400, 1080), ScreenRect(0, 0, 2400, 1080), 264);
        screen = _FakeScreen()..monitorInfo = bars;
        host = _FakeHost(screen)..tool = const ScreenToolSettings(watchMs: 200, profile: ScreenProfile.own);
        c = ScreenController(screen, host);
        await c.start();
        await settle();
        await c.choose(watch: false);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 200)]));
        await waitFor(() => c.state.areas.isNotEmpty);
        screen.monitorInfo = full;
        screen.hotKeys$.add(screenChangedKey);
        await waitFor(() => screen.overlays[ballOverlayId]!.right > 2300);
        expect(c.state.areas, isNotEmpty, reason: 'the same screen: the translation stays');
        await c.dispose();
      });
    });

    testWidgets('turned by 180° (the same size, another rotation): the one-time translations go', (tester) async {
      await tester.runAsync(() async {
        const left = MonitorInfo(
          ScreenRect(0, 0, 2400, 1080),
          ScreenRect(0, 0, 2400, 1080),
          264,
          debug: {'rotation': 1},
        );
        const right = MonitorInfo(
          ScreenRect(0, 0, 2400, 1080),
          ScreenRect(0, 0, 2400, 1080),
          264,
          debug: {'rotation': 3},
        );
        screen = _FakeScreen()..monitorInfo = left;
        host = _FakeHost(screen)..tool = const ScreenToolSettings(watchMs: 200, profile: ScreenProfile.own);
        c = ScreenController(screen, host);
        await c.start();
        await settle();
        await c.choose(watch: false);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 200)]));
        await waitFor(() => c.state.areas.isNotEmpty);
        screen.monitorInfo = right;
        screen.hotKeys$.add(screenChangedKey);
        await waitFor(() => c.state.areas.isEmpty);
        await c.dispose();
      });
    });

    testWidgets('a phone turned without a word: looked at now and then, the ball is put by the new size', (
      tester,
    ) async {
      await tester.runAsync(() async {
        touchScreen = true;
        addTearDown(() => touchScreen = false);
        screen = _FakeScreen()
          ..monitorInfo = const MonitorInfo(ScreenRect(0, 0, 1080, 2400), ScreenRect(0, 100, 1080, 2200), 264);
        host = _FakeHost(screen)..tool = const ScreenToolSettings(watchMs: 200, profile: ScreenProfile.own, ballY: 0.9);
        c = ScreenController(screen, host);
        await c.start();
        await settle();
        expect(screen.overlays[ballOverlayId]!.y, greaterThan(1500));
        screen.monitorInfo = const MonitorInfo(ScreenRect(0, 0, 2400, 1080), ScreenRect(0, 0, 2280, 1080), 264);
        await waitFor(() => screen.overlays[ballOverlayId]!.bottom <= 1080, timeout: const Duration(seconds: 5));
        expect(screen.overlays[ballOverlayId]!.right, lessThanOrEqualTo(2280));
        await c.dispose();
      });
    });

    testWidgets('a short screen, "scrolled" (the default): as large as ever, a drag scrolls, a tap lands', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start();
        screen.monitorInfo = const MonitorInfo(ScreenRect(0, 0, 2400, 1080), ScreenRect(0, 0, 2280, 1080), 264);
        await c.openMenu();
        final menu = screen.overlays[menuOverlayId]!;
        expect(menu.bottom, lessThanOrEqualTo(1080));
        expect(c.menuScale, 2.75, reason: 'not made smaller');
        final full = c.menuLayout.size.height * 2.75;
        expect(full, greaterThan(menu.h), reason: 'taller than the window showing it');
        // A drag up scrolls; no button is pressed by it.
        screen.widgets
          ..add(const WidgetEvent(menuOverlayId, 'down', 100, 900))
          ..add(const WidgetEvent(menuOverlayId, 'move', 100, 600))
          ..add(const WidgetEvent(menuOverlayId, 'move', 100, 300))
          ..add(const WidgetEvent(menuOverlayId, 'up', 100, 300));
        await waitFor(() => c.menuScroll > 0);
        expect(c.menuOpen, isTrue);
        // The last button, out of sight before: a tap where it is now.
        final off = c.menuLayout.byId('off')!.rect.center * 2.75;
        await click(menuOverlayId, off.dx, off.dy - c.menuScroll);
        await waitFor(() => host.off);
        await c.dispose();
      });
    });

    testWidgets('a short screen, "smaller": the whole menu is there, drawn smaller; taps still land', (tester) async {
      await tester.runAsync(() async {
        await start(tool: const ScreenToolSettings(watchMs: 200, profile: ScreenProfile.own, menuShrink: true));
        screen.monitorInfo = const MonitorInfo(ScreenRect(0, 0, 2400, 1080), ScreenRect(0, 0, 2280, 1080), 264);
        await c.openMenu();
        final menu = screen.overlays[menuOverlayId]!;
        expect(menu.y, greaterThanOrEqualTo(0));
        expect(menu.bottom, lessThanOrEqualTo(1080));
        expect(c.menuScale!, lessThan(2.75));
        final settings = c.menuLayout.byId('settings')!.rect.center * c.menuScale!;
        await click(menuOverlayId, settings.dx, settings.dy);
        await waitFor(() => host.pages.isNotEmpty);
        expect(host.pages, [ScreenSettingsPage.main]);
        await c.dispose();
      });
    });

    testWidgets('"smaller" upright too: the same size as on its side', (tester) async {
      await tester.runAsync(() async {
        await start(tool: const ScreenToolSettings(watchMs: 200, profile: ScreenProfile.own, menuShrink: true));
        screen.monitorInfo = const MonitorInfo(ScreenRect(0, 0, 2400, 1080), ScreenRect(0, 0, 2280, 1080), 264);
        await c.openMenu();
        final side = c.menuScale!;
        await c.closeMenu();
        screen.monitorInfo = const MonitorInfo(ScreenRect(0, 0, 1080, 2400), ScreenRect(0, 0, 1080, 2280), 264);
        await c.openMenu();
        expect(c.menuScale!, lessThan(2.75), reason: 'smaller upright, though the menu would fit');
        expect(c.menuScale!, closeTo(side, 0.01));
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

    testWidgets('"Advanced": frames drawn can be changed in the chooser, ← and → step through the changes', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start();
        Future<void> bar(String id) async {
          final r = c.barLayout!.byId(id)!.rect;
          await click(barOverlayId, r.center.dx, r.center.dy);
        }

        await c.choose(watch: false, multi: true);
        expect(screen.chooserEdit, isTrue, reason: 'the buttons over the frames are on: "Advanced"');
        expect(c.barLayout!.byId('bar:back')!.enabled, isFalse);
        const a = ScreenRect(10, 10, 100, 40), b = ScreenRect(300, 300, 120, 50), moved = ScreenRect(20, 20, 100, 40);
        screen.chooser
          ..add(const ChooserEvent('rect', [a]))
          ..add(const ChooserEvent('rect', [a, b]))
          // Moved inside the chooser (told as a change, like a frame drawn).
          ..add(const ChooserEvent('rect', [moved, b]));
        await settle();
        expect(c.barLayout!.byId('bar:back')!.enabled, isTrue);
        await bar('bar:back');
        expect(screen.chooserRects, [a, b]);
        await bar('bar:back');
        expect(screen.chooserRects, [a]);
        expect(c.barLayout!.byId('bar:forth')!.enabled, isTrue);
        await bar('bar:forth');
        expect(screen.chooserRects, [a, b]);
        // A new change after a step back: nothing to step forward to.
        screen.chooser.add(const ChooserEvent('rect', [b]));
        await settle();
        expect(c.barLayout!.byId('bar:forth')!.enabled, isFalse);
        await bar('bar:go');
        expect([for (final x in c.state.areas) x.rect], [b]);
        await c.dispose();
      });
    });

    testWidgets('translation profiles in the menu: none, no row; saved, a tap puts one in place', (tester) async {
      await tester.runAsync(() async {
        await start();
        await c.openMenu();
        expect(c.menuLayout.items.where((i) => i.id?.startsWith('tprofile:') ?? false), isEmpty);
        await c.closeMenu();
        const key = TranslationProfile(name: 'Мой ключ', translator: 'openrouter', ocr: 'default');
        const deepseek = TranslationProfile(
          name: 'DeepSeek',
          translator: 'openai_compatible',
          ocr: 'openai_compatible_ocr',
        );
        host
          ..profileList = [key, deepseek]
          ..active = key;
        await c.openMenu();
        expect(c.menuLayout.byId('tprofile:0')!.label, 'Мой ключ');
        expect(c.menuLayout.byId('tprofile:0')!.selected, isTrue);
        expect(c.menuLayout.byId('tprofile:1')!.selected, isFalse);
        await tap('tprofile:1');
        expect(host.used, ['DeepSeek']);
        expect(c.menuLayout.byId('tprofile:1')!.selected, isTrue, reason: 'drawn again with the one in use');
        await c.dispose();
      });
    });

    testWidgets('"Simple": the chooser draws frames only, no steps on the bar', (tester) async {
      await tester.runAsync(() async {
        await start(tool: const ScreenToolSettings(watchMs: 200, profile: ScreenProfile.own, frameButtons: false));
        await c.choose(watch: false, multi: true);
        expect(screen.chooserEdit, isFalse);
        expect(c.barLayout!.byId('bar:back'), isNull);
        await c.dispose();
      });
    });

    testWidgets('a frame\'s ⤡: the chooser brings it in to change; what is drawn replaces it and is read', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start();
        await c.choose(watch: false);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 200, 80)]));
        await waitFor(() {
          final area = c.state.areas.singleOrNull;
          return area != null && screen.interactive.contains(chipOverlayBase + area.id);
        });
        final id = c.state.areas.single.id;
        await click(chipOverlayBase + id, chipCellWidth * 1.5, 10);
        await waitFor(() => c.choosing);
        expect(screen.chooserEdit, isTrue);
        expect(screen.chooserRects, [const ScreenRect(100, 100, 200, 80)], reason: 'the frame brought in');
        expect(c.barLayout!.byId('bar:remember'), isNull);
        expect(c.barLayout!.byId('bar:watch'), isNull, reason: 'the frame keeps its own way');
        const bigger = ScreenRect(90, 90, 260, 120);
        screen.chooser.add(const ChooserEvent('rect', [bigger]));
        await settle();
        final go = c.barLayout!.byId('bar:go')!.rect;
        await click(barOverlayId, go.center.dx, go.center.dy);
        await waitFor(() => c.state.areas.single.rect == bigger && c.state.areas.single.status == AreaStatus.shown);
        expect(c.state.areas.single.id, id, reason: 'the same frame, changed');
        // Cancelled: the frame stays as it was.
        await click(chipOverlayBase + id, chipCellWidth * 1.5, 10);
        await waitFor(() => c.choosing);
        final cancel = c.barLayout!.byId('bar:cancel')!.rect;
        await click(barOverlayId, cancel.center.dx, cancel.center.dy);
        expect(c.state.areas.single.rect, bigger);
        await c.dispose();
      });
    });

    testWidgets('as in the editor: the menu tells the profile, the way and translator are the editor\'s', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start(tool: const ScreenToolSettings(watchMs: 200));
        await c.openMenu();
        expect(c.menuLayout.byId('mode:image'), isNull, reason: "the editor's way: nothing to switch here");
        expect(c.menuLayout.byId('profile:editor')!.selected, isTrue);
        expect(c.menuLayout.byId('translator')!.label, contains('as in the editor'));
        await tap('translator');
        expect(host.pages, [ScreenSettingsPage.main], reason: 'the translator is chosen in the settings');
        expect(host.tool.translator, ScreenToolSettings.sameTranslator, reason: 'nothing switched by the menu');
        await c.openMenu();
        await tap('profile:own');
        expect(host.tool.profile, ScreenProfile.own);
        await c.openMenu();
        expect(c.menuLayout.byId('mode:image'), isNotNull);
        await c.dispose();
      });
    });

    testWidgets('a frame waiting for the worker says so in the menu, then reads as usual', (tester) async {
      await tester.runAsync(() async {
        await start();
        final answer = Completer<ScreenReading>();
        host.read = (image, cancel, whole) => answer.future;
        await c.choose(watch: false);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 120)]));
        await waitFor(() => c.state.busy);
        c.session!.waiting(ScreenWait.editor);
        await c.openMenu();
        expect(c.menuLayout.items.any((i) => i.label == host.l.screenWaitingEditor), isTrue);
        c.session!.waiting(ScreenWait.worker);
        await settle();
        expect(c.menuLayout.items.any((i) => i.label == host.l.screenWaitingWorker), isTrue);
        c.session!.waiting(null);
        await settle();
        expect(c.menuLayout.items.any((i) => i.label.startsWith(host.l.screenReadingFor(0).substring(0, 6))), isTrue);
        answer.complete(ScreenReading([TextBlock(xyxy: const BBox(5, 5, 50, 30), text: 'Hi', translation: 'Привет')]));
        await waitFor(() => !c.state.busy);
        await c.dispose();
      });
    });

    testWidgets('menu: plates, text size, one request, display, translator, report, settings, off', (tester) async {
      await tester.runAsync(() async {
        await start();
        await c.openMenu();
        await tap('plate:light');
        expect(host.tool.plateColour, ScreenToolSettings.lightPlate);
        expect(host.tool.textColour, ScreenToolSettings.darkText);
        await tap('plate:inPlace');
        expect(host.tool.look, ScreenLook.inPlace);
        await tap('plate:dark');
        expect(host.tool.look, ScreenLook.plate);
        expect(host.tool.plateColour, ScreenToolSettings.darkPlate);
        await tap('size:+');
        expect(host.tool.fontScale, 1.1);
        await tap('size:-');
        await tap('size:-');
        expect(host.tool.fontScale, 0.9);
        await tap('oneRequest');
        expect(host.tool.oneRequest, isFalse);
        await tap('display:window');
        expect(host.tool.display, ScreenDisplay.window);
        await tap('display:over');
        expect(host.tool.display, ScreenDisplay.over);
        await tap('display:window');
        await tap('translator');
        expect(host.tool.translator, 'opus_mt');
        await tap('translator');
        expect(host.tool.translator, ScreenToolSettings.sameTranslator);
        await tap('report');
        expect(host.reports, 1);
        await c.openMenu();
        await tap('settings');
        expect(host.opened, [true]);
        expect(host.pages, [ScreenSettingsPage.main]);
        expect(c.menuOpen, isFalse);
        await c.openMenu();
        await tap('off');
        expect(host.off, isTrue);
        await c.dispose();
      });
    });

    testWidgets('over the text with the buttons and the outline off: only the plate; one click opens the menu', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start(
          tool: const ScreenToolSettings(
            profile: ScreenProfile.own,
            watchMs: 200,
            frameButtons: false,
            highlight: false,
          ),
        );
        await c.choose(watch: true);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 120)]));
        await waitFor(() => c.state.areas.singleOrNull?.status == AreaStatus.shown);
        await settle();
        final id = c.state.areas.single.id;
        expect(screen.overlays.keys.toSet(), {ballOverlayId, id}, reason: 'no bar of buttons, no outline');
        final off = host.tool;
        host.tool = off.copyWith(frameButtons: true, highlight: true);
        await c.settingsChanged(off, host.tool);
        await waitFor(() => screen.interactive.contains(chipOverlayBase + id));
        final on = host.tool;
        host.tool = off;
        await c.settingsChanged(on, host.tool);
        await waitFor(() => !screen.overlays.containsKey(chipOverlayBase + id));
        expect(screen.overlays.keys.toSet(), {ballOverlayId, id}, reason: 'existing buttons disappear immediately');
        // Watched and still: the plate is not drawn again and again.
        final shows = screen.shows.where((s) => s == id).length;
        await Future<void>.delayed(const Duration(milliseconds: 900));
        expect(screen.shows.where((s) => s == id).length, shows, reason: 'a steady plate, no flicker');
        // One click on the ball: the menu, above the clickable plate.
        screen.widgets.add(const WidgetEvent(ballOverlayId, 'down', 20, 20));
        screen.widgets.add(const WidgetEvent(ballOverlayId, 'up', 20, 20));
        await waitFor(() => c.menuOpen && screen.overlays.containsKey(menuOverlayId));
        expect(screen.interactive, containsAll([id, menuOverlayId]));
        expect(screen.shows.last, menuOverlayId, reason: 'shown after the plate: on top of it');
        await c.dispose();
      });
    });

    testWidgets('the ball menu switches both frame controls on an existing translation', (tester) async {
      await tester.runAsync(() async {
        await start(tool: const ScreenToolSettings(profile: ScreenProfile.own, frameButtons: false, highlight: true));
        await c.choose(watch: false);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 120)]));
        await waitFor(() => c.state.areas.singleOrNull?.status == AreaStatus.shown);
        final id = c.state.areas.single.id;
        final chip = chipOverlayBase + id;
        final captures = screen.captured.length;
        await c.openMenu();
        expect(c.menuLayout.byId('frames:simple')!.selected, isFalse);
        expect(c.menuLayout.byId('frames:advanced')!.selected, isFalse);

        await tap('frames:advanced');
        await waitFor(() => screen.interactive.contains(chip));
        expect(host.settings.frameControls, isTrue);
        expect(c.menuLayout.byId('frames:advanced')!.selected, isTrue);
        expect(screen.interactive, contains(chip));

        await tap('frames:simple');
        await waitFor(() => !screen.overlays.containsKey(chip));
        expect(host.settings.frameControls, isFalse);
        expect(c.menuLayout.byId('frames:simple')!.selected, isTrue);
        expect(screen.overlays, isNot(contains(chip)));
        expect(screen.overlays, contains(id));
        expect(screen.captured, hasLength(captures));
        expect(c.menuOpen, isTrue);
        await c.dispose();
      });
    });

    testWidgets('in a window, watching: the window moves apart, the frame read is still the source one', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start(
          tool: const ScreenToolSettings(profile: ScreenProfile.own, watchMs: 200, display: ScreenDisplay.window),
        );
        await c.choose(watch: true);
        const source = ScreenRect(100, 100, 300, 120);
        screen.chooser.add(const ChooserEvent('done', [source]));
        await waitFor(() {
          final area = c.state.areas.singleOrNull;
          return area != null && screen.overlays.containsKey(windowOverlayBase + area.id);
        });
        final id = c.state.areas.single.id;
        const away = ScreenRect(1200, 700, 360, 140);
        screen.dragTo = away;
        screen.widgets.add(WidgetEvent(windowOverlayBase + id, 'down', 40, 8));
        await waitFor(() => screen.overlays[windowOverlayBase + id] == away);
        screen.captured.clear();
        // The text in the source frame changes: read there, shown in the window where it was put.
        host.read = (image, cancel, whole) async =>
            ScreenReading([TextBlock(xyxy: const BBox(5, 5, 50, 30), text: 'Bye', translation: 'Пока')]);
        screen.picture = _page(bar: 30);
        await waitFor(() => c.state.areas.single.translation == 'Пока');
        expect(screen.captured, isNotEmpty);
        expect(screen.captured.toSet(), {source});
        expect(screen.overlays[windowOverlayBase + id], away);
        expect(screen.overlays, contains(sourceOverlayBase + id));
        await c.dispose();
      });
    });

    testWidgets('the OCR line tells what reads (short, all of it in its help) and opens Screen → Recognition', (
      tester,
    ) async {
      await tester.runAsync(() async {
        const model = 'qwen2.5-vl-7b-instruct-q4_k_m';
        await start(
          tool: const ScreenToolSettings(
            profile: ScreenProfile.own,
            watchMs: 200,
            ocr: ScreenOcrSettings(
              engine: 'openai_compatible_ocr',
              profile: '',
              values: {
                'openai_compatible_ocr': {'model': model},
              },
              fromImage: true,
            ),
          ),
        );
        await c.openMenu();
        final l = host.l;
        final line = c.menuLayout.byId('ocr')!;
        expect(line.label, 'From picture: Own server · ${shortModelName(model)}');
        expect(shortModelName(model).length, lessThanOrEqualTo(20));
        expect(line.help, allOf(contains(model), contains('LM Studio'), contains(l.screenOcrOpen)));
        expect(line.help, contains('one request'), reason: 'the same model reads and translates');
        expect(c.menuLayout.byId('mode:image')!.selected, isTrue);
        expect(c.menuLayout.byId('mode:image')!.label, 'From picture · 1 request');
        expect(c.menuLayout.byId('translator'), isNull, reason: 'from the picture the model translates');
        // "Merge frames" tells the model's limit of pictures.
        final merge = c.menuLayout.byId('oneRequest')!;
        expect(merge.label, 'Merge frames');
        expect(merge.help, contains(l.screenMergeLimit(10)));
        // OCR + translation: the translator is back.
        await tap('mode:ocr');
        expect(host.tool.ocr!.fromImage, isFalse);
        expect(c.menuLayout.byId('ocr')!.label, startsWith('OCR: Own server'));
        expect(c.menuLayout.byId('translator'), isNotNull);
        await tap('mode:image');
        expect(host.tool.ocr!.fromImage, isTrue);
        await tap('ocr');
        expect(host.pages, [ScreenSettingsPage.recognition]);
        expect(c.menuOpen, isFalse);
        await c.dispose();
      });
    });

    testWidgets('a reader on this computer: "OCR: PP-OCR"; "From picture" opens where a model is chosen', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start();
        await c.openMenu();
        expect(c.menuLayout.byId('ocr')!.label, 'OCR: PP-OCR');
        expect(c.menuLayout.byId('mode:ocr')!.selected, isTrue);
        expect(c.menuLayout.byId('mode:image')!.help, host.l.screenModeNeedsModel);
        await tap('mode:image');
        expect(host.tool.ocr?.fromImage ?? false, isFalse, reason: 'nothing to read the picture with');
        expect(host.pages, [ScreenSettingsPage.recognition]);
        // The bar of several frames says the same.
        await c.choose(watch: false, multi: true);
        expect(c.barLayout!.byId('bar:together')!.label, 'Merge frames');
        expect(c.barLayout!.byId('bar:image')!.enabled, isFalse);
        await c.dispose();
      });
    });

    testWidgets('no model chosen or a connection gone: the menu says so in red', (tester) async {
      await tester.runAsync(() async {
        await start(
          tool: const ScreenToolSettings(
            profile: ScreenProfile.own,
            watchMs: 200,
            ocr: ScreenOcrSettings(engine: 'openai_compatible_ocr', profile: '', fromImage: true),
          ),
        );
        await c.openMenu();
        final line = c.menuLayout.byId('ocr')!;
        expect(line.error, isTrue);
        expect(line.label, contains('no model chosen'));
        final status = c.menuLayout.items.firstWhere((i) => i.kind == PanelKind.text);
        expect(status.error, isTrue);
        expect(status.label, host.l.screenOcrProblem('no model chosen'));
        await c.dispose();
      });
    });

    testWidgets('on a phone the menu keeps its height and its buttons after the first frame (2026-12-06)', (
      tester,
    ) async {
      await tester.runAsync(() async {
        steadyScreenMenu = true;
        addTearDown(() => steadyScreenMenu = false);
        await start(tool: const ScreenToolSettings(profile: ScreenProfile.own, watchMs: 200));
        await c.openMenu();
        final before = c.menuLayout.size.height;
        final whole = c.menuLayout.items.firstWhere((i) => i.id == 'whole').rect;
        await c.closeMenu();
        c.choose(watch: true).ignore();
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 120)]));
        await settle();
        await c.openMenu();
        expect(c.menuLayout.size.height, before);
        expect(c.menuLayout.items.firstWhere((i) => i.id == 'whole').rect, whole);
        await c.dispose();
      });
    });

    testWidgets('the compact menu: the main actions, the way, the display and the OCR line fit, also in Russian', (
      tester,
    ) async {
      await tester.runAsync(() async {
        // A font of about the width of Windows' own (PT Sans, one size up).
        final font = FontLoader('PT Sans')
          ..addFont(File('assets/fonts/PTSans-Regular.ttf').readAsBytes().then((b) => ByteData.view(b.buffer)));
        await font.load();
        double width(String text) {
          final p = painting.TextPainter(
            text: painting.TextSpan(
              text: text,
              style: const painting.TextStyle(fontFamily: 'PT Sans', fontSize: PanelBuilder.smallSize + 1),
            ),
            textDirection: painting.TextDirection.ltr,
          )..layout();
          return p.width;
        }

        for (final locale in const ['en', 'ru']) {
          await start(
            tool: const ScreenToolSettings(
              profile: ScreenProfile.own,
              watchMs: 200,
              ocr: ScreenOcrSettings(
                engine: 'openai_compatible_ocr',
                values: {
                  'openai_compatible_ocr': {'model': 'google/gemini-2.5-flash-preview-09-2025'},
                },
                fromImage: true,
              ),
            ),
          );
          host.locale = Locale(locale);
          c.choose(watch: true).ignore();
          screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 120)]));
          await settle();
          await c.openMenu();
          const inner = menuWidth - 20;
          for (final item in c.menuLayout.items) {
            final room = switch (item.kind) {
              PanelKind.tile => item.rect.width - 8,
              // Chips are as wide as their label, up to the menu's width.
              PanelKind.chip || PanelKind.button => inner - (item.icon != null ? 20 : 0) - 16,
              _ => double.infinity,
            };
            expect(width(item.label), lessThanOrEqualTo(room), reason: '$locale: "${item.label}" fits');
          }
          // At 150 % on a 1080p monitor the work area is about 690 logical pixels high.
          expect(c.menuLayout.size.height, lessThan(690), reason: '$locale: the menu fits the screen');
          await c.dispose();
        }
      });
    });

    testWidgets('in a window: the translation in a window of its own, moved, stretched, copied, closed', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await start(
          tool: const ScreenToolSettings(profile: ScreenProfile.own, watchMs: 200, display: ScreenDisplay.window),
        );
        await c.choose(watch: false);
        screen.chooser.add(const ChooserEvent('done', [ScreenRect(100, 100, 300, 120)]));
        await waitFor(() {
          final area = c.state.areas.singleOrNull;
          return area != null && screen.overlays.containsKey(windowOverlayBase + area.id);
        });
        final id = c.state.areas.single.id;
        final window = windowOverlayBase + id;
        expect(screen.overlays, isNot(contains(id)), reason: 'nothing over the text');
        expect(screen.overlays, contains(window));
        expect(screen.interactive, contains(window));
        expect(screen.overlays, contains(sourceOverlayBase + id), reason: 'where the text is read from');
        // Dragged by its bar: the next windows open there too.
        const dragged = ScreenRect(900, 600, 360, 140);
        screen.dragTo = dragged;
        screen.widgets.add(WidgetEvent(window, 'down', 40, 8));
        await waitFor(() => screen.overlays[window] == dragged && host.tool.windowRect?.x == dragged.x);
        expect(screen.overlays[window], dragged);
        expect(host.tool.windowRect?.x, 900);
        // Stretched by its corner.
        final r = screen.overlays[window]!;
        screen.widgets.add(WidgetEvent(window, 'down', r.w - 4, r.h - 4));
        screen.widgets.add(WidgetEvent(window, 'move', r.w + 96, r.h + 46));
        screen.widgets.add(WidgetEvent(window, 'up', r.w + 96, r.h + 46));
        await waitFor(() => screen.overlays[window]?.w == r.w + 100 && host.tool.windowRect?.h == r.h + 50);
        expect(screen.overlays[window]!.w, r.w + 100);
        expect(host.tool.windowRect?.h, r.h + 50);
        // Copy and close.
        final now = screen.overlays[window]!;
        await click(window, now.w - 1.5 * TranslationWindowSizes.bar, 8);
        expect(host.copied, ['Привет']);
        await click(window, now.w - 0.5 * TranslationWindowSizes.bar, 8);
        await waitFor(() => !screen.overlays.containsKey(window));
        expect(c.state.areas, isEmpty);
        expect(screen.overlays, isNot(contains(window)));
        await c.dispose();
      });
    });
  });
}

/// The native half of the Screen Translator (`windows/runner/screen_tool.cpp`,
/// channel `comic_translate/screen`): pictures of the screen, see-through
/// windows with translations, the ball, its menu and the area chooser (all
/// windows of their own; the program window is never changed). Coordinates
/// are physical pixels of the virtual screen.
library;

import 'dart:async';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/services.dart';

/// A rectangle of the screen, physical pixels.
class ScreenRect {
  const ScreenRect(this.x, this.y, this.w, this.h);

  factory ScreenRect.fromMap(Map<Object?, Object?> m) =>
      ScreenRect((m['x'] as num).toInt(), (m['y'] as num).toInt(), (m['w'] as num).toInt(), (m['h'] as num).toInt());

  final int x;
  final int y;
  final int w;
  final int h;

  int get right => x + w;
  int get bottom => y + h;
  bool get isEmpty => w <= 0 || h <= 0;

  Map<String, Object?> toMap() => {'x': x, 'y': y, 'w': w, 'h': h};

  @override
  bool operator ==(Object other) => other is ScreenRect && other.x == x && other.y == y && other.w == w && other.h == h;

  @override
  int get hashCode => Object.hash(x, y, w, h);

  @override
  String toString() => 'ScreenRect($x, $y, ${w}x$h)';
}

/// A monitor: its bounds, the part without the taskbar and its dpi.
class MonitorInfo {
  const MonitorInfo(this.bounds, this.work, this.dpi, {this.debug = const {}});

  /// What the native half's sources told (Android: the display, the overlay
  /// context, the activity, the rotation), for the log.
  final Map<String, Object?> debug;

  final ScreenRect bounds;
  final ScreenRect work;
  final int dpi;

  /// Physical pixels per logical one.
  double get scale => dpi / 96;
}

/// A picture of the screen (BGRA, top row first).
class ScreenShot {
  ScreenShot(this.width, this.height, this.bgra);

  final int width;
  final int height;
  final Uint8List bgra;

  RgbImage toRgb() {
    final out = Uint8List(width * height * 3);
    for (var i = 0, o = 0; i < width * height; i++, o += 3) {
      out[o] = bgra[i * 4 + 2];
      out[o + 1] = bgra[i * 4 + 1];
      out[o + 2] = bgra[i * 4];
    }
    return RgbImage(width, height, out);
  }
}

/// A mouse event of an interactive window (the ball, the menu, the buttons
/// of a frame): `down`, `move` (with the button held), `up`, `right`, `hover`
/// (no button), `leave`, `wheel` ([delta]) or `outside` (a press elsewhere,
/// see [ScreenNative.watchOutside]); x, y in its own physical pixels.
class WidgetEvent {
  const WidgetEvent(this.id, this.event, this.x, this.y, {this.delta = 0});

  final int id;
  final String event;
  final int x;
  final int y;
  final int delta;
}

/// A global key: the id the native half reports when it is pressed
/// ([ScreenKeyAction.hotKey]), its modifiers (Windows' MOD_ALT 1,
/// MOD_CONTROL 2, MOD_SHIFT 4) and its Windows virtual key.
class ScreenHotKey {
  const ScreenHotKey(this.id, this.modifiers, this.vk);

  final int id;
  final int modifiers;
  final int vk;

  Map<String, Object?> toMap() => {'id': id, 'mods': modifiers, 'vk': vk};

  @override
  bool operator ==(Object other) =>
      other is ScreenHotKey && other.id == id && other.modifiers == modifiers && other.vk == vk;

  @override
  int get hashCode => Object.hash(id, modifiers, vk);

  @override
  String toString() => 'ScreenHotKey($id, $modifiers, $vk)';
}

/// What the area chooser tells: a frame drawn while several are chosen
/// (`rect`), the end (`done`) or `cancel`; [rects] are all the frames drawn so
/// far, physical pixels of the screen.
class ChooserEvent {
  const ChooserEvent(this.event, this.rects);

  final String event;
  final List<ScreenRect> rects;
}

abstract interface class ScreenNative {
  Future<MonitorInfo> monitor({int? x, int? y});
  Future<ScreenShot> capture(ScreenRect rect);

  /// The Screen Translator is on (its windows kept on top) or off.
  Future<void> setActive(bool on);

  /// The program window in front ([show]) or on the taskbar.
  Future<void> showProgram(bool show);

  /// Shows overlay [id] at [rect] with the premultiplied RGBA [rgba]; returns
  /// whether the overlay stays out of screen pictures. [interactive]: it
  /// takes the mouse ([widgetEvents]) instead of letting it through.
  Future<bool> showOverlay(int id, ScreenRect rect, Uint8List rgba, {bool interactive = false});

  /// Shows overlay [id] at [rect] with rows [top]… of the taller picture
  /// [rgba] ([fullH] rows), so that [scrollOverlay] moves it without sending
  /// the picture again. False where that is not done (nothing shown then:
  /// the caller sends the part itself).
  Future<bool> showTallOverlay(int id, ScreenRect rect, Uint8List rgba, {required int fullH, required int top});

  /// Overlay [id] shown from row [top] of its taller picture.
  Future<void> scrollOverlay(int id, int top);

  /// Hides or shows overlay [id] alone (it stays hidden when redrawn).
  Future<void> setOverlayShown(int id, bool shown);

  /// Drags interactive overlay [id] and returns its final rectangle.
  /// If supplied, [frame] is outlined during the drag and its rectangle is returned instead.
  Future<ScreenRect> dragOverlay(int id, {ScreenRect? frame});

  /// A press of the mouse outside interactive overlay [id] (the menu) and
  /// our other buttons comes as its `outside` event; null stops.
  Future<void> watchOutside(int? id);

  /// Esc comes as hot key 10 (the menu is open).
  Future<void> setEscape(bool on);

  /// The monitor under the mouse frozen; frames are drawn on it ([multi]:
  /// several, Enter ends) with [hint] shown. [bar]: the overlay kept above
  /// it. [edit] (several only): a frame drawn can be moved (pressed inside),
  /// stretched by a corner and taken away by its ×, each change told as
  /// `rect`. Returns the monitor's bounds; what happens comes as
  /// [chooserEvents].
  Future<ScreenRect> openChooser({required bool multi, String hint = '', int? bar, bool edit = false});
  Future<void> closeChooser();

  /// The frames of the open chooser replaced by [rects] (screen pixels):
  /// a step back or forth, or a frame to change brought in.
  Future<void> setChooserRects(List<ScreenRect> rects);
  Stream<ChooserEvent> get chooserEvents;

  /// Mouse events of the interactive overlays.
  Stream<WidgetEvent> get widgetEvents;
  Future<void> removeOverlay(int id);
  Future<void> removeAllOverlays();
  Future<void> setOverlaysVisible(bool visible);

  /// "Original": only the translations hidden (or shown again); the ball,
  /// its menu and the frames' buttons stay, so a finger on the ball is not
  /// left on a window taken away.
  Future<void> setTranslationsVisible(bool visible);

  /// Hides only our windows over [rect] (shown again by
  /// [setOverlaysVisible] true or [endHideOverlaysIn]); the ids it hid, or
  /// null where that is not done (nothing is hidden then).
  Future<Set<int>?> hideOverlaysIn(ScreenRect rect);

  /// Shows again what [hideOverlaysIn] hid, as far as the rest allows
  /// (translations stay hidden while the original is shown).
  Future<void> endHideOverlaysIn();

  /// Registers [keys] as global hot keys (none: off); returns the ids
  /// Windows refused (the keys are taken by another program).
  Future<List<int>> setHotKeys(List<ScreenHotKey> keys);

  /// Keep our windows out of screen pictures (the default) or not (screen
  /// recordings show the translations; ours are hidden while we picture).
  Future<void> setExcludeFromCapture(bool on);

  /// Hot key ids pressed ([ScreenKeyAction.hotKey]; 10: Esc).
  Stream<int> get hotKeys;
}

class ChannelScreenNative implements ScreenNative {
  ChannelScreenNative() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'hotKey') _keys.add((call.arguments as num).toInt());
      if (call.method == 'widget') {
        final m = call.arguments as Map<Object?, Object?>;
        _widgets.add(
          WidgetEvent(
            (m['id'] as num).toInt(),
            m['event'] as String,
            (m['x'] as num).toInt(),
            (m['y'] as num).toInt(),
            delta: (m['delta'] as num?)?.toInt() ?? 0,
          ),
        );
      }
      if (call.method == 'chooser') {
        final m = call.arguments as Map<Object?, Object?>;
        _chooser.add(
          ChooserEvent(m['event'] as String, [
            for (final r in m['rects'] as List<Object?>) ScreenRect.fromMap(r! as Map<Object?, Object?>),
          ]),
        );
      }
    });
  }

  static const _channel = MethodChannel('comic_translate/screen');
  final _keys = StreamController<int>.broadcast();
  final _widgets = StreamController<WidgetEvent>.broadcast();
  final _chooser = StreamController<ChooserEvent>.broadcast();

  @override
  Stream<ChooserEvent> get chooserEvents => _chooser.stream;

  @override
  Stream<WidgetEvent> get widgetEvents => _widgets.stream;

  @override
  Stream<int> get hotKeys => _keys.stream;

  @override
  Future<MonitorInfo> monitor({int? x, int? y}) async {
    final m = (await _channel.invokeMapMethod<Object?, Object?>('monitor', {'x': ?x, 'y': ?y}))!;
    return MonitorInfo(
      ScreenRect.fromMap(m),
      ScreenRect.fromMap(m['work']! as Map<Object?, Object?>),
      (m['dpi'] as num).toInt(),
      debug: {...?(m['debug'] as Map?)?.map((k, v) => MapEntry('$k', v))},
    );
  }

  @override
  Future<ScreenShot> capture(ScreenRect rect) async {
    final m = (await _channel.invokeMapMethod<Object?, Object?>('capture', rect.toMap()))!;
    return ScreenShot((m['w'] as num).toInt(), (m['h'] as num).toInt(), m['bgra']! as Uint8List);
  }

  @override
  Future<void> setActive(bool on) => _channel.invokeMethod<void>('active', on);

  @override
  Future<bool> showTallOverlay(int id, ScreenRect rect, Uint8List rgba, {required int fullH, required int top}) async {
    if (!Platform.isAndroid) return false;
    await _channel.invokeMethod<bool>('overlay', {
      'id': id,
      ...rect.toMap(),
      'rgba': rgba,
      'interactive': true,
      'fullH': fullH,
      'top': top,
    });
    return true;
  }

  @override
  Future<void> scrollOverlay(int id, int top) => _channel.invokeMethod<void>('overlayScroll', {'id': id, 'top': top});

  @override
  Future<void> showProgram(bool show) => _channel.invokeMethod<void>('program', {'show': show});

  @override
  Future<bool> showOverlay(int id, ScreenRect rect, Uint8List rgba, {bool interactive = false}) async =>
      await _channel.invokeMethod<bool>('overlay', {
        'id': id,
        ...rect.toMap(),
        'rgba': rgba,
        'interactive': interactive,
      }) ??
      false;

  @override
  Future<void> setOverlayShown(int id, bool shown) =>
      _channel.invokeMethod<void>('overlayShown', {'id': id, 'visible': shown});

  @override
  Future<ScreenRect> dragOverlay(int id, {ScreenRect? frame}) async => ScreenRect.fromMap(
    (await _channel.invokeMapMethod<Object?, Object?>('dragOverlay', {
      'id': id,
      if (frame != null) 'frame': frame.toMap(),
    }))!,
  );

  @override
  Future<void> watchOutside(int? id) => _channel.invokeMethod<void>('outside', {'id': id ?? -1});

  @override
  Future<void> setEscape(bool on) => _channel.invokeMethod<void>('escape', on);

  @override
  Future<ScreenRect> openChooser({required bool multi, String hint = '', int? bar, bool edit = false}) async =>
      ScreenRect.fromMap(
        (await _channel.invokeMapMethod<Object?, Object?>('openChooser', {
          'multi': multi,
          'hint': hint,
          'bar': bar ?? -1,
          'edit': edit,
        }))!,
      );

  @override
  Future<void> closeChooser() => _channel.invokeMethod<void>('closeChooser');

  @override
  Future<void> setChooserRects(List<ScreenRect> rects) => _channel.invokeMethod<void>('setChooserRects', {
    'rects': [for (final r in rects) r.toMap()],
  });

  @override
  Future<void> removeOverlay(int id) => _channel.invokeMethod<void>('removeOverlay', {'id': id});

  @override
  Future<void> removeAllOverlays() => _channel.invokeMethod<void>('removeAllOverlays');

  @override
  Future<void> setOverlaysVisible(bool visible) => _channel.invokeMethod<void>('overlaysVisible', visible);

  // Windows keeps the ball, the menu and the frames' buttons when its windows
  // are hidden; Android has a call of its own for it.
  @override
  Future<void> setTranslationsVisible(bool visible) =>
      _channel.invokeMethod<void>(Platform.isAndroid ? 'translationsVisible' : 'overlaysVisible', visible);

  @override
  Future<Set<int>?> hideOverlaysIn(ScreenRect rect) async {
    if (!Platform.isAndroid && !Platform.isWindows) return null;
    try {
      final ids = await _channel.invokeListMethod<int>('overlaysHiddenIn', rect.toMap());
      return {...?ids};
    } on MissingPluginException {
      return null;
    }
  }

  @override
  Future<void> endHideOverlaysIn() async {
    try {
      await _channel.invokeMethod<void>('overlaysHiddenInEnd');
    } on MissingPluginException {
      // An older native half: setOverlaysVisible(true) did it.
    }
  }

  @override
  Future<List<int>> setHotKeys(List<ScreenHotKey> keys) async =>
      await _channel.invokeListMethod<int>('hotKeys', [for (final k in keys) k.toMap()]) ?? const [];

  @override
  Future<void> setExcludeFromCapture(bool on) => _channel.invokeMethod<void>('excludeFromCapture', on);
}

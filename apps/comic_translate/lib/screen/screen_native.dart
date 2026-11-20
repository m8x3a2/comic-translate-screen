/// The native half of the Screen Translator (`windows/runner/screen_tool.cpp`,
/// channel `comic_translate/screen`): pictures of the screen, see-through
/// windows with translations, and the program window as ball, panel or area
/// chooser. Coordinates are physical pixels of the virtual screen.
library;

import 'dart:async';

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
  const MonitorInfo(this.bounds, this.work, this.dpi);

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

/// A mouse event of an interactive window (the ball, the buttons of a frame):
/// `down`, `move` (with the button held), `up` or `right`; x, y in its own
/// physical pixels.
class WidgetEvent {
  const WidgetEvent(this.id, this.event, this.x, this.y);

  final int id;
  final String event;
  final int x;
  final int y;
}

/// What the program window is in the Screen Translator.
enum WindowShape {
  /// The usual program window.
  normal,

  /// The ball or the panel: small, above everything, off the taskbar.
  small,

  /// Over a whole monitor (choosing an area).
  cover,
}

abstract interface class ScreenNative {
  Future<MonitorInfo> monitor({int? x, int? y});
  Future<ScreenShot> capture(ScreenRect rect);

  /// [minimized]: back to [WindowShape.normal] on the taskbar (true), in
  /// front (false), or as the window was (null).
  Future<ScreenRect> setShape(WindowShape shape, ScreenRect rect, {int radius = 0, bool? minimized});
  Future<ScreenRect> windowRect();

  /// Lets the user drag the program window with the mouse; returns where it
  /// ended when the button is released.
  Future<ScreenRect> drag();

  /// Shows overlay [id] at [rect] with the premultiplied RGBA [rgba]; returns
  /// whether the overlay stays out of screen pictures. [interactive]: it
  /// takes the mouse ([widgetEvents]) instead of letting it through.
  Future<bool> showOverlay(int id, ScreenRect rect, Uint8List rgba, {bool interactive = false});

  /// Hides or shows overlay [id] alone (it stays hidden when redrawn).
  Future<void> setOverlayShown(int id, bool shown);

  /// Lets the user drag interactive overlay [id]; where it ended.
  Future<ScreenRect> dragOverlay(int id);

  /// The program window away (the ball is an overlay of its own).
  Future<void> hideMain();

  /// Mouse events of the interactive overlays.
  Stream<WidgetEvent> get widgetEvents;
  Future<void> removeOverlay(int id);
  Future<void> removeAllOverlays();
  Future<void> setOverlaysVisible(bool visible);
  Future<void> setHotKeys(bool on);

  /// Keep our windows out of screen pictures (the default) or not (screen
  /// recordings show the translations; ours are hidden while we picture).
  Future<void> setExcludeFromCapture(bool on);

  /// Hot key ids pressed (1 once, 2 watch, 3 again, 4 clear all).
  Stream<int> get hotKeys;
}

class ChannelScreenNative implements ScreenNative {
  ChannelScreenNative() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'hotKey') _keys.add((call.arguments as num).toInt());
      if (call.method == 'widget') {
        final m = call.arguments as Map<Object?, Object?>;
        _widgets.add(
          WidgetEvent((m['id'] as num).toInt(), m['event'] as String, (m['x'] as num).toInt(), (m['y'] as num).toInt()),
        );
      }
    });
  }

  static const _channel = MethodChannel('comic_translate/screen');
  final _keys = StreamController<int>.broadcast();
  final _widgets = StreamController<WidgetEvent>.broadcast();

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
    );
  }

  @override
  Future<ScreenShot> capture(ScreenRect rect) async {
    final m = (await _channel.invokeMapMethod<Object?, Object?>('capture', rect.toMap()))!;
    return ScreenShot((m['w'] as num).toInt(), (m['h'] as num).toInt(), m['bgra']! as Uint8List);
  }

  @override
  Future<ScreenRect> setShape(WindowShape shape, ScreenRect rect, {int radius = 0, bool? minimized}) async {
    final m = await _channel.invokeMapMethod<Object?, Object?>('setMode', {
      'mode': shape.name,
      ...rect.toMap(),
      'radius': radius,
      'minimized': ?minimized,
    });
    return ScreenRect.fromMap(m!);
  }

  @override
  Future<ScreenRect> drag() async => ScreenRect.fromMap((await _channel.invokeMapMethod<Object?, Object?>('drag'))!);

  @override
  Future<ScreenRect> windowRect() async =>
      ScreenRect.fromMap((await _channel.invokeMapMethod<Object?, Object?>('windowRect'))!);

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
  Future<ScreenRect> dragOverlay(int id) async =>
      ScreenRect.fromMap((await _channel.invokeMapMethod<Object?, Object?>('dragOverlay', {'id': id}))!);

  @override
  Future<void> hideMain() => _channel.invokeMethod<void>('hideMain');

  @override
  Future<void> removeOverlay(int id) => _channel.invokeMethod<void>('removeOverlay', {'id': id});

  @override
  Future<void> removeAllOverlays() => _channel.invokeMethod<void>('removeAllOverlays');

  @override
  Future<void> setOverlaysVisible(bool visible) => _channel.invokeMethod<void>('overlaysVisible', visible);

  @override
  Future<void> setHotKeys(bool on) => _channel.invokeMethod<void>('hotKeys', on);

  @override
  Future<void> setExcludeFromCapture(bool on) => _channel.invokeMethod<void>('excludeFromCapture', on);
}

/// A few calls of Windows for the browser window of the chat sites: show it
/// in front, hide it, and the WebView2 switches that keep a hidden or
/// covered window working (Chromium slows such pages down otherwise). Other
/// systems: nothing.
///
/// "Hidden" while it works is [parkWindow]: a window shown, off every
/// screen, with no taskbar button. A window hidden by `ShowWindow(SW_HIDE)`
/// (or minimised) is one WebView2 stops drawing: a chat that writes its
/// answer frame by frame (DeepSeek) showed it only once the window was
/// shown again (2026-12-04: 12 to 24 s of "no answer yet", then the whole
/// answer at once). `CTS_WEBVIEW_HIDE=hide` hides the old way, to compare.
library;

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

const _swHide = 0;
const _swShowNormal = 1;
const _swShowNoActivate = 4;
const _swRestore = 9;
const _gwlExStyle = -20;
const _wsExToolWindow = 0x00000080;
const _wsExAppWindow = 0x00040000;
const _swpNoSize = 0x0001;
const _swpNoZOrder = 0x0004;
const _swpNoActivate = 0x0010;
const _smXVirtualScreen = 76;
const _smYVirtualScreen = 77;
const _monitorDefaultToNull = 0;
const _monitorDefaultToPrimary = 1;

typedef _ShowWindowC = Int32 Function(IntPtr hwnd, Int32 cmd);
typedef _ShowWindowDart = int Function(int hwnd, int cmd);
typedef _HwndC = Int32 Function(IntPtr hwnd);
typedef _HwndDart = int Function(int hwnd);
typedef _GetLongC = IntPtr Function(IntPtr hwnd, Int32 index);
typedef _GetLongDart = int Function(int hwnd, int index);
typedef _SetLongC = IntPtr Function(IntPtr hwnd, Int32 index, IntPtr value);
typedef _SetLongDart = int Function(int hwnd, int index, int value);
typedef _SetPosC = Int32 Function(IntPtr hwnd, IntPtr after, Int32 x, Int32 y, Int32 cx, Int32 cy, Uint32 flags);
typedef _SetPosDart = int Function(int hwnd, int after, int x, int y, int cx, int cy, int flags);
typedef _GetRectC = Int32 Function(IntPtr hwnd, Pointer<Int32> rect);
typedef _GetRectDart = int Function(int hwnd, Pointer<Int32> rect);
typedef _MetricC = Int32 Function(Int32 index);
typedef _MetricDart = int Function(int index);
typedef _MonitorFromRectC = IntPtr Function(Pointer<Int32> rect, Uint32 flags);
typedef _MonitorFromRectDart = int Function(Pointer<Int32> rect, int flags);
typedef _MonitorInfoC = Int32 Function(IntPtr monitor, Pointer<Int32> info);
typedef _MonitorInfoDart = int Function(int monitor, Pointer<Int32> info);
typedef _CursorC = Int32 Function(Pointer<Int32> point);
typedef _CursorDart = int Function(Pointer<Int32> point);
typedef _SetEnvC = Int32 Function(Pointer<Utf16> name, Pointer<Utf16> value);
typedef _SetEnvDart = int Function(Pointer<Utf16> name, Pointer<Utf16> value);

DynamicLibrary? _user32;
DynamicLibrary get _u => _user32 ??= DynamicLibrary.open('user32.dll');

/// Shows the window [hwnd] and puts it in front.
void showWindowInFront(int hwnd) {
  if (!Platform.isWindows || hwnd == 0) return;
  unparkWindow(hwnd);
  final show = _u.lookupFunction<_ShowWindowC, _ShowWindowDart>('ShowWindow');
  final isIconic = _u.lookupFunction<_HwndC, _HwndDart>('IsIconic');
  show(hwnd, isIconic(hwnd) != 0 ? _swRestore : _swShowNormal);
  _u.lookupFunction<_HwndC, _HwndDart>('SetForegroundWindow')(hwnd);
}

/// Hides the window [hwnd] (it stays open; [showWindowInFront] brings it back).
void hideWindow(int hwnd) {
  if (!Platform.isWindows || hwnd == 0) return;
  _parkedFrom.remove(hwnd);
  _u.lookupFunction<_ShowWindowC, _ShowWindowDart>('ShowWindow')(hwnd, _swHide);
}

/// Where each parked window was (left, top) and its extended style, to
/// come back to as it was.
final _parkedFrom = <int, (int, int, int)>{};

/// A window closed: its parking forgotten (a new window may get the handle).
void forgetParked(int hwnd) => _parkedFrom.remove(hwnd);

/// Whether windows hide by [parkWindow] (else `SW_HIDE`, see the library's
/// note).
bool get parksWindows => (Platform.environment['CTS_WEBVIEW_HIDE'] ?? '').toLowerCase() != 'hide';

/// A hidden window is made off every screen at once (the owner saw the
/// chat's window for a second at the first start, before it was parked):
/// `CTS_WEBVIEW_BORN=screen` makes it where Windows puts it, as before.
bool get bornOffScreen => parksWindows && (Platform.environment['CTS_WEBVIEW_BORN'] ?? '').toLowerCase() != 'screen';

/// A point left of every screen for a window [width] logical pixels wide to
/// be made at (room for it at any scaling of the screen, up to 300 %).
(int, int) offScreenPoint(int width) {
  if (!Platform.isWindows) return (0, 0);
  final metric = _u.lookupFunction<_MetricC, _MetricDart>('GetSystemMetrics');
  return (metric(_smXVirtualScreen) - width * 3 - 400, metric(_smYVirtualScreen) + 40);
}

/// Whether [hwnd] is minimised (WebView2 does not draw it then).
bool isMinimized(int hwnd) {
  if (!Platform.isWindows || hwnd == 0 || !parksWindows) return false;
  return _u.lookupFunction<_HwndC, _HwndDart>('IsIconic')(hwnd) != 0;
}

/// Whether [hwnd] is parked now.
bool isParked(int hwnd) => _parkedFrom.containsKey(hwnd);

/// "Hides" [hwnd] while its page keeps drawing: shown, without activation,
/// left of every screen, as a tool window (no taskbar button, not in
/// Alt+Tab). [unparkWindow] puts it back where it was.
void parkWindow(int hwnd) {
  if (!Platform.isWindows || hwnd == 0) return;
  if (!parksWindows) return hideWindow(hwnd);
  final show = _u.lookupFunction<_ShowWindowC, _ShowWindowDart>('ShowWindow');
  final getLong = _u.lookupFunction<_GetLongC, _GetLongDart>('GetWindowLongPtrW');
  final setLong = _u.lookupFunction<_SetLongC, _SetLongDart>('SetWindowLongPtrW');
  final setPos = _u.lookupFunction<_SetPosC, _SetPosDart>('SetWindowPos');
  final metric = _u.lookupFunction<_MetricC, _MetricDart>('GetSystemMetrics');
  final isIconic = _u.lookupFunction<_HwndC, _HwndDart>('IsIconic');
  final rect = calloc<Int32>(4);
  try {
    if (!_parkedFrom.containsKey(hwnd)) {
      // Minimised: back to its normal place first (a minimised window is not drawn).
      if (isIconic(hwnd) != 0) show(hwnd, _swRestore);
      _u.lookupFunction<_GetRectC, _GetRectDart>('GetWindowRect')(hwnd, rect);
      _parkedFrom[hwnd] = (rect[0], rect[1], getLong(hwnd, _gwlExStyle));
    } else {
      _u.lookupFunction<_GetRectC, _GetRectDart>('GetWindowRect')(hwnd, rect);
    }
    final width = rect[2] - rect[0];
    // The taskbar notices a new style only on a window shown anew.
    show(hwnd, _swHide);
    setLong(hwnd, _gwlExStyle, (getLong(hwnd, _gwlExStyle) | _wsExToolWindow) & ~_wsExAppWindow);
    final left = metric(_smXVirtualScreen) - (width > 0 ? width : 1200) - 200;
    setPos(hwnd, 0, left, metric(_smYVirtualScreen), 0, 0, _swpNoSize | _swpNoZOrder | _swpNoActivate);
    show(hwnd, _swShowNoActivate);
  } finally {
    calloc.free(rect);
  }
}

/// Undoes [parkWindow]: the window's style and place as they were (nothing
/// for a window not parked).
void unparkWindow(int hwnd) {
  if (!Platform.isWindows || hwnd == 0) return;
  final from = _parkedFrom.remove(hwnd);
  if (from == null) return;
  final show = _u.lookupFunction<_ShowWindowC, _ShowWindowDart>('ShowWindow');
  final setLong = _u.lookupFunction<_SetLongC, _SetLongDart>('SetWindowLongPtrW');
  final setPos = _u.lookupFunction<_SetPosC, _SetPosDart>('SetWindowPos');
  show(hwnd, _swHide);
  // Its own style as it was (an app window stays one; a tool window too).
  final (x, y, style) = from;
  setLong(hwnd, _gwlExStyle, style);
  // Its old place, when a screen shows it; made off the screens (or that
  // place is gone): in the middle of the work area of the screen with the
  // cursor. Not of all the screens together: between screens of other
  // heights that middle may be on none of them (Codex's review of c85a87e).
  final rect = calloc<Int32>(4);
  final info = calloc<Int32>(10);
  try {
    _u.lookupFunction<_GetRectC, _GetRectDart>('GetWindowRect')(hwnd, rect);
    final width = rect[2] - rect[0];
    final height = rect[3] - rect[1];
    final fromRect = _u.lookupFunction<_MonitorFromRectC, _MonitorFromRectDart>('MonitorFromRect');
    rect
      ..[0] = x
      ..[1] = y
      ..[2] = x + width
      ..[3] = y + height;
    var (left, top) = (x, y);
    if (fromRect(rect, _monitorDefaultToNull) == 0) {
      _u.lookupFunction<_CursorC, _CursorDart>('GetCursorPos')(rect);
      rect
        ..[2] = rect[0] + 1
        ..[3] = rect[1] + 1;
      final monitor = fromRect(rect, _monitorDefaultToPrimary);
      info[0] = 40; // cbSize of MONITORINFO
      if (_u.lookupFunction<_MonitorInfoC, _MonitorInfoDart>('GetMonitorInfoW')(monitor, info) != 0) {
        // rcWork: left, top, right, bottom.
        (left, top) = placeInWork((info[5], info[6], info[7], info[8]), width, height);
      }
    }
    setPos(hwnd, 0, left, top, 0, 0, _swpNoSize | _swpNoZOrder | _swpNoActivate);
  } finally {
    calloc
      ..free(rect)
      ..free(info);
  }
}

/// Where a window [width] × [height] goes in the work area [work] (left,
/// top, right, bottom) of one screen: in its middle, its top left corner on
/// the screen when the window is larger.
(int, int) placeInWork((int, int, int, int) work, int width, int height) {
  final (l, t, r, b) = work;
  final left = l + ((r - l) - width) ~/ 2;
  final top = t + ((b - t) - height) ~/ 2;
  return (left < l ? l : left, top < t ? t : top);
}

/// Chromium switches for every WebView2 this process starts from now on:
/// pages of hidden, minimised or covered windows keep their timers and
/// drawing (a chat writes its answer while the window is hidden).
const webView2Arguments =
    '--disable-background-timer-throttling --disable-backgrounding-occluded-windows '
    '--disable-renderer-backgrounding --disable-features=CalculateNativeWinOcclusion';

var _argumentsSet = false;

/// Sets [webView2Arguments] for the WebView2 environments created after
/// this (`WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS`, read by WebView2 itself).
void setWebView2Arguments() {
  if (!Platform.isWindows || _argumentsSet) return;
  _argumentsSet = true;
  final kernel32 = DynamicLibrary.open('kernel32.dll');
  final setEnv = kernel32.lookupFunction<_SetEnvC, _SetEnvDart>('SetEnvironmentVariableW');
  final name = 'WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS'.toNativeUtf16();
  final value = webView2Arguments.toNativeUtf16();
  try {
    setEnv(name, value);
  } finally {
    malloc
      ..free(name)
      ..free(value);
  }
}

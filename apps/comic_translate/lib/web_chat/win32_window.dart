/// A few calls of Windows for the browser window of the chat sites: show it
/// in front, hide it, and the WebView2 switches that keep a hidden or
/// covered window working (Chromium slows such pages down otherwise). Other
/// systems: nothing.
library;

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

const _swHide = 0;
const _swShowNormal = 1;
const _swRestore = 9;

typedef _ShowWindowC = Int32 Function(IntPtr hwnd, Int32 cmd);
typedef _ShowWindowDart = int Function(int hwnd, int cmd);
typedef _HwndC = Int32 Function(IntPtr hwnd);
typedef _HwndDart = int Function(int hwnd);
typedef _SetEnvC = Int32 Function(Pointer<Utf16> name, Pointer<Utf16> value);
typedef _FindWindowC = IntPtr Function(Pointer<Utf16> cls, Pointer<Utf16> title);
typedef _FindWindowDart = int Function(Pointer<Utf16> cls, Pointer<Utf16> title);
typedef _GetRectC = Int32 Function(IntPtr hwnd, Pointer<Int32> rect);
typedef _GetRectDart = int Function(int hwnd, Pointer<Int32> rect);
typedef _SetPosC = Int32 Function(IntPtr hwnd, IntPtr after, Int32 x, Int32 y, Int32 w, Int32 h, Uint32 flags);
typedef _SetPosDart = int Function(int hwnd, int after, int x, int y, int w, int h, int flags);
typedef _PostC = Int32 Function(IntPtr hwnd, Uint32 msg, IntPtr w, IntPtr l);
typedef _PostDart = int Function(int hwnd, int msg, int w, int l);
typedef _SetEnvDart = int Function(Pointer<Utf16> name, Pointer<Utf16> value);

DynamicLibrary? _user32;
DynamicLibrary get _u => _user32 ??= DynamicLibrary.open('user32.dll');

/// Shows the window [hwnd] and puts it in front.
void showWindowInFront(int hwnd) {
  if (!Platform.isWindows || hwnd == 0) return;
  final show = _u.lookupFunction<_ShowWindowC, _ShowWindowDart>('ShowWindow');
  final isIconic = _u.lookupFunction<_HwndC, _HwndDart>('IsIconic');
  show(hwnd, isIconic(hwnd) != 0 ? _swRestore : _swShowNormal);
  _u.lookupFunction<_HwndC, _HwndDart>('SetForegroundWindow')(hwnd);
}

/// Hides the window [hwnd] (it stays open; [showWindowInFront] brings it back).
void hideWindow(int hwnd) {
  if (!Platform.isWindows || hwnd == 0) return;
  _u.lookupFunction<_ShowWindowC, _ShowWindowDart>('ShowWindow')(hwnd, _swHide);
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

const _swpNoZOrder = 0x0004;
const _swpNoActivate = 0x0010;
const _wmNull = 0x0000;

/// Nudges our top-level window titled [title] the way dragging it does
/// (one pixel wider and back, a message to wake it), [activate]: also in
/// front. The first WebView2 window of the program sometimes stays dark,
/// its creation not finishing, until the user moves it (2026-12-04): this
/// does the same while the creation waits. Returns whether the window was
/// found. Other systems: nothing.
bool nudgeWindowTitled(String title, {bool activate = false}) {
  if (!Platform.isWindows) return false;
  final name = title.toNativeUtf16();
  final rect = calloc<Int32>(4);
  try {
    final hwnd = _u.lookupFunction<_FindWindowC, _FindWindowDart>('FindWindowW')(nullptr, name);
    if (hwnd == 0) return false;
    if (_u.lookupFunction<_GetRectC, _GetRectDart>('GetWindowRect')(hwnd, rect) == 0) return false;
    final x = rect[0], y = rect[1], w = rect[2] - rect[0], h = rect[3] - rect[1];
    final setPos = _u.lookupFunction<_SetPosC, _SetPosDart>('SetWindowPos');
    final flags = _swpNoZOrder | (activate ? 0 : _swpNoActivate);
    setPos(hwnd, 0, x, y, w + 1, h, flags);
    setPos(hwnd, 0, x, y, w, h, flags);
    _u.lookupFunction<_PostC, _PostDart>('PostMessageW')(hwnd, _wmNull, 0, 0);
    if (activate) _u.lookupFunction<_HwndC, _HwndDart>('SetForegroundWindow')(hwnd);
    return true;
  } finally {
    calloc
      ..free(name)
      ..free(rect);
  }
}

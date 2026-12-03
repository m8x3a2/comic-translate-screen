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

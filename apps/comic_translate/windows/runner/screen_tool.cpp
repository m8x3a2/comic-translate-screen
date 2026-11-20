#include "screen_tool.h"

#include <dwmapi.h>
#include <windowsx.h>
#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <string>
#include <vector>

namespace {

using flutter::EncodableMap;
using flutter::EncodableValue;

constexpr wchar_t kOverlayClass[] = L"COMIC_TRANSLATE_SCREEN_OVERLAY";
constexpr wchar_t kWidgetClass[] = L"COMIC_TRANSLATE_SCREEN_WIDGET";

// Every 0.7 s, while the Screen Translator is on, its windows go on top again.
constexpr UINT_PTR kTopTimer = 0x5C7;

// While an area is chosen: Esc and Enter as hot keys (ids for Dart).
constexpr int kEscKey = 10;
constexpr int kEnterKey = 11;

#ifndef WDA_EXCLUDEFROMCAPTURE
#define WDA_EXCLUDEFROMCAPTURE 0x00000011
#endif

// Hot keys: Alt+Q (once), Alt+W (watch), Alt+R (again), Alt+X (clear all),
// Alt+E (several frames).
constexpr struct {
  int id;
  UINT key;
} kHotKeys[] = {{1, 'Q'}, {2, 'W'}, {3, 'R'}, {4, 'X'}, {5, 'E'}};

const EncodableValue* Get(const EncodableMap& map, const char* key) {
  auto it = map.find(EncodableValue(key));
  return it == map.end() ? nullptr : &it->second;
}

int GetInt(const EncodableMap& map, const char* key, int fallback = 0) {
  const EncodableValue* v = Get(map, key);
  if (v == nullptr) return fallback;
  if (const auto* i = std::get_if<int32_t>(v)) return *i;
  if (const auto* l = std::get_if<int64_t>(v)) return static_cast<int>(*l);
  if (const auto* d = std::get_if<double>(v)) return static_cast<int>(*d);
  return fallback;
}

RECT GetRect(const EncodableMap& map) {
  const int x = GetInt(map, "x"), y = GetInt(map, "y");
  return RECT{x, y, x + GetInt(map, "w"), y + GetInt(map, "h")};
}

EncodableMap RectMap(const RECT& r) {
  return EncodableMap{{EncodableValue("x"), EncodableValue(static_cast<int>(r.left))},
                      {EncodableValue("y"), EncodableValue(static_cast<int>(r.top))},
                      {EncodableValue("w"), EncodableValue(static_cast<int>(r.right - r.left))},
                      {EncodableValue("h"), EncodableValue(static_cast<int>(r.bottom - r.top))}};
}

void RegisterOverlayClass() {
  static bool done = false;
  if (done) return;
  WNDCLASSEXW wc{};
  wc.cbSize = sizeof(wc);
  wc.lpfnWndProc = DefWindowProcW;
  wc.hInstance = GetModuleHandle(nullptr);
  wc.hCursor = LoadCursor(nullptr, IDC_ARROW);
  wc.lpszClassName = kOverlayClass;
  RegisterClassExW(&wc);
  WNDCLASSEXW widget = wc;
  widget.lpfnWndProc = ScreenTool::WidgetProc;
  widget.hCursor = LoadCursor(nullptr, IDC_HAND);
  widget.lpszClassName = kWidgetClass;
  RegisterClassExW(&widget);
  done = true;
}

}  // namespace

ScreenTool::ScreenTool(HWND main_window, flutter::BinaryMessenger* messenger)
    : main_(main_window) {
  channel_ = std::make_unique<flutter::MethodChannel<EncodableValue>>(
      messenger, "comic_translate/screen",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler(
      [this](const flutter::MethodCall<EncodableValue>& call,
             std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
        HandleCall(call, std::move(result));
      });
}

ScreenTool::~ScreenTool() {
  SetHotKeys(false);
  RemoveAllOverlays();
  channel_ = nullptr;
}

std::optional<LRESULT> ScreenTool::HandleMessage(HWND hwnd, UINT message,
                                                 WPARAM wparam, LPARAM lparam) {
  switch (message) {
    case WM_TIMER:
      if (wparam == kTopTimer) {
        KeepOnTop();
        return 0;
      }
      break;
    case WM_HOTKEY:
      if (channel_) {
        channel_->InvokeMethod("hotKey", std::make_unique<EncodableValue>(
                                             static_cast<int>(wparam)));
      }
      return 0;
    case WM_GETMINMAXINFO:
      if (active()) {
        // The ball is small: no minimum size of the program window.
        auto* info = reinterpret_cast<MINMAXINFO*>(lparam);
        info->ptMinTrackSize.x = 1;
        info->ptMinTrackSize.y = 1;
        return 0;
      }
      break;
  }
  return std::nullopt;
}

void ScreenTool::HandleCall(
    const flutter::MethodCall<EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<EncodableValue>> result) {
  const auto& name = call.method_name();
  const auto* args = std::get_if<EncodableMap>(call.arguments());
  static const EncodableMap kEmpty;
  const EncodableMap& a = args != nullptr ? *args : kEmpty;

  if (name == "monitor") {
    std::optional<POINT> point;
    if (Get(a, "x") != nullptr) point = POINT{GetInt(a, "x"), GetInt(a, "y")};
    result->Success(MonitorAt(point));
  } else if (name == "capture") {
    const RECT r = GetRect(a);
    auto pixels = Capture(r.left, r.top, r.right - r.left, r.bottom - r.top);
    if (!pixels) {
      result->Error("capture_failed", "The screen could not be read.");
      return;
    }
    result->Success(EncodableValue(EncodableMap{
        {EncodableValue("w"), EncodableValue(static_cast<int>(r.right - r.left))},
        {EncodableValue("h"), EncodableValue(static_cast<int>(r.bottom - r.top))},
        {EncodableValue("bgra"), EncodableValue(std::move(*pixels))}}));
  } else if (name == "setMode") {
    const auto* mode = Get(a, "mode");
    const std::string* m = mode ? std::get_if<std::string>(mode) : nullptr;
    if (m == nullptr) {
      result->Error("bad_args", "setMode expects a mode");
      return;
    }
    const auto* minimized = Get(a, "minimized");
    SetMode(*m == "small" ? Mode::kSmall : *m == "cover" ? Mode::kCover : Mode::kNormal,
            GetRect(a), GetInt(a, "radius"),
            minimized == nullptr || std::get_if<bool>(minimized) == nullptr ? -1
                                                                             : *std::get_if<bool>(minimized) ? 1 : 0);
    RECT now{};
    GetWindowRect(main_, &now);
    result->Success(EncodableValue(RectMap(now)));
  } else if (name == "drag") {
    // Windows moves the window with the mouse (the ball is dragged); the
    // call returns when the button is released.
    ReleaseCapture();
    SendMessage(main_, WM_NCLBUTTONDOWN, HTCAPTION, 0);
    RECT now{};
    GetWindowRect(main_, &now);
    result->Success(EncodableValue(RectMap(now)));
  } else if (name == "windowRect") {
    RECT now{};
    GetWindowRect(main_, &now);
    result->Success(EncodableValue(RectMap(now)));
  } else if (name == "overlay") {
    const auto* pixels = Get(a, "rgba");
    const auto* bytes = pixels ? std::get_if<std::vector<uint8_t>>(pixels) : nullptr;
    const RECT r = GetRect(a);
    if (bytes == nullptr || r.right <= r.left || r.bottom <= r.top ||
        bytes->size() != static_cast<size_t>(r.right - r.left) * (r.bottom - r.top) * 4) {
      result->Error("bad_args", "overlay expects id, x, y, w, h and w*h*4 rgba bytes");
      return;
    }
    const auto* interactive = Get(a, "interactive");
    const bool takes_mouse = interactive != nullptr && std::get_if<bool>(interactive) != nullptr &&
                             *std::get_if<bool>(interactive);
    result->Success(EncodableValue(ShowOverlay(GetInt(a, "id"), r, *bytes, takes_mouse)));
  } else if (name == "overlayShown") {
    const auto* v = Get(a, "visible");
    SetOverlayVisible(GetInt(a, "id"), v == nullptr || std::get_if<bool>(v) == nullptr || *std::get_if<bool>(v));
    result->Success();
  } else if (name == "dragOverlay") {
    auto it = overlays_.find(GetInt(a, "id"));
    if (it == overlays_.end() || !IsWindow(it->second)) {
      result->Error("no_window", "No such window");
      return;
    }
    // Windows moves it with the mouse; the call returns when released.
    ReleaseCapture();
    SendMessage(it->second, WM_NCLBUTTONDOWN, HTCAPTION, 0);
    RECT now{};
    GetWindowRect(it->second, &now);
    result->Success(EncodableValue(RectMap(now)));
  } else if (name == "hideMain") {
    if (active()) ShowWindow(main_, SW_HIDE);
    result->Success();
  } else if (name == "removeOverlay") {
    RemoveOverlay(GetInt(a, "id"));
    result->Success();
  } else if (name == "removeAllOverlays") {
    RemoveAllOverlays();
    result->Success();
  } else if (name == "overlaysVisible") {
    const auto* v = std::get_if<bool>(call.arguments());
    SetOverlaysVisible(v == nullptr || *v);
    result->Success();
  } else if (name == "excludeFromCapture") {
    const auto* v = std::get_if<bool>(call.arguments());
    exclude_ = v == nullptr || *v;
    if (active()) SetWindowDisplayAffinity(main_, Affinity());
    for (auto& [id, hwnd] : overlays_) {
      excluded_[id] = exclude_ && SetWindowDisplayAffinity(hwnd, Affinity()) != 0;
      if (!exclude_) SetWindowDisplayAffinity(hwnd, WDA_NONE);
    }
    result->Success();
  } else if (name == "hotKeys") {
    const auto* v = std::get_if<bool>(call.arguments());
    SetHotKeys(v != nullptr && *v);
    result->Success(EncodableValue(hot_keys_));
  } else {
    result->NotImplemented();
  }
}

EncodableValue ScreenTool::MonitorAt(std::optional<POINT> point) const {
  HMONITOR monitor = point ? MonitorFromPoint(*point, MONITOR_DEFAULTTONEAREST)
                           : MonitorFromWindow(main_, MONITOR_DEFAULTTONEAREST);
  MONITORINFO info{};
  info.cbSize = sizeof(info);
  GetMonitorInfo(monitor, &info);
  UINT dpi_x = 96, dpi_y = 96;
  // GetDpiForMonitor lives in shcore; the window's dpi is the same for the
  // monitor it is on, and per-monitor awareness makes the rest physical.
  HMODULE shcore = LoadLibraryW(L"shcore.dll");
  if (shcore != nullptr) {
    using GetDpiForMonitorFn = HRESULT(WINAPI*)(HMONITOR, int, UINT*, UINT*);
    auto fn = reinterpret_cast<GetDpiForMonitorFn>(GetProcAddress(shcore, "GetDpiForMonitor"));
    if (fn != nullptr) fn(monitor, 0, &dpi_x, &dpi_y);
    FreeLibrary(shcore);
  }
  EncodableMap map = RectMap(info.rcMonitor);
  map[EncodableValue("work")] = EncodableValue(RectMap(info.rcWork));
  map[EncodableValue("dpi")] = EncodableValue(static_cast<int>(dpi_x));
  return EncodableValue(map);
}

std::optional<std::vector<uint8_t>> ScreenTool::Capture(int x, int y, int w, int h) const {
  if (w <= 0 || h <= 0) return std::nullopt;
  HDC screen = GetDC(nullptr);
  if (screen == nullptr) return std::nullopt;
  HDC memory = CreateCompatibleDC(screen);
  BITMAPINFO bi{};
  bi.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
  bi.bmiHeader.biWidth = w;
  bi.bmiHeader.biHeight = -h;  // top row first
  bi.bmiHeader.biPlanes = 1;
  bi.bmiHeader.biBitCount = 32;
  bi.bmiHeader.biCompression = BI_RGB;
  void* bits = nullptr;
  HBITMAP bitmap = CreateDIBSection(screen, &bi, DIB_RGB_COLORS, &bits, nullptr, 0);
  std::optional<std::vector<uint8_t>> out;
  if (bitmap != nullptr && bits != nullptr) {
    HGDIOBJ old = SelectObject(memory, bitmap);
    // CAPTUREBLT: layered windows of other programs are in the picture; ours
    // are kept out by their display affinity.
    if (BitBlt(memory, 0, 0, w, h, screen, x, y, SRCCOPY | CAPTUREBLT)) {
      GdiFlush();
      const auto* p = static_cast<const uint8_t*>(bits);
      out = std::vector<uint8_t>(p, p + static_cast<size_t>(w) * h * 4);
    }
    SelectObject(memory, old);
    DeleteObject(bitmap);
  }
  DeleteDC(memory);
  ReleaseDC(nullptr, screen);
  return out;
}

void ScreenTool::SetMode(Mode mode, const RECT& rect, int corner_radius, int minimized) {
  if (mode == Mode::kNormal) {
    if (mode_ == Mode::kNormal) return;
    if (mode_ == Mode::kCover) {
      UnregisterHotKey(main_, kEscKey);
      UnregisterHotKey(main_, kEnterKey);
    }
    mode_ = Mode::kNormal;
    // The timer keeps running: the ball and the translations stay above the
    // program window opened beside the Screen Translator.
    SetWindowRgn(main_, nullptr, FALSE);
    SetWindowDisplayAffinity(main_, WDA_NONE);
    ShowWindow(main_, SW_HIDE);
    SetWindowLong(main_, GWL_STYLE, saved_style_);
    SetWindowLong(main_, GWL_EXSTYLE, saved_ex_style_);
    const RECT& r = saved_rect_;
    SetWindowPos(main_, HWND_NOTOPMOST, r.left, r.top, r.right - r.left, r.bottom - r.top,
                 SWP_FRAMECHANGED);
    if (minimized == 1 || (minimized == -1 && was_minimized_)) {
      // Frames were just chosen over a game: the program window waits on the
      // taskbar instead of covering what the frames read.
      WINDOWPLACEMENT place{};
      place.length = sizeof(place);
      GetWindowPlacement(main_, &place);
      place.showCmd = SW_SHOWMINNOACTIVE;
      place.flags = was_maximized_ ? WPF_RESTORETOMAXIMIZED : 0;
      SetWindowPlacement(main_, &place);
      return;
    }
    ShowWindow(main_, was_maximized_ ? SW_SHOWMAXIMIZED : SW_SHOW);
    SetForegroundWindow(main_);
    return;
  }
  if (mode_ == Mode::kNormal) {
    // A minimized window reports -32000: its normal place is kept instead.
    WINDOWPLACEMENT place{};
    place.length = sizeof(place);
    GetWindowPlacement(main_, &place);
    was_minimized_ = IsIconic(main_) != 0;
    was_maximized_ = was_minimized_ ? (place.flags & WPF_RESTORETOMAXIMIZED) != 0 : IsZoomed(main_) != 0;
    if (was_maximized_ && !was_minimized_) ShowWindow(main_, SW_RESTORE);
    if (was_minimized_) {
      ShowWindow(main_, SW_HIDE);
      place.showCmd = SW_HIDE;
      place.flags = 0;
      SetWindowPlacement(main_, &place);
      // Still minimized: restored for a moment (it is hidden right after).
      if (IsIconic(main_)) ShowWindow(main_, SW_SHOWNOACTIVATE);
    }
    saved_style_ = GetWindowLong(main_, GWL_STYLE);
    saved_ex_style_ = GetWindowLong(main_, GWL_EXSTYLE);
    GetWindowRect(main_, &saved_rect_);
    // Off the taskbar (a tool window), no frame, above everything.
    ShowWindow(main_, SW_HIDE);
    SetWindowLong(main_, GWL_STYLE, (saved_style_ & ~(WS_OVERLAPPEDWINDOW)) | WS_POPUP);
    SetWindowLong(main_, GWL_EXSTYLE, (saved_ex_style_ & ~WS_EX_APPWINDOW) | WS_EX_TOOLWINDOW);
    // Our own windows never get into screen pictures.
    SetWindowDisplayAffinity(main_, Affinity());
  }
  // Choosing: Esc and Enter reach the chooser even when Windows did not give
  // it the keyboard (it may refuse to bring a window forward).
  if (mode == Mode::kCover && mode_ != Mode::kCover) {
    RegisterHotKey(main_, kEscKey, MOD_NOREPEAT, VK_ESCAPE);
    RegisterHotKey(main_, kEnterKey, MOD_NOREPEAT, VK_RETURN);
  } else if (mode != Mode::kCover && mode_ == Mode::kCover) {
    UnregisterHotKey(main_, kEscKey);
    UnregisterHotKey(main_, kEnterKey);
  }
  mode_ = mode;
  SetTimer(main_, kTopTimer, 700, nullptr);
  const int w = rect.right - rect.left, h = rect.bottom - rect.top;
  SetWindowPos(main_, HWND_TOPMOST, rect.left, rect.top, w, h, SWP_FRAMECHANGED | SWP_SHOWWINDOW);
  if (corner_radius > 0) {
    SetWindowRgn(main_, CreateRoundRectRgn(0, 0, w + 1, h + 1, corner_radius * 2, corner_radius * 2), TRUE);
  } else {
    SetWindowRgn(main_, nullptr, TRUE);
  }
  if (mode == Mode::kCover) SetForegroundWindow(main_);
}

bool ScreenTool::ShowOverlay(int id, const RECT& rect, const std::vector<uint8_t>& rgba, bool interactive) {
  RegisterOverlayClass();
  const int w = rect.right - rect.left, h = rect.bottom - rect.top;
  HWND hwnd = nullptr;
  auto it = overlays_.find(id);
  if (it != overlays_.end() && IsWindow(it->second)) {
    hwnd = it->second;
  } else {
    // See-through for the mouse (WS_EX_TRANSPARENT), never active, not on
    // the taskbar, above other windows.
    hwnd = CreateWindowExW(WS_EX_LAYERED | (interactive ? 0 : WS_EX_TRANSPARENT) | WS_EX_TOPMOST |
                               WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE,
                           interactive ? kWidgetClass : kOverlayClass, L"", WS_POPUP, rect.left, rect.top, w,
                           h, nullptr, nullptr, GetModuleHandle(nullptr), nullptr);
    if (hwnd == nullptr) return false;
    overlays_[id] = hwnd;
    if (interactive) {
      SetWindowLongPtr(hwnd, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(this));
      widget_ids_[hwnd] = id;
    }
    excluded_[id] = exclude_ && SetWindowDisplayAffinity(hwnd, Affinity()) != 0;
  }
  HDC screen = GetDC(nullptr);
  HDC memory = CreateCompatibleDC(screen);
  BITMAPINFO bi{};
  bi.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
  bi.bmiHeader.biWidth = w;
  bi.bmiHeader.biHeight = -h;
  bi.bmiHeader.biPlanes = 1;
  bi.bmiHeader.biBitCount = 32;
  bi.bmiHeader.biCompression = BI_RGB;
  void* bits = nullptr;
  HBITMAP bitmap = CreateDIBSection(screen, &bi, DIB_RGB_COLORS, &bits, nullptr, 0);
  if (bitmap != nullptr && bits != nullptr) {
    // Premultiplied RGBA from Dart to the BGRA layered windows want.
    auto* dst = static_cast<uint8_t*>(bits);
    const size_t n = static_cast<size_t>(w) * h;
    for (size_t i = 0; i < n; ++i) {
      dst[i * 4 + 0] = rgba[i * 4 + 2];
      dst[i * 4 + 1] = rgba[i * 4 + 1];
      dst[i * 4 + 2] = rgba[i * 4 + 0];
      dst[i * 4 + 3] = rgba[i * 4 + 3];
    }
    HGDIOBJ old = SelectObject(memory, bitmap);
    POINT position{rect.left, rect.top};
    SIZE size{w, h};
    POINT source{0, 0};
    BLENDFUNCTION blend{AC_SRC_OVER, 0, 255, AC_SRC_ALPHA};
    UpdateLayeredWindow(hwnd, screen, &position, &size, memory, &source, 0, &blend, ULW_ALPHA);
    SelectObject(memory, old);
    DeleteObject(bitmap);
  }
  DeleteDC(memory);
  ReleaseDC(nullptr, screen);
  if ((overlays_visible_ || widget_ids_.count(hwnd) > 0) && !hidden_[id]) {
    SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0,
                 SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
    // The ball / panel stays above the translations.
    if (active()) {
      SetWindowPos(main_, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
    }
  }
  return excluded_[id];
}

void ScreenTool::RemoveOverlay(int id) {
  auto it = overlays_.find(id);
  if (it == overlays_.end()) return;
  widget_ids_.erase(it->second);
  if (IsWindow(it->second)) DestroyWindow(it->second);
  overlays_.erase(it);
  excluded_.erase(id);
  hidden_.erase(id);
}

void ScreenTool::SetOverlayVisible(int id, bool visible) {
  hidden_[id] = !visible;
  auto it = overlays_.find(id);
  if (it == overlays_.end() || !IsWindow(it->second)) return;
  const bool show = visible && (overlays_visible_ || widget_ids_.count(it->second) > 0);
  ShowWindow(it->second, show ? SW_SHOWNOACTIVATE : SW_HIDE);
}

LRESULT CALLBACK ScreenTool::WidgetProc(HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam) {
  auto* self = reinterpret_cast<ScreenTool*>(GetWindowLongPtr(hwnd, GWLP_USERDATA));
  switch (message) {
    case WM_MOUSEACTIVATE:
      // A click on the ball must not take the keyboard from the game.
      return MA_NOACTIVATE;
    case WM_LBUTTONDOWN:
      SetCapture(hwnd);
      if (self) self->WidgetEvent(hwnd, "down", lparam);
      return 0;
    case WM_MOUSEMOVE:
      if (self && (wparam & MK_LBUTTON) != 0) self->WidgetEvent(hwnd, "move", lparam);
      return 0;
    case WM_LBUTTONUP:
      ReleaseCapture();
      if (self) self->WidgetEvent(hwnd, "up", lparam);
      return 0;
    case WM_RBUTTONUP:
      if (self) self->WidgetEvent(hwnd, "right", lparam);
      return 0;
  }
  return DefWindowProcW(hwnd, message, wparam, lparam);
}

void ScreenTool::WidgetEvent(HWND hwnd, const char* kind, LPARAM lparam) {
  auto it = widget_ids_.find(hwnd);
  if (it == widget_ids_.end() || !channel_) return;
  channel_->InvokeMethod(
      "widget", std::make_unique<EncodableValue>(EncodableMap{
                    {EncodableValue("id"), EncodableValue(it->second)},
                    {EncodableValue("event"), EncodableValue(std::string(kind))},
                    {EncodableValue("x"), EncodableValue(static_cast<int>(GET_X_LPARAM(lparam)))},
                    {EncodableValue("y"), EncodableValue(static_cast<int>(GET_Y_LPARAM(lparam)))}}));
}

void ScreenTool::RemoveAllOverlays() {
  for (auto& [id, hwnd] : overlays_) {
    if (IsWindow(hwnd)) DestroyWindow(hwnd);
  }
  overlays_.clear();
  excluded_.clear();
  widget_ids_.clear();
  hidden_.clear();
}

void ScreenTool::SetOverlaysVisible(bool visible) {
  overlays_visible_ = visible;
  for (auto& [id, hwnd] : overlays_) {
    // The ball and the buttons of the frames stay; hidden ones stay hidden.
    if (!IsWindow(hwnd) || widget_ids_.count(hwnd) > 0 || hidden_[id]) continue;
    ShowWindow(hwnd, visible ? SW_SHOWNOACTIVATE : SW_HIDE);
  }
  // Hidden before the screen is pictured: wait until the screen shows it.
  if (!visible && !overlays_.empty()) DwmFlush();
}

void ScreenTool::SetHotKeys(bool on) {
  if (on == hot_keys_) return;
  for (const auto& k : kHotKeys) {
    if (on) {
      RegisterHotKey(main_, k.id, MOD_ALT | MOD_NOREPEAT, k.key);
    } else {
      UnregisterHotKey(main_, k.id);
    }
  }
  hot_keys_ = on;
}

void ScreenTool::KeepOnTop() {
  const UINT flags = SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_NOOWNERZORDER;
  if (overlays_visible_) {
    for (auto& [id, hwnd] : overlays_) {
      if (IsWindow(hwnd) && IsWindowVisible(hwnd)) SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0, flags);
    }
  }
  if (active()) SetWindowPos(main_, HWND_TOPMOST, 0, 0, 0, 0, flags);
}

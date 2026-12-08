#include "screen_tool.h"

#include <dwmapi.h>
#include <windowsx.h>
#include <flutter/standard_method_codec.h>

#include <algorithm>
#include <string>
#include <vector>

namespace {

using flutter::EncodableList;
using flutter::EncodableMap;
using flutter::EncodableValue;

constexpr wchar_t kOverlayClass[] = L"COMIC_TRANSLATE_SCREEN_OVERLAY";
constexpr wchar_t kWidgetClass[] = L"COMIC_TRANSLATE_SCREEN_WIDGET";
constexpr wchar_t kChooserClass[] = L"COMIC_TRANSLATE_SCREEN_CHOOSER";
constexpr wchar_t kDragOutlineClass[] = L"COMIC_TRANSLATE_SCREEN_DRAG_OUTLINE";

// Every 0.7 s, while the Screen Translator is on, its windows go on top again.
constexpr UINT_PTR kTopTimer = 0x5C7;

// Esc (the menu is open, or frames are chosen) and Enter (several frames are
// chosen) as hot keys: Windows may refuse to give our windows the keyboard.
constexpr int kEscKey = 10;
constexpr int kEnterKey = 11;

// A click outside the menu, posted by the mouse hook to the main window.
constexpr UINT kOutsideMessage = WM_APP + 0x5C7;

// The only instance (the mouse hook has no pointer of its own).
ScreenTool* g_tool = nullptr;

#ifndef WDA_EXCLUDEFROMCAPTURE
#define WDA_EXCLUDEFROMCAPTURE 0x00000011
#endif

#ifndef DWMWA_CLOAK
#define DWMWA_CLOAK 13
#endif

// DWMWA_TRANSITIONS_FORCEDISABLED: no fading and zooming when a window is
// shown, hidden or destroyed.
constexpr DWORD kNoTransitions = 3;

// The keys of before (an old Dart half sends just "on"): Alt+Q (once), Alt+W
// (watch), Alt+R (again), Alt+X (clear all), Alt+E (several frames).
constexpr struct {
  int id;
  UINT key;
} kDefaultHotKeys[] = {{1, 'Q'}, {2, 'W'}, {3, 'R'}, {4, 'X'}, {5, 'E'}};

// Windows does not animate [hwnd] (the menu folding into the ball and the
// chooser going away flashed a shrinking picture over the screen).
void NoTransitions(HWND hwnd) {
  BOOL disable = TRUE;
  DwmSetWindowAttribute(hwnd, kNoTransitions, &disable, sizeof(disable));
}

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

bool GetBool(const EncodableMap& map, const char* key, bool fallback = false) {
  const EncodableValue* v = Get(map, key);
  const bool* b = v == nullptr ? nullptr : std::get_if<bool>(v);
  return b == nullptr ? fallback : *b;
}

std::wstring Wide(const std::string& utf8) {
  if (utf8.empty()) return std::wstring();
  const int n = MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), nullptr, 0);
  std::wstring out(n, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), out.data(), n);
  return out;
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

UINT DpiOf(HMONITOR monitor) {
  UINT dpi_x = 96, dpi_y = 96;
  // GetDpiForMonitor lives in shcore; per-monitor awareness makes the rest
  // physical.
  HMODULE shcore = LoadLibraryW(L"shcore.dll");
  if (shcore != nullptr) {
    using GetDpiForMonitorFn = HRESULT(WINAPI*)(HMONITOR, int, UINT*, UINT*);
    auto fn = reinterpret_cast<GetDpiForMonitorFn>(GetProcAddress(shcore, "GetDpiForMonitor"));
    if (fn != nullptr) fn(monitor, 0, &dpi_x, &dpi_y);
    FreeLibrary(shcore);
  }
  return dpi_x;
}

void RegisterClasses() {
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
  WNDCLASSEXW chooser = wc;
  chooser.lpfnWndProc = ScreenTool::ChooserProc;
  chooser.hCursor = LoadCursor(nullptr, IDC_CROSS);
  chooser.lpszClassName = kChooserClass;
  RegisterClassExW(&chooser);
  WNDCLASSEXW outline = wc;
  outline.lpszClassName = kDragOutlineClass;
  outline.hbrBackground = CreateSolidBrush(RGB(255, 193, 7));
  if (!RegisterClassExW(&outline)) DeleteObject(outline.hbrBackground);
  done = true;
}

// A window shaped like the border of the frame. Its centre is transparent
// without allocating a bitmap the size of the selected area.
HWND CreateDragOutline(const RECT& frame, HWND widget, DWORD affinity) {
  const int width = frame.right - frame.left, height = frame.bottom - frame.top;
  if (width <= 0 || height <= 0) return nullptr;
  HWND outline = CreateWindowExW(
      WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE,
      kDragOutlineClass, L"", WS_POPUP, frame.left, frame.top, width, height,
      nullptr, nullptr, GetModuleHandle(nullptr), nullptr);
  if (outline == nullptr) return nullptr;
  const int border = std::clamp(MulDiv(2, GetDpiForWindow(widget), 96), 1, std::max(1, std::min(width, height) / 2));
  HRGN ring = CreateRectRgn(0, 0, width, height);
  HRGN centre = CreateRectRgn(border, border, std::max(border, width - border), std::max(border, height - border));
  const bool shaped = ring != nullptr && centre != nullptr &&
                      CombineRgn(ring, ring, centre, RGN_DIFF) != ERROR &&
                      SetWindowRgn(outline, ring, FALSE) != 0;
  if (centre != nullptr) DeleteObject(centre);
  if (!shaped) {
    if (ring != nullptr) DeleteObject(ring);
    DestroyWindow(outline);
    return nullptr;
  }
  NoTransitions(outline);
  SetWindowDisplayAffinity(outline, affinity);
  SetLayeredWindowAttributes(outline, 0, 255, LWA_ALPHA);
  SetWindowPos(outline, HWND_TOPMOST, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
  UpdateWindow(outline);
  return outline;
}

RECT Normalized(POINT a, POINT b) {
  return RECT{std::min(a.x, b.x), std::min(a.y, b.y), std::max(a.x, b.x), std::max(a.y, b.y)};
}

// A bitmap of the size of the screen DC, selected into a new memory DC.
void MakeBuffer(HDC screen, int w, int h, HDC* dc, HBITMAP* bitmap) {
  *dc = CreateCompatibleDC(screen);
  *bitmap = CreateCompatibleBitmap(screen, w, h);
  SelectObject(*dc, *bitmap);
}

void FreeBuffer(HDC* dc, HBITMAP* bitmap) {
  if (*dc != nullptr) DeleteDC(*dc);
  if (*bitmap != nullptr) DeleteObject(*bitmap);
  *dc = nullptr;
  *bitmap = nullptr;
}

}  // namespace

ScreenTool::ScreenTool(HWND main_window, flutter::BinaryMessenger* messenger)
    : main_(main_window) {
  g_tool = this;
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
  SetHotKeys({});
  WatchOutside(-1);
  CloseChooser();
  escape_for_dart_ = false;
  UpdateKeys();
  RemoveAllOverlays();
  KillTimer(main_, kTopTimer);
  channel_ = nullptr;
  if (g_tool == this) g_tool = nullptr;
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
      // Esc / Enter while frames are chosen: the chooser's own.
      if (chooser_.hwnd != nullptr && (wparam == kEscKey || wparam == kEnterKey)) {
        if (wparam == kEscKey) {
          ChooserEvent("cancel");
        } else if (chooser_.multi) {
          ChooserEvent("done");
        }
        return 0;
      }
      if (channel_) {
        channel_->InvokeMethod("hotKey", std::make_unique<EncodableValue>(
                                             static_cast<int>(wparam)));
      }
      return 0;
    case kOutsideMessage:
      if (outside_id_ >= 0 && channel_) {
        channel_->InvokeMethod(
            "widget", std::make_unique<EncodableValue>(EncodableMap{
                          {EncodableValue("id"), EncodableValue(outside_id_)},
                          {EncodableValue("event"), EncodableValue(std::string("outside"))},
                          {EncodableValue("x"), EncodableValue(0)},
                          {EncodableValue("y"), EncodableValue(0)}}));
      }
      return 0;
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
  } else if (name == "active") {
    const auto* v = std::get_if<bool>(call.arguments());
    SetActive(v != nullptr && *v);
    result->Success();
  } else if (name == "program") {
    ShowProgram(GetBool(a, "show", true));
    result->Success();
  } else if (name == "overlay") {
    const auto* pixels = Get(a, "rgba");
    const auto* bytes = pixels ? std::get_if<std::vector<uint8_t>>(pixels) : nullptr;
    const RECT r = GetRect(a);
    if (bytes == nullptr || r.right <= r.left || r.bottom <= r.top ||
        bytes->size() != static_cast<size_t>(r.right - r.left) * (r.bottom - r.top) * 4) {
      result->Error("bad_args", "overlay expects id, x, y, w, h and w*h*4 rgba bytes");
      return;
    }
    result->Success(EncodableValue(ShowOverlay(GetInt(a, "id"), r, *bytes, GetBool(a, "interactive"))));
  } else if (name == "overlayShown") {
    SetOverlayVisible(GetInt(a, "id"), GetBool(a, "visible", true));
    result->Success();
  } else if (name == "dragOverlay") {
    auto it = overlays_.find(GetInt(a, "id"));
    if (it == overlays_.end() || !IsWindow(it->second)) {
      result->Error("no_window", "No such window");
      return;
    }
    if (drag_outline_) {
      result->Error("drag_in_progress", "A frame is already being moved.");
      return;
    }
    const HWND widget = it->second;
    RECT start{};
    if (!GetWindowRect(widget, &start)) {
      result->Error("no_window", "The window position could not be read.");
      return;
    }
    const auto* value = Get(a, "frame");
    const auto* frame_args = value ? std::get_if<EncodableMap>(value) : nullptr;
    RECT frame{};
    if (frame_args != nullptr) {
      frame = GetRect(*frame_args);
      if (HWND outline = CreateDragOutline(frame, widget, Affinity())) {
        drag_outline_ = DragOutline{widget, outline, {frame.left - start.left, frame.top - start.top}};
      }
    }
    // Windows moves it with the mouse; the call returns when released.
    ReleaseCapture();
    SendMessage(widget, WM_NCLBUTTONDOWN, HTCAPTION, 0);
    if (drag_outline_) {
      DestroyWindow(drag_outline_->outline);
      drag_outline_.reset();
    }
    RECT now{};
    if (!GetWindowRect(widget, &now)) {
      result->Error("no_window", "The moved window was closed.");
      return;
    }
    if (frame_args != nullptr) {
      OffsetRect(&frame, now.left - start.left, now.top - start.top);
      now = frame;
    }
    result->Success(EncodableValue(RectMap(now)));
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
  } else if (name == "overlaysHiddenIn") {
    EncodableList hid;
    for (const int id : HideOverlaysIn(GetRect(a))) hid.push_back(EncodableValue(id));
    result->Success(EncodableValue(std::move(hid)));
  } else if (name == "overlaysHiddenInEnd") {
    EndHideOverlaysIn();
    result->Success();
  } else if (name == "excludeFromCapture") {
    const auto* v = std::get_if<bool>(call.arguments());
    exclude_ = v == nullptr || *v;
    for (auto& [id, hwnd] : overlays_) {
      excluded_[id] = exclude_ && SetWindowDisplayAffinity(hwnd, Affinity()) != 0;
      if (!exclude_) SetWindowDisplayAffinity(hwnd, WDA_NONE);
    }
    result->Success();
  } else if (name == "hotKeys") {
    // The keys of the settings: [{id, mods, vk}, ...]; none: off.
    std::vector<HotKey> keys;
    if (const auto* list = std::get_if<EncodableList>(call.arguments())) {
      for (const auto& item : *list) {
        const auto* m = std::get_if<EncodableMap>(&item);
        if (m == nullptr) continue;
        keys.push_back(HotKey{GetInt(*m, "id"), static_cast<UINT>(GetInt(*m, "mods")),
                              static_cast<UINT>(GetInt(*m, "vk"))});
      }
    } else if (const auto* on = std::get_if<bool>(call.arguments()); on != nullptr && *on) {
      for (const auto& k : kDefaultHotKeys) keys.push_back(HotKey{k.id, MOD_ALT, k.key});
    }
    EncodableList refused;
    for (const int id : SetHotKeys(keys)) refused.push_back(EncodableValue(id));
    result->Success(EncodableValue(std::move(refused)));
  } else if (name == "outside") {
    WatchOutside(GetInt(a, "id", -1));
    result->Success();
  } else if (name == "escape") {
    const auto* v = std::get_if<bool>(call.arguments());
    SetEscape(v != nullptr && *v);
    result->Success();
  } else if (name == "openChooser") {
    const auto* hint = Get(a, "hint");
    const auto* text = hint ? std::get_if<std::string>(hint) : nullptr;
    auto bounds = OpenChooser(GetBool(a, "multi"), text ? Wide(*text) : std::wstring(), GetInt(a, "bar", -1),
                              GetBool(a, "edit"));
    if (!bounds) {
      result->Error("chooser_failed", "The area chooser could not open.");
      return;
    }
    result->Success(EncodableValue(RectMap(*bounds)));
  } else if (name == "closeChooser") {
    CloseChooser();
    result->Success();
  } else if (name == "setChooserRects") {
    // A step back or forth, or a frame to change brought in (screen pixels;
    // not told back).
    if (chooser_.hwnd != nullptr) {
      chooser_.rects.clear();
      chooser_.held = -1;
      const auto* list = Get(a, "rects");
      const auto* items = list != nullptr ? std::get_if<EncodableList>(list) : nullptr;
      if (items != nullptr) {
        for (const EncodableValue& item : *items) {
          const auto* m = std::get_if<EncodableMap>(&item);
          if (m == nullptr) continue;
          RECT r = GetRect(*m);
          OffsetRect(&r, -chooser_.bounds.left, -chooser_.bounds.top);
          chooser_.rects.push_back(r);
        }
      }
      ChooserInvalidate();
    }
    result->Success();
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
  EncodableMap map = RectMap(info.rcMonitor);
  map[EncodableValue("work")] = EncodableValue(RectMap(info.rcWork));
  map[EncodableValue("dpi")] = EncodableValue(static_cast<int>(DpiOf(monitor)));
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

void ScreenTool::SetActive(bool on) {
  active_ = on;
  if (on) {
    SetTimer(main_, kTopTimer, 700, nullptr);
    return;
  }
  KillTimer(main_, kTopTimer);
  WatchOutside(-1);
  CloseChooser();
  escape_for_dart_ = false;
  UpdateKeys();
  // Turned off while the translations were hidden ("Original", a picture
  // being taken): the next start shows its translations.
  overlays_visible_ = true;
  hidden_in_.reset();
  hidden_in_ids_.clear();
}

void ScreenTool::ShowProgram(bool show) {
  if (!show) {
    ShowWindow(main_, SW_MINIMIZE);
    return;
  }
  ShowWindow(main_, IsIconic(main_) ? SW_RESTORE : SW_SHOW);
  // The click on our window was the last input: Windows lets us come forward.
  SetForegroundWindow(main_);
}

bool ScreenTool::ShowOverlay(int id, const RECT& rect, const std::vector<uint8_t>& rgba, bool interactive) {
  RegisterClasses();
  const int w = rect.right - rect.left, h = rect.bottom - rect.top;
  HWND hwnd = nullptr;
  auto it = overlays_.find(id);
  if (it != overlays_.end() && IsWindow(it->second)) {
    hwnd = it->second;
  } else {
    // See-through for the mouse (WS_EX_TRANSPARENT), never active, not on
    // the taskbar, above other windows. Created hidden: it is shown only
    // after it has its picture.
    hwnd = CreateWindowExW(WS_EX_LAYERED | (interactive ? 0 : WS_EX_TRANSPARENT) | WS_EX_TOPMOST |
                               WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE,
                           interactive ? kWidgetClass : kOverlayClass, L"", WS_POPUP, rect.left, rect.top, w,
                           h, nullptr, nullptr, GetModuleHandle(nullptr), nullptr);
    if (hwnd == nullptr) return false;
    NoTransitions(hwnd);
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
    // Picture, place and size change at once: nothing half-drawn is seen.
    UpdateLayeredWindow(hwnd, screen, &position, &size, memory, &source, 0, &blend, ULW_ALPHA);
    SelectObject(memory, old);
    DeleteObject(bitmap);
  }
  DeleteDC(memory);
  ReleaseDC(nullptr, screen);
  // The ball, the menu and the buttons stay while the translations hide
  // (a translation that takes clicks hides with the others).
  const bool stays = widget_ids_.count(hwnd) > 0 && !IsFrameTranslation(id);
  if ((overlays_visible_ || stays) && !hidden_[id]) {
    if (OverPictured(rect) && id != kCatcherId) {
      // Over the part being pictured: shown once the picture is taken.
      ShowWindow(hwnd, SW_HIDE);
      hidden_in_ids_.insert(id);
    } else {
      Raise(hwnd, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
      UnderChooser(id, hwnd);
    }
  }
  return excluded_[id];
}

bool ScreenTool::IsControl(HWND hwnd) const {
  auto it = widget_ids_.find(hwnd);
  return it != widget_ids_.end() && !IsFrameTranslation(it->second) && it->second != kCatcherId;
}

void ScreenTool::Raise(HWND hwnd, UINT flags) {
  HWND after = HWND_TOPMOST;
  if (!IsControl(hwnd)) {
    // Right under the lowest control shown: a translation sent to the very
    // top covered the menu until the timer raised it again (the owner's video
    // of 2026-12-08: the plate over the menu for a moment, then under it).
    for (HWND w = GetTopWindow(nullptr); w != nullptr; w = GetWindow(w, GW_HWNDNEXT)) {
      if ((GetWindowLongPtr(w, GWL_EXSTYLE) & WS_EX_TOPMOST) == 0) break;
      if (w != hwnd && IsWindowVisible(w) && IsControl(w)) after = w;
    }
  }
  SetWindowPos(hwnd, after, 0, 0, 0, 0, flags);
}

void ScreenTool::UnderChooser(int id, HWND hwnd) {
  if (chooser_.hwnd == nullptr || id == chooser_.bar) return;
  SetWindowPos(hwnd, chooser_.hwnd, 0, 0, 0, 0, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE);
}

void ScreenTool::RemoveOverlay(int id) {
  auto it = overlays_.find(id);
  if (it == overlays_.end()) return;
  widget_ids_.erase(it->second);
  tracking_.erase(it->second);
  if (IsWindow(it->second)) DestroyWindow(it->second);
  overlays_.erase(it);
  excluded_.erase(id);
  hidden_.erase(id);
  hidden_in_ids_.erase(id);
  if (id == outside_id_) WatchOutside(-1);
}

void ScreenTool::SetOverlayVisible(int id, bool visible) {
  hidden_[id] = !visible;
  auto it = overlays_.find(id);
  if (it == overlays_.end() || !IsWindow(it->second)) return;
  const bool stays = widget_ids_.count(it->second) > 0 && !IsFrameTranslation(id);
  const bool show = visible && (overlays_visible_ || stays);
  if (!show) {
    ShowWindow(it->second, SW_HIDE);
    return;
  }
  RECT now{};
  if (id != kCatcherId && GetWindowRect(it->second, &now) && OverPictured(now)) {
    hidden_in_ids_.insert(id);
    return;
  }
  Raise(it->second, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
  UnderChooser(id, it->second);
}

LRESULT CALLBACK ScreenTool::WidgetProc(HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam) {
  auto* self = reinterpret_cast<ScreenTool*>(GetWindowLongPtr(hwnd, GWLP_USERDATA));
  switch (message) {
    case WM_MOVING:
      if (self && lparam && self->drag_outline_ && self->drag_outline_->widget == hwnd) {
        const auto& preview = *self->drag_outline_;
        const auto& rect = *reinterpret_cast<const RECT*>(lparam);
        SetWindowPos(preview.outline, nullptr, rect.left + preview.offset.x, rect.top + preview.offset.y,
                     0, 0, SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE);
      }
      break;
    case WM_MOUSEACTIVATE:
      // A click on the ball must not take the keyboard from the game.
      return MA_NOACTIVATE;
    case WM_LBUTTONDOWN:
      SetCapture(hwnd);
      if (self) self->WidgetEvent(hwnd, "down", GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam));
      return 0;
    case WM_MOUSEMOVE:
      if (self == nullptr) return 0;
      if ((wparam & MK_LBUTTON) != 0) {
        self->WidgetEvent(hwnd, "move", GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam));
      } else {
        if (!self->tracking_[hwnd]) {
          TRACKMOUSEEVENT track{sizeof(track), TME_LEAVE, hwnd, 0};
          self->tracking_[hwnd] = TrackMouseEvent(&track) != 0;
        }
        self->WidgetEvent(hwnd, "hover", GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam));
      }
      return 0;
    case WM_MOUSELEAVE:
      if (self) {
        self->tracking_[hwnd] = false;
        self->WidgetEvent(hwnd, "leave", -1, -1);
      }
      return 0;
    case WM_LBUTTONUP:
      ReleaseCapture();
      if (self) self->WidgetEvent(hwnd, "up", GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam));
      return 0;
    case WM_RBUTTONUP:
      if (self) self->WidgetEvent(hwnd, "right", GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam));
      return 0;
    case WM_MOUSEWHEEL: {
      // Screen coordinates here.
      POINT p{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
      ScreenToClient(hwnd, &p);
      if (self) self->WidgetEvent(hwnd, "wheel", p.x, p.y, GET_WHEEL_DELTA_WPARAM(wparam));
      return 0;
    }
  }
  return DefWindowProcW(hwnd, message, wparam, lparam);
}

void ScreenTool::WidgetEvent(HWND hwnd, const char* kind, int x, int y, int delta) {
  auto it = widget_ids_.find(hwnd);
  if (it == widget_ids_.end() || !channel_) return;
  EncodableMap map{{EncodableValue("id"), EncodableValue(it->second)},
                   {EncodableValue("event"), EncodableValue(std::string(kind))},
                   {EncodableValue("x"), EncodableValue(x)},
                   {EncodableValue("y"), EncodableValue(y)}};
  if (delta != 0) map[EncodableValue("delta")] = EncodableValue(delta);
  channel_->InvokeMethod("widget", std::make_unique<EncodableValue>(std::move(map)));
}

void ScreenTool::RemoveAllOverlays() {
  for (auto& [id, hwnd] : overlays_) {
    if (IsWindow(hwnd)) DestroyWindow(hwnd);
  }
  overlays_.clear();
  excluded_.clear();
  widget_ids_.clear();
  hidden_.clear();
  hidden_in_ids_.clear();
  hidden_in_.reset();
  tracking_.clear();
  WatchOutside(-1);
}

void ScreenTool::SetOverlaysVisible(bool visible) {
  overlays_visible_ = visible;
  if (visible) {
    // Those hidden over the part pictured (the ball and the menu too) back.
    hidden_in_.reset();
    for (const int id : hidden_in_ids_) {
      auto it = overlays_.find(id);
      if (it == overlays_.end() || !IsWindow(it->second) || hidden_[id]) continue;
      Raise(it->second, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
      UnderChooser(id, it->second);
    }
    hidden_in_ids_.clear();
  }
  for (auto& [id, hwnd] : overlays_) {
    // The ball, the menu and the buttons of the frames stay; hidden ones
    // stay hidden; translations go even when they take clicks.
    if (!IsWindow(hwnd) || hidden_[id]) continue;
    if (widget_ids_.count(hwnd) > 0 && !IsFrameTranslation(id)) continue;
    ShowWindow(hwnd, visible ? SW_SHOWNOACTIVATE : SW_HIDE);
  }
  // Hidden before the screen is pictured: wait until the screen shows it.
  if (!visible && !overlays_.empty()) DwmFlush();
}

bool ScreenTool::OverPictured(const RECT& rect) const {
  RECT cut{};
  return hidden_in_.has_value() && IntersectRect(&cut, &rect, &*hidden_in_) != 0;
}

std::vector<int> ScreenTool::HideOverlaysIn(const RECT& area) {
  hidden_in_ = area;
  std::vector<int> hid;
  for (auto& [id, hwnd] : overlays_) {
    // The whole screen's catcher is not seen: it stays.
    if (id == kCatcherId) continue;
    RECT r{};
    if (!IsWindow(hwnd) || !IsWindowVisible(hwnd) || !GetWindowRect(hwnd, &r) || !OverPictured(r)) continue;
    ShowWindow(hwnd, SW_HIDE);
    hidden_in_ids_.insert(id);
    hid.push_back(id);
  }
  // Hidden before the screen is pictured: wait until the screen shows it.
  if (!hid.empty()) DwmFlush();
  return hid;
}

void ScreenTool::EndHideOverlaysIn() {
  // Back as far as the rest allows: the ball, the menu and the buttons; the
  // translations only while they are shown (not under "Original").
  hidden_in_.reset();
  for (const int id : hidden_in_ids_) {
    auto it = overlays_.find(id);
    if (it == overlays_.end() || !IsWindow(it->second) || hidden_[id]) continue;
    const bool stays = widget_ids_.count(it->second) > 0 && !IsFrameTranslation(id);
    if (!overlays_visible_ && !stays) continue;
    Raise(it->second, SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW);
    UnderChooser(id, it->second);
  }
  hidden_in_ids_.clear();
}

std::vector<int> ScreenTool::SetHotKeys(const std::vector<HotKey>& keys) {
  for (const auto& k : hot_keys_) UnregisterHotKey(main_, k.id);
  hot_keys_.clear();
  std::vector<int> refused;
  for (const auto& k : keys) {
    // Esc and Enter have ids of their own (the menu, the chooser).
    if (k.id <= 0 || k.id == kEscKey || k.id == kEnterKey || k.vk == 0) continue;
    if (RegisterHotKey(main_, k.id, k.mods | MOD_NOREPEAT, k.vk)) {
      hot_keys_.push_back(k);
    } else {
      refused.push_back(k.id);
    }
  }
  return refused;
}

void ScreenTool::WatchOutside(int id) {
  outside_id_ = id;
  if (id >= 0 && outside_hook_ == nullptr) {
    outside_hook_ = SetWindowsHookExW(WH_MOUSE_LL, OutsideHook, GetModuleHandle(nullptr), 0);
  } else if (id < 0 && outside_hook_ != nullptr) {
    UnhookWindowsHookEx(outside_hook_);
    outside_hook_ = nullptr;
  }
}

LRESULT CALLBACK ScreenTool::OutsideHook(int code, WPARAM wparam, LPARAM lparam) {
  ScreenTool* self = g_tool;
  if (code == HC_ACTION && self != nullptr && self->outside_id_ >= 0 &&
      (wparam == WM_LBUTTONDOWN || wparam == WM_RBUTTONDOWN || wparam == WM_MBUTTONDOWN)) {
    const auto* info = reinterpret_cast<const MSLLHOOKSTRUCT*>(lparam);
    HWND under = WindowFromPoint(info->pt);
    HWND root = under ? GetAncestor(under, GA_ROOT) : nullptr;
    // Our own buttons (the menu itself, the ball) handle their clicks.
    if (root == nullptr || self->widget_ids_.count(root) == 0) {
      PostMessage(self->main_, kOutsideMessage, 0, 0);
    }
  }
  return CallNextHookEx(nullptr, code, wparam, lparam);
}

void ScreenTool::SetEscape(bool on) {
  escape_for_dart_ = on;
  UpdateKeys();
}

void ScreenTool::UpdateKeys() {
  const bool want = escape_for_dart_ || chooser_.hwnd != nullptr;
  if (keys_registered_) {
    UnregisterHotKey(main_, kEscKey);
    UnregisterHotKey(main_, kEnterKey);
    keys_registered_ = false;
  }
  if (!want) return;
  RegisterHotKey(main_, kEscKey, MOD_NOREPEAT, VK_ESCAPE);
  if (chooser_.hwnd != nullptr && chooser_.multi) RegisterHotKey(main_, kEnterKey, MOD_NOREPEAT, VK_RETURN);
  keys_registered_ = true;
}

std::optional<RECT> ScreenTool::OpenChooser(bool multi, const std::wstring& hint, int bar, bool edit) {
  CloseChooser();
  RegisterClasses();
  POINT cursor{};
  GetCursorPos(&cursor);
  HMONITOR monitor = MonitorFromPoint(cursor, MONITOR_DEFAULTTONEAREST);
  MONITORINFO info{};
  info.cbSize = sizeof(info);
  GetMonitorInfo(monitor, &info);
  Chooser& c = chooser_;
  c.bounds = info.rcMonitor;
  c.w = c.bounds.right - c.bounds.left;
  c.h = c.bounds.bottom - c.bounds.top;
  c.scale = DpiOf(monitor) / 96.0;
  c.multi = multi;
  c.edit = multi && edit;
  c.held = -1;
  c.hint = hint;
  c.bar = bar;
  c.rects.clear();
  c.drawing = false;
  c.pointer = POINT{cursor.x - c.bounds.left, cursor.y - c.bounds.top};

  // The monitor frozen (our windows are out of the picture by their
  // affinity), and the same dimmed: painting is copying only.
  HDC screen = GetDC(nullptr);
  MakeBuffer(screen, c.w, c.h, &c.shot_dc, &c.shot);
  BitBlt(c.shot_dc, 0, 0, c.w, c.h, screen, c.bounds.left, c.bounds.top, SRCCOPY | CAPTUREBLT);
  MakeBuffer(screen, c.w, c.h, &c.dim_dc, &c.dim);
  BitBlt(c.dim_dc, 0, 0, c.w, c.h, c.shot_dc, 0, 0, SRCCOPY);
  {
    HDC black_dc = CreateCompatibleDC(screen);
    HBITMAP black = CreateCompatibleBitmap(screen, 1, 1);
    HGDIOBJ old = SelectObject(black_dc, black);
    SetPixel(black_dc, 0, 0, RGB(0, 0, 0));
    BLENDFUNCTION blend{AC_SRC_OVER, 0, 0x66, 0};
    GdiAlphaBlend(c.dim_dc, 0, 0, c.w, c.h, black_dc, 0, 0, 1, 1, blend);
    SelectObject(black_dc, old);
    DeleteObject(black);
    DeleteDC(black_dc);
  }
  MakeBuffer(screen, c.w, c.h, &c.back_dc, &c.back);
  ReleaseDC(nullptr, screen);

  c.hwnd = CreateWindowExW(WS_EX_TOPMOST | WS_EX_TOOLWINDOW, kChooserClass, L"", WS_POPUP, c.bounds.left,
                           c.bounds.top, c.w, c.h, nullptr, nullptr, GetModuleHandle(nullptr), nullptr);
  if (c.hwnd == nullptr) {
    CloseChooser();
    return std::nullopt;
  }
  SetWindowLongPtr(c.hwnd, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(this));
  NoTransitions(c.hwnd);
  if (exclude_) SetWindowDisplayAffinity(c.hwnd, WDA_EXCLUDEFROMCAPTURE);
  // Shown cloaked, painted, then uncloaked: the first frame on the screen is
  // the finished picture, never an empty window.
  BOOL cloak = TRUE;
  DwmSetWindowAttribute(c.hwnd, DWMWA_CLOAK, &cloak, sizeof(cloak));
  ShowWindow(c.hwnd, SW_SHOW);
  UpdateWindow(c.hwnd);
  cloak = FALSE;
  DwmSetWindowAttribute(c.hwnd, DWMWA_CLOAK, &cloak, sizeof(cloak));
  SetForegroundWindow(c.hwnd);
  // Everything else under it but the bar of several frames.
  for (auto& [id, hwnd] : overlays_) {
    if (IsWindow(hwnd) && IsWindowVisible(hwnd)) UnderChooser(id, hwnd);
  }
  UpdateKeys();
  return c.bounds;
}

void ScreenTool::CloseChooser() {
  Chooser& c = chooser_;
  const bool was = c.hwnd != nullptr;
  if (c.hwnd != nullptr) {
    HWND hwnd = c.hwnd;
    c.hwnd = nullptr;
    // Cloaked first: the frozen, dimmed screen goes at once, it does not
    // fade and shrink over the real one (and is not in the next picture).
    BOOL cloak = TRUE;
    DwmSetWindowAttribute(hwnd, DWMWA_CLOAK, &cloak, sizeof(cloak));
    ShowWindow(hwnd, SW_HIDE);
    DestroyWindow(hwnd);
  }
  FreeBuffer(&c.shot_dc, &c.shot);
  FreeBuffer(&c.dim_dc, &c.dim);
  FreeBuffer(&c.back_dc, &c.back);
  c.drawing = false;
  c.held = -1;
  c.bar = -1;
  if (was) {
    UpdateKeys();
    // Gone from the screen before anything reads it.
    DwmFlush();
  }
}

void ScreenTool::ChooserEvent(const char* kind) {
  const std::string event(kind);
  EncodableList rects;
  for (const RECT& r : chooser_.rects) {
    rects.push_back(EncodableValue(RectMap(RECT{r.left + chooser_.bounds.left, r.top + chooser_.bounds.top,
                                                r.right + chooser_.bounds.left, r.bottom + chooser_.bounds.top})));
  }
  if (event != "rect") CloseChooser();
  if (!channel_) return;
  channel_->InvokeMethod("chooser", std::make_unique<EncodableValue>(EncodableMap{
                                        {EncodableValue("event"), EncodableValue(event)},
                                        {EncodableValue("rects"), EncodableValue(std::move(rects))}}));
}

void ScreenTool::ChooserInvalidate() {
  if (chooser_.hwnd != nullptr) InvalidateRect(chooser_.hwnd, nullptr, FALSE);
}

void ScreenTool::PaintChooser(HDC dc, const RECT& clip) {
  Chooser& c = chooser_;
  if (c.back_dc == nullptr) return;
  HDC b = c.back_dc;
  BitBlt(b, clip.left, clip.top, clip.right - clip.left, clip.bottom - clip.top, c.dim_dc, clip.left, clip.top,
         SRCCOPY);
  std::vector<RECT> all = c.rects;
  if (c.drawing) all.push_back(Normalized(c.from, c.to));
  const int stroke = std::max(2, static_cast<int>(2 * c.scale + 0.5));
  HPEN pen = CreatePen(PS_SOLID | PS_INSIDEFRAME, stroke, RGB(0x4F, 0xC3, 0xF7));
  HGDIOBJ old_pen = SelectObject(b, pen);
  HGDIOBJ old_brush = SelectObject(b, GetStockObject(NULL_BRUSH));
  HFONT font = CreateFontW(-static_cast<int>(13 * c.scale), 0, 0, 0, FW_SEMIBOLD, FALSE, FALSE, FALSE,
                           DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
                           DEFAULT_PITCH, L"Segoe UI");
  HGDIOBJ old_font = SelectObject(b, font);
  SetBkMode(b, TRANSPARENT);
  for (size_t i = 0; i < all.size(); ++i) {
    const RECT& r = all[i];
    BitBlt(b, r.left, r.top, r.right - r.left, r.bottom - r.top, c.shot_dc, r.left, r.top, SRCCOPY);
    Rectangle(b, r.left, r.top, r.right, r.bottom);
    if (c.edit && i < c.rects.size()) {
      // The corners to stretch it by and the x to take it away.
      const int knob = std::max(3, static_cast<int>(4 * c.scale + 0.5));
      HBRUSH white = CreateSolidBrush(RGB(255, 255, 255));
      HGDIOBJ prev_brush = SelectObject(b, white);
      const POINT corners[4] = {{r.left, r.top}, {r.right, r.top}, {r.right, r.bottom}, {r.left, r.bottom}};
      for (const POINT& k : corners) Ellipse(b, k.x - knob, k.y - knob, k.x + knob + 1, k.y + knob + 1);
      const RECT x = ChooserCloseBox(r);
      HBRUSH dark = CreateSolidBrush(RGB(0x20, 0x20, 0x20));
      SelectObject(b, dark);
      Ellipse(b, x.left, x.top, x.right, x.bottom);
      HPEN mark = CreatePen(PS_SOLID, std::max(2, static_cast<int>(2 * c.scale + 0.5)), RGB(255, 255, 255));
      HGDIOBJ prev_pen = SelectObject(b, mark);
      const int in = (x.right - x.left) * 3 / 10;
      MoveToEx(b, x.left + in, x.top + in, nullptr);
      LineTo(b, x.right - in, x.bottom - in);
      MoveToEx(b, x.right - in, x.top + in, nullptr);
      LineTo(b, x.left + in, x.bottom - in);
      SelectObject(b, prev_pen);
      SelectObject(b, prev_brush);
      DeleteObject(mark);
      DeleteObject(dark);
      DeleteObject(white);
    }
    if (i < c.rects.size()) {
      // The frame's number in its corner.
      const std::wstring n = std::to_wstring(i + 1);
      SIZE size{};
      GetTextExtentPoint32W(b, n.c_str(), static_cast<int>(n.size()), &size);
      const int pad = static_cast<int>(3 * c.scale);
      RECT tag{r.left + stroke, r.top + stroke, r.left + stroke + size.cx + 2 * pad, r.top + stroke + size.cy};
      HBRUSH fill = CreateSolidBrush(RGB(0x02, 0x88, 0xD1));
      FillRect(b, &tag, fill);
      DeleteObject(fill);
      SetTextColor(b, RGB(255, 255, 255));
      DrawTextW(b, n.c_str(), static_cast<int>(n.size()), &tag, DT_CENTER | DT_VCENTER | DT_SINGLELINE);
    }
  }
  // The hint: big enough, out of the way (at the bottom while the mouse is
  // near the top), gone while a frame is drawn.
  if (!c.hint.empty() && !c.drawing) {
    HFONT big = CreateFontW(-static_cast<int>(17 * c.scale), 0, 0, 0, FW_NORMAL, FALSE, FALSE, FALSE,
                            DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS, CLEARTYPE_QUALITY,
                            DEFAULT_PITCH, L"Segoe UI");
    SelectObject(b, big);
    RECT measure{0, 0, std::min(c.w - 40, static_cast<int>(720 * c.scale)), 0};
    DrawTextW(b, c.hint.c_str(), -1, &measure, DT_CALCRECT | DT_WORDBREAK | DT_CENTER);
    const int pad_x = static_cast<int>(16 * c.scale), pad_y = static_cast<int>(8 * c.scale);
    const int box_w = measure.right + 2 * pad_x, box_h = measure.bottom + 2 * pad_y;
    const int margin = static_cast<int>(16 * c.scale);
    const bool bottom = c.pointer.y >= 0 && c.pointer.y < box_h + 3 * margin;
    const int left = (c.w - box_w) / 2;
    const int top = bottom ? c.h - box_h - margin : margin;
    HBRUSH fill = CreateSolidBrush(RGB(0x20, 0x20, 0x20));
    HPEN edge = CreatePen(PS_SOLID, 1, RGB(0x4F, 0xC3, 0xF7));
    SelectObject(b, fill);
    SelectObject(b, edge);
    const int round = static_cast<int>(10 * c.scale);
    RoundRect(b, left, top, left + box_w, top + box_h, round, round);
    SelectObject(b, GetStockObject(NULL_BRUSH));
    SelectObject(b, pen);
    DeleteObject(fill);
    DeleteObject(edge);
    RECT text{left + pad_x, top + pad_y, left + box_w - pad_x, top + box_h - pad_y};
    SetTextColor(b, RGB(255, 255, 255));
    DrawTextW(b, c.hint.c_str(), -1, &text, DT_WORDBREAK | DT_CENTER);
    SelectObject(b, font);
    DeleteObject(big);
  }
  SelectObject(b, old_font);
  SelectObject(b, old_brush);
  SelectObject(b, old_pen);
  DeleteObject(font);
  DeleteObject(pen);
  BitBlt(dc, clip.left, clip.top, clip.right - clip.left, clip.bottom - clip.top, b, clip.left, clip.top, SRCCOPY);
}

LRESULT CALLBACK ScreenTool::ChooserProc(HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam) {
  auto* self = reinterpret_cast<ScreenTool*>(GetWindowLongPtr(hwnd, GWLP_USERDATA));
  if (self == nullptr || self->chooser_.hwnd != hwnd) return DefWindowProcW(hwnd, message, wparam, lparam);
  Chooser& c = self->chooser_;
  switch (message) {
    case WM_ERASEBKGND:
      return 1;
    case WM_PAINT: {
      PAINTSTRUCT ps;
      HDC dc = BeginPaint(hwnd, &ps);
      self->PaintChooser(dc, ps.rcPaint);
      EndPaint(hwnd, &ps);
      return 0;
    }
    case WM_LBUTTONDOWN: {
      SetCapture(hwnd);
      const POINT p{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
      c.held = -1;
      // Editing: a press on a frame moves, stretches or takes it away.
      if (c.multi && c.edit && self->ChooserPress(p)) {
        self->ChooserInvalidate();
        return 0;
      }
      c.drawing = true;
      c.from = c.to = p;
      self->ChooserInvalidate();
      return 0;
    }
    case WM_SETCURSOR:
      // Editing: the pointer tells what a press there does.
      if (LOWORD(lparam) == HTCLIENT && c.edit && !c.drawing) {
        POINT p{};
        GetCursorPos(&p);
        ScreenToClient(hwnd, &p);
        ChooserHit hit = self->HitChooser(p);
        if (c.held >= 0) hit = ChooserHit{c.held, c.corner, false};
        if (hit.index >= 0) {
          LPCWSTR shape = hit.close        ? IDC_HAND
                          : hit.corner < 0 ? IDC_SIZEALL
                          : hit.corner % 2 == 0 ? IDC_SIZENWSE
                                                : IDC_SIZENESW;
          SetCursor(LoadCursor(nullptr, shape));
          return TRUE;
        }
      }
      break;
    case WM_MOUSEMOVE: {
      const POINT p{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)};
      c.pointer = p;
      if (c.held >= 0 && c.held < static_cast<int>(c.rects.size())) {
        c.rects[c.held] = self->ChooserDragged(p);
      } else if (c.drawing) {
        c.to = POINT{std::clamp(p.x, 0L, static_cast<LONG>(c.w)), std::clamp(p.y, 0L, static_cast<LONG>(c.h))};
      }
      self->ChooserInvalidate();
      return 0;
    }
    case WM_LBUTTONUP: {
      ReleaseCapture();
      if (c.held >= 0 && c.held < static_cast<int>(c.rects.size())) {
        const RECT r = self->ChooserDragged(POINT{GET_X_LPARAM(lparam), GET_Y_LPARAM(lparam)});
        // Too small once stretched: as it was.
        const bool ok = r.right - r.left >= 12 && r.bottom - r.top >= 8;
        const bool changed = !EqualRect(&r, &c.before);
        c.rects[c.held] = ok ? r : c.before;
        c.held = -1;
        self->ChooserInvalidate();
        if (ok && changed) self->ChooserEvent("rect");
        return 0;
      }
      c.held = -1;
      if (!c.drawing) return 0;
      c.drawing = false;
      const RECT r = Normalized(c.from, c.to);
      const bool big = r.right - r.left >= 12 && r.bottom - r.top >= 8;
      if (big) c.rects.push_back(r);
      if (!c.multi) {
        self->ChooserEvent("done");
        return 0;
      }
      self->ChooserInvalidate();
      if (big) self->ChooserEvent("rect");
      return 0;
    }
    case WM_RBUTTONDOWN:
      self->ChooserEvent("cancel");
      return 0;
    case WM_KEYDOWN:
      if (wparam == VK_ESCAPE) {
        self->ChooserEvent("cancel");
      } else if (wparam == VK_RETURN && c.multi) {
        self->ChooserEvent("done");
      }
      return 0;
  }
  return DefWindowProcW(hwnd, message, wparam, lparam);
}

ScreenTool::ChooserHit ScreenTool::HitChooser(POINT p) const {
  const Chooser& c = chooser_;
  const LONG reach = static_cast<LONG>(10 * c.scale + 0.5);
  for (int i = static_cast<int>(c.rects.size()) - 1; i >= 0; --i) {
    const RECT& r = c.rects[i];
    const POINT corners[4] = {{r.left, r.top}, {r.right, r.top}, {r.right, r.bottom}, {r.left, r.bottom}};
    for (int k = 0; k < 4; ++k) {
      const LONG dx = p.x - corners[k].x, dy = p.y - corners[k].y;
      if (dx * dx + dy * dy <= reach * reach) return ChooserHit{i, k, false};
    }
    const RECT x = ChooserCloseBox(r);
    if (PtInRect(&x, p)) return ChooserHit{i, -1, true};
    if (PtInRect(&r, p)) return ChooserHit{i, -1, false};
  }
  return ChooserHit{};
}

RECT ScreenTool::ChooserCloseBox(const RECT& r) const {
  const double scale = chooser_.scale;
  const LONG reach = static_cast<LONG>(10 * scale + 0.5);
  const LONG size = static_cast<LONG>(18 * scale + 0.5);
  const LONG right = r.right - reach * 3 / 4;
  const LONG top = r.top + static_cast<LONG>(3 * scale + 0.5);
  return RECT{right - size, top, right, top + size};
}

RECT ScreenTool::ChooserDragged(POINT p) const {
  const Chooser& c = chooser_;
  const LONG dx = p.x - c.grab.x, dy = p.y - c.grab.y;
  const RECT& b = c.before;
  const LONG w = static_cast<LONG>(c.w), h = static_cast<LONG>(c.h);
  if (c.corner < 0) {
    // Moved whole, kept on the monitor.
    const LONG bw = b.right - b.left, bh = b.bottom - b.top;
    const LONG x = std::clamp<LONG>(b.left + dx, 0, std::max<LONG>(0, w - bw));
    const LONG y = std::clamp<LONG>(b.top + dy, 0, std::max<LONG>(0, h - bh));
    return RECT{x, y, x + bw, y + bh};
  }
  // Stretched: the corner held follows, the opposite one stays.
  const bool left = c.corner == 0 || c.corner == 3;
  const bool top = c.corner == 0 || c.corner == 1;
  const LONG px = std::clamp<LONG>((left ? b.left : b.right) + dx, 0, w);
  const LONG py = std::clamp<LONG>((top ? b.top : b.bottom) + dy, 0, h);
  return Normalized(POINT{px, py}, POINT{left ? b.right : b.left, top ? b.bottom : b.top});
}

bool ScreenTool::ChooserPress(POINT p) {
  Chooser& c = chooser_;
  const ChooserHit hit = HitChooser(p);
  if (hit.index < 0) return false;
  if (hit.close) {
    c.rects.erase(c.rects.begin() + hit.index);
    ChooserEvent("rect");
    return true;
  }
  c.held = hit.index;
  c.corner = hit.corner;
  c.grab = p;
  c.before = c.rects[hit.index];
  return true;
}

void ScreenTool::KeepOnTop() {
  const UINT flags = SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_NOOWNERZORDER;
  // The controls first, then the translations (and the whole screen's
  // catcher) right under them: no translation is ever above the menu, not
  // even between two calls.
  for (auto& [hwnd, id] : widget_ids_) {
    if (!IsControl(hwnd)) continue;
    if (IsWindow(hwnd) && IsWindowVisible(hwnd)) SetWindowPos(hwnd, HWND_TOPMOST, 0, 0, 0, 0, flags);
  }
  for (auto& [id, hwnd] : overlays_) {
    if (!IsWindow(hwnd) || !IsWindowVisible(hwnd) || IsControl(hwnd)) continue;
    if (!overlays_visible_ && (widget_ids_.count(hwnd) == 0 || IsFrameTranslation(id))) continue;
    Raise(hwnd, flags);
  }
  if (drag_outline_) SetWindowPos(drag_outline_->outline, HWND_TOPMOST, 0, 0, 0, 0, flags);
  if (chooser_.hwnd != nullptr) {
    SetWindowPos(chooser_.hwnd, HWND_TOPMOST, 0, 0, 0, 0, flags);
    auto bar = overlays_.find(chooser_.bar);
    if (bar != overlays_.end() && IsWindow(bar->second)) {
      SetWindowPos(bar->second, HWND_TOPMOST, 0, 0, 0, 0, flags);
    }
  }
}

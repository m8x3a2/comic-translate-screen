#ifndef RUNNER_SCREEN_TOOL_H_
#define RUNNER_SCREEN_TOOL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#ifndef WDA_EXCLUDEFROMCAPTURE
#define WDA_EXCLUDEFROMCAPTURE 0x00000011
#endif

#include <map>
#include <memory>
#include <optional>

// The native half of the Screen Translator ("comic_translate/screen"):
// pictures of the screen, the see-through windows that show translations
// over other programs, and the main window as a ball / panel at the screen's
// edge or covering a monitor (choosing an area). Everything runs on the
// platform thread, which pumps the messages of these windows.
class ScreenTool {
 public:
  ScreenTool(HWND main_window, flutter::BinaryMessenger* messenger);
  ~ScreenTool();

  // Handles messages of the main window it needs (hot keys, minimum size);
  // returns a result when the message is done.
  std::optional<LRESULT> HandleMessage(HWND hwnd, UINT message, WPARAM wparam,
                                       LPARAM lparam);

  // Whether the main window is the ball, the panel or the area chooser
  // (not the normal program window).
  bool active() const { return mode_ != Mode::kNormal; }

  // Mouse events of the interactive windows (the ball, the buttons of the
  // frames), to Dart.
  static LRESULT CALLBACK WidgetProc(HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam);

 private:
  enum class Mode { kNormal, kSmall, kCover };

  void HandleCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  // Monitor under a point (or of the main window): bounds, work area, dpi.
  flutter::EncodableValue MonitorAt(std::optional<POINT> point) const;

  // The screen at x, y, w, h (physical pixels) as BGRA, top row first.
  std::optional<std::vector<uint8_t>> Capture(int x, int y, int w, int h) const;

  // minimized: 1 on the taskbar, 0 in front, -1 as it was.
  void SetMode(Mode mode, const RECT& rect, int corner_radius, int minimized = -1);

  // Shows (creating when needed) overlay `id` at the rectangle with the
  // premultiplied RGBA picture. Returns whether it is kept out of screen
  // pictures.
  // [interactive]: the window takes the mouse (the ball, the buttons of a
  // frame) and tells Dart ("widget" events); else the mouse passes through.
  bool ShowOverlay(int id, const RECT& rect, const std::vector<uint8_t>& rgba, bool interactive = false);
  void RemoveOverlay(int id);
  void SetOverlayVisible(int id, bool visible);

  void WidgetEvent(HWND hwnd, const char* kind, LPARAM lparam);
  void RemoveAllOverlays();
  void SetOverlaysVisible(bool visible);
  void SetHotKeys(bool on);

  // The ball, the panel and the translations back on top: a full-screen
  // browser or game made topmost later would hide them.
  void KeepOnTop();

  HWND main_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  std::map<int, HWND> overlays_;
  std::map<int, bool> excluded_;
  std::map<HWND, int> widget_ids_;
  std::map<int, bool> hidden_;
  bool overlays_visible_ = true;
  bool hot_keys_ = false;

  // Our windows stay out of screen pictures (off: screen recordings and
  // checks see them; the overlays are hidden while we picture the screen).
  bool exclude_ = true;
  DWORD Affinity() const { return exclude_ ? WDA_EXCLUDEFROMCAPTURE : WDA_NONE; }

  Mode mode_ = Mode::kNormal;
  LONG saved_style_ = 0;
  LONG saved_ex_style_ = 0;
  RECT saved_rect_{};
  bool was_maximized_ = false;
  bool was_minimized_ = false;
};

#endif  // RUNNER_SCREEN_TOOL_H_

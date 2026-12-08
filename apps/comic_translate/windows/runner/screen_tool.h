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
#include <set>
#include <string>
#include <vector>

// The native half of the Screen Translator ("comic_translate/screen"):
// pictures of the screen, and its own windows above everything — the
// translations, the ball, its menu (layered windows that get a finished
// picture before they are shown, so an empty window is never on the screen)
// and the area chooser (the monitor frozen, frames drawn with the mouse).
// None of them is animated by Windows when shown or hidden (the menu folding
// into the ball and the chooser going away flashed a shrinking picture over
// the screen). The program window is never changed by it (only shown or
// minimized). Everything runs on the platform thread, which pumps the
// messages of these windows.
class ScreenTool {
 public:
  ScreenTool(HWND main_window, flutter::BinaryMessenger* messenger);
  ~ScreenTool();

  // Handles messages of the main window it needs (hot keys, the timer);
  // returns a result when the message is done.
  std::optional<LRESULT> HandleMessage(HWND hwnd, UINT message, WPARAM wparam,
                                       LPARAM lparam);

  // Mouse events of the interactive windows (the ball, the menu, the buttons
  // of the frames), to Dart.
  static LRESULT CALLBACK WidgetProc(HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam);

  // The area chooser's window.
  static LRESULT CALLBACK ChooserProc(HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam);

 private:
  void HandleCall(
      const flutter::MethodCall<flutter::EncodableValue>& call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);

  // Monitor under a point (or of the main window): bounds, work area, dpi.
  flutter::EncodableValue MonitorAt(std::optional<POINT> point) const;

  // The screen at x, y, w, h (physical pixels) as BGRA, top row first.
  std::optional<std::vector<uint8_t>> Capture(int x, int y, int w, int h) const;

  // Shows (creating when needed) overlay `id` at the rectangle with the
  // premultiplied RGBA picture. Returns whether it is kept out of screen
  // pictures.
  // [interactive]: the window takes the mouse (the ball, the menu, the
  // buttons of a frame) and tells Dart ("widget" events); else the mouse
  // passes through.
  bool ShowOverlay(int id, const RECT& rect, const std::vector<uint8_t>& rgba, bool interactive = false);
  void RemoveOverlay(int id);
  void SetOverlayVisible(int id, bool visible);

  void WidgetEvent(HWND hwnd, const char* kind, int x, int y, int delta = 0);
  void RemoveAllOverlays();
  void SetOverlaysVisible(bool visible);

  // Hides only our windows over [area] (the ball and the menu too), those
  // shown there meanwhile included, until SetOverlaysVisible(true): the
  // screen is pictured there while translations show in screen pictures.
  // Returns the ids it hid. EndHideOverlaysIn shows them again as far as
  // the rest allows (translations stay hidden under "Original").
  std::vector<int> HideOverlaysIn(const RECT& area);
  void EndHideOverlaysIn();
  bool OverPictured(const RECT& rect) const;

  // A global key: the id reported to Dart, its modifiers (MOD_ALT, ...) and
  // virtual key.
  struct HotKey {
    int id;
    UINT mods;
    UINT vk;
  };

  // Registers [keys] instead of the ones before (none: off); returns the ids
  // Windows refused (taken by another program).
  std::vector<int> SetHotKeys(const std::vector<HotKey>& keys);

  // Overlays of the frames' translations (ids below the outlines') and the
  // windows of translations (6000000 + frame, see overlay_painter.dart):
  // hidden with the others while the screen is pictured even when they take
  // clicks (a window moved over a watched frame was read with it).
  // The whole screen's touches (catcherOverlayId of overlay_painter.dart):
  // below the ball and the menu, never hidden while the screen is pictured.
  static constexpr int kCatcherId = 3000010;

  static bool IsFrameTranslation(int id) {
    return (id > 0 && id < 1000000) || (id >= 6000000 && id < 7000000);
  }

  // The Screen Translator is on: its windows go back on top every 0.7 s.
  void SetActive(bool on);

  // The program window shown in front (or minimized).
  void ShowProgram(bool show);

  // A press of a mouse button outside overlay `id` (the menu) and outside
  // our other interactive windows is told to Dart ("outside"); -1 stops.
  void WatchOutside(int id);
  static LRESULT CALLBACK OutsideHook(int code, WPARAM wparam, LPARAM lparam);

  // Esc as a hot key for Dart (the menu is open), id kEscKey.
  void SetEscape(bool on);
  void UpdateKeys();

  // The area chooser over the monitor under the mouse. [multi]: several
  // frames, each told to Dart ("rect"), Enter ends; else one frame ends it.
  // [bar]: the overlay that stays above it (the bar of several frames).
  // [edit] (several only): a frame drawn is moved by a press inside it,
  // stretched by a corner, taken away by its x; each change told as "rect".
  // Returns the monitor's bounds.
  std::optional<RECT> OpenChooser(bool multi, const std::wstring& hint, int bar, bool edit);
  void CloseChooser();
  void ChooserEvent(const char* kind);
  void PaintChooser(HDC dc, const RECT& clip);
  void ChooserInvalidate();

  // The ball, the menu, the translations (and the chooser) back on top: a
  // full-screen browser or game made topmost later would hide them.
  void KeepOnTop();

  // The ball, the menu, the bar and the frames' buttons (not translations,
  // not the whole screen's catcher).
  bool IsControl(HWND hwnd) const;

  // Topmost: a control on top of all; a translation (or the catcher) right
  // under the lowest control shown, never over the menu.
  void Raise(HWND hwnd, UINT flags);

  // Puts an overlay below the chooser while frames are chosen (all but the
  // bar).
  void UnderChooser(int id, HWND hwnd);

  HWND main_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  std::map<int, HWND> overlays_;
  std::map<int, bool> excluded_;
  std::map<HWND, int> widget_ids_;
  std::map<int, bool> hidden_;
  std::optional<RECT> hidden_in_;
  std::set<int> hidden_in_ids_;
  std::map<HWND, bool> tracking_;
  bool overlays_visible_ = true;
  std::vector<HotKey> hot_keys_;
  bool active_ = false;

  struct DragOutline {
    HWND widget;
    HWND outline;
    POINT offset;
  };
  std::optional<DragOutline> drag_outline_;

  // Our windows stay out of screen pictures (off: screen recordings and
  // checks see them; the overlays are hidden while we picture the screen).
  bool exclude_ = true;
  DWORD Affinity() const { return exclude_ ? WDA_EXCLUDEFROMCAPTURE : WDA_NONE; }

  // Clicks outside the menu.
  int outside_id_ = -1;
  HHOOK outside_hook_ = nullptr;

  // Esc / Enter hot keys registered now.
  bool escape_for_dart_ = false;
  bool keys_registered_ = false;

  // The area chooser.
  struct Chooser {
    HWND hwnd = nullptr;
    RECT bounds{};
    int w = 0;
    int h = 0;
    double scale = 1;
    bool multi = false;
    std::wstring hint;
    int bar = -1;
    HDC shot_dc = nullptr;
    HBITMAP shot = nullptr;
    HDC dim_dc = nullptr;
    HBITMAP dim = nullptr;
    HDC back_dc = nullptr;
    HBITMAP back = nullptr;
    std::vector<RECT> rects;
    bool drawing = false;
    POINT from{};
    POINT to{};
    POINT pointer{-1, -1};
    // Editing ([edit]): the frame a press holds (-1: none), the corner it
    // stretches (0 top left, 1 top right, 2 bottom right, 3 bottom left;
    // -1: moved whole), where the press began and the frame then.
    bool edit = false;
    int held = -1;
    int corner = -1;
    POINT grab{};
    RECT before{};
  };
  Chooser chooser_;

  // What is under a point of the chooser (its client pixels): the frame on
  // top first, a corner of it, its x, or its inside.
  struct ChooserHit {
    int index = -1;
    int corner = -1;
    bool close = false;
  };
  ChooserHit HitChooser(POINT p) const;
  // The x of frame [r]: inside its top right, clear of the corner.
  RECT ChooserCloseBox(const RECT& r) const;
  // The frame held as the pointer at [p] makes it (kept on the monitor).
  RECT ChooserDragged(POINT p) const;
  // A press at [p] on a frame (editing): held to move or stretch, or taken
  // away by its x. False: a new frame is drawn.
  bool ChooserPress(POINT p);
};

#endif  // RUNNER_SCREEN_TOOL_H_

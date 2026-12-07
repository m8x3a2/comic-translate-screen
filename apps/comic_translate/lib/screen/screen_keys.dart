/// The Screen Translator's global keys (the owner's wish: keys of one's own,
/// 2026-11-26): the combinations of the settings (`Alt+Q`) as Windows hot
/// keys — modifiers and virtual key codes for `RegisterHotKey`.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/services.dart';

import '../ui/common/key_bindings.dart' show KeyCombo;
import 'screen_native.dart';

/// Windows' MOD_ALT, MOD_CONTROL, MOD_SHIFT.
const _modAlt = 0x1, _modControl = 0x2, _modShift = 0x4;

final Map<LogicalKeyboardKey, int> _virtualKeys = {
  for (var i = 0; i < 26; i++) LogicalKeyboardKey(LogicalKeyboardKey.keyA.keyId + i): 0x41 + i,
  for (var i = 0; i < 10; i++) LogicalKeyboardKey(LogicalKeyboardKey.digit0.keyId + i): 0x30 + i,
  for (var i = 0; i < 24; i++) LogicalKeyboardKey(LogicalKeyboardKey.f1.keyId + i): 0x70 + i,
  for (var i = 0; i < 10; i++) LogicalKeyboardKey(LogicalKeyboardKey.numpad0.keyId + i): 0x60 + i,
  LogicalKeyboardKey.space: 0x20,
  LogicalKeyboardKey.enter: 0x0D,
  LogicalKeyboardKey.tab: 0x09,
  LogicalKeyboardKey.escape: 0x1B,
  LogicalKeyboardKey.backspace: 0x08,
  LogicalKeyboardKey.insert: 0x2D,
  LogicalKeyboardKey.delete: 0x2E,
  LogicalKeyboardKey.home: 0x24,
  LogicalKeyboardKey.end: 0x23,
  LogicalKeyboardKey.pageUp: 0x21,
  LogicalKeyboardKey.pageDown: 0x22,
  LogicalKeyboardKey.arrowLeft: 0x25,
  LogicalKeyboardKey.arrowUp: 0x26,
  LogicalKeyboardKey.arrowRight: 0x27,
  LogicalKeyboardKey.arrowDown: 0x28,
  LogicalKeyboardKey.pause: 0x13,
  LogicalKeyboardKey.printScreen: 0x2C,
  LogicalKeyboardKey.scrollLock: 0x91,
  LogicalKeyboardKey.semicolon: 0xBA,
  LogicalKeyboardKey.equal: 0xBB,
  LogicalKeyboardKey.comma: 0xBC,
  LogicalKeyboardKey.minus: 0xBD,
  LogicalKeyboardKey.period: 0xBE,
  LogicalKeyboardKey.slash: 0xBF,
  LogicalKeyboardKey.backquote: 0xC0,
  LogicalKeyboardKey.bracketLeft: 0xDB,
  LogicalKeyboardKey.backslash: 0xDC,
  LogicalKeyboardKey.bracketRight: 0xDD,
  LogicalKeyboardKey.quote: 0xDE,
  LogicalKeyboardKey.numpadMultiply: 0x6A,
  LogicalKeyboardKey.numpadAdd: 0x6B,
  LogicalKeyboardKey.numpadSubtract: 0x6D,
  LogicalKeyboardKey.numpadDecimal: 0x6E,
  LogicalKeyboardKey.numpadDivide: 0x6F,
};

/// Keys that work alone as global keys (they type nothing).
final _aloneKeys = {
  for (var i = 0; i < 24; i++) LogicalKeyboardKey(LogicalKeyboardKey.f1.keyId + i),
  LogicalKeyboardKey.pause,
  LogicalKeyboardKey.scrollLock,
  LogicalKeyboardKey.insert,
};

/// Why [combo] cannot be a global key of the Screen Translator, or null when
/// it can: without Ctrl or Alt it would take a letter from every program
/// (F1–F24, Pause, Scroll Lock and Insert may go alone); Esc is the
/// translations' own; and Windows must know the key.
enum ScreenKeyProblem { needsModifier, reserved, unknown }

ScreenKeyProblem? screenKeyProblem(KeyCombo combo) {
  if (!_virtualKeys.containsKey(combo.key)) return ScreenKeyProblem.unknown;
  if (combo.key == LogicalKeyboardKey.escape && !combo.ctrl && !combo.alt && !combo.shift) {
    return ScreenKeyProblem.reserved;
  }
  if (!combo.ctrl && !combo.alt && !_aloneKeys.contains(combo.key)) return ScreenKeyProblem.needsModifier;
  return null;
}

/// [text] (`Alt+Q`) as a hot key with [id]; null when empty or not usable.
ScreenHotKey? screenHotKey(int id, String text) {
  final combo = KeyCombo.parse(text);
  if (combo == null || screenKeyProblem(combo) != null) return null;
  final vk = _virtualKeys[combo.key]!;
  final mods = (combo.alt ? _modAlt : 0) | (combo.ctrl ? _modControl : 0) | (combo.shift ? _modShift : 0);
  return ScreenHotKey(id, mods, vk);
}

/// The hot keys of [settings] (none while its keys are off); a combination
/// given to two actions counts for the first only.
List<ScreenHotKey> screenHotKeys(ScreenToolSettings settings) {
  if (!settings.hotKeys) return const [];
  final out = <ScreenHotKey>[];
  final taken = <(int, int)>{};
  for (final action in ScreenKeyAction.values) {
    final key = screenHotKey(action.hotKey, settings.keyOf(action));
    if (key == null || !taken.add((key.modifiers, key.vk))) continue;
    out.add(key);
  }
  return out;
}

/// [settings] with [combo] as the key of [action] (null: no key); another
/// action that had it loses it.
ScreenToolSettings withScreenKey(ScreenToolSettings settings, ScreenKeyAction action, KeyCombo? combo) {
  final text = combo?.toString() ?? '';
  final keys = {...settings.keys};
  if (text.isNotEmpty) {
    for (final other in ScreenKeyAction.values) {
      if (other != action && settings.keyOf(other) == text) keys[other.id] = '';
    }
  }
  if (text == ScreenToolSettings.defaultKeys[action]) {
    keys.remove(action.id);
  } else {
    keys[action.id] = text;
  }
  return settings.copyWith(keys: keys);
}

/// The Screen Translator's fonts (the owner's wish of 2026-12-06): the
/// translations in a chosen font (the system's by default, as before), or
/// each in the font of a chosen set most like its original's lettering
/// ("Match the original's font", off by default: the pipeline finds it with
/// [matchFonts] when it reads a frame).
library;

import '../render/bundled_fonts.dart';
import '../render/text_renderer.dart';

/// The family to draw the translations with for the font [setting] ('' and
/// the system font: null, the system's own).
Future<String?> screenFontFamily(String setting) async {
  if (setting.isEmpty || setting == systemFontSetting) return null;
  try {
    return await resolveFontFamily(setting);
  } on Object {
    return null;
  }
}

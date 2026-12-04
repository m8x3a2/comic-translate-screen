// The chat site as the screen's reader: one switch ("OCR + translation" or
// "From the picture") for the settings, the ball's menu and the request.

import 'package:comic_translate/screen/screen_pipeline.dart';
import 'package:comic_translate/state/worker_pool.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the chat site as the screen\'s reader: one switch for the mode, in the request and the menu alike', () {
    final registry = builtInRegistry();
    for (final fromImage in [false, true]) {
      final s = AppSettings()
        ..screenTool = ScreenToolSettings(
          profile: ScreenProfile.own,
          ocr: ScreenOcrSettings(engine: 'web_chat_ocr', fromImage: fromImage),
        );
      final screen = screenSettings(s);
      // The site's own "together" (on by default) follows the screen's switch.
      expect(screen.pluginValues('web_chat_ocr')['together'], fromImage);
      expect(s.screenOcr.together, fromImage);
      // What the ball's menu shows comes from the same values.
      expect(readingPlan(registry, screen)?.together ?? false, fromImage);
    }
  });
}

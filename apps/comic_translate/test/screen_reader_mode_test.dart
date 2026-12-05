// The chat site as the screen's reader: one switch ("OCR + translation" or
// "From the picture") for the settings, the ball's menu and the request.

import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/screen/screen_mode.dart' show screenErrorText, screenOcrLabel, webRecipeNoPictures;
import 'package:comic_translate/screen/screen_pipeline.dart';
import 'package:comic_translate/state/worker_pool.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter/widgets.dart' show Locale;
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

  test('a chat site reading from pictures with a recipe that takes none: told before a picture is taken', () {
    final l = lookupAppLocalizations(const Locale('en'));
    final s = AppSettings()
      ..ocr = ScreenOcrSettings.webChatOcrId
      ..plugins[ScreenOcrSettings.webChatOcrId] = {'recipe': 'deepseek'};
    ({String name, bool images})? recipe(Map<String, Object?> values) {
      final r = builtInWebRecipes['${values['recipe']}'];
      return r == null ? null : (name: r.name, images: r.images);
    }

    final registry = builtInRegistry();
    expect(screenOcrLabel(s, registry, l, (id) => id, recipe: recipe).problem, contains('DeepSeek'));
    s.plugins[ScreenOcrSettings.webChatOcrId] = {'recipe': 'google_ai_mode'};
    expect(screenOcrLabel(s, registry, l, (id) => id, recipe: recipe).problem, isNull);
  });

  test('a recipe without pictures in "From the picture": a short reason in Russian, with the recipe', () {
    final l = lookupAppLocalizations(const Locale('ru'));
    const message = 'DeepSeek takes no pictures: turn off reading by the site, or use a recipe with "images"';
    expect(webRecipeNoPictures(message), 'DeepSeek');
    expect(webRecipeNoPictures('the page did not open'), isNull);
    final text = screenErrorText(l, TranslationException(message, kind: TranslationErrorKind.config));
    expect(text, contains('«DeepSeek» не принимает картинки'));
    expect(text, isNot(contains('takes no pictures')));
  });
}

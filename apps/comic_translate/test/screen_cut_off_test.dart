// The screen's answer cut off at its own length limit (the owner,
// 2026-12-09): told with the screen's setting, not the translator's.

import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/screen/screen_mode.dart';
import 'package:comic_translate/screen/screen_pipeline.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('an answer cut off names the screen\'s own limit', () {
    final l = lookupAppLocalizations(const Locale('ru'));
    final e = ScreenStageException(
      ScreenStage.translate,
      TranslationException('finish_reason: length', kind: TranslationErrorKind.cutOff),
    );
    final text = screenErrorText(l, e);
    expect(text, contains('«Длина ответа на одно чтение»'));
    expect(text, isNot(contains('Страниц в одном запросе')), reason: 'the editor\'s advice does not apply');
  });
}

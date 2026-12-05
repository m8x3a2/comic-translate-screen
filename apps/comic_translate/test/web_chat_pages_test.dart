// The chat site translator's "Pages in one message" (the owner's wish of
// 2026-12-05: pages with their context linked) makes the packs of
// "Translate all" and of the steps on several pages, as the key translators'.

import 'package:comic_translate/state/worker_pool.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('one page unless asked; 2 to 4 pages in one message', () {
    final registry = builtInRegistry();
    final settings = AppSettings()..translator = webChatTranslatorId;
    expect(pagesPerRequest(registry, settings), 1);
    settings.plugins[webChatTranslatorId] = {'pages_per_request': 3};
    expect(pagesPerRequest(registry, settings), 3);
    settings.plugins[webChatTranslatorId] = {'pages_per_request': 9};
    expect(pagesPerRequest(registry, settings), 4, reason: 'at most 4');
  });
}

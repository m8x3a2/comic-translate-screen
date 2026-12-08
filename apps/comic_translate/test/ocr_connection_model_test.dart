// The owner, 2026-12-08: "the chosen model is not kept". The reading by
// model had one model for all connections, so DeepSeek was asked for
// gpt-5.6-terra of the server chosen before it.

import 'package:comic_translate/ui/settings/own_server_profiles.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('each connection keeps the reading model last used with it', () {
    final s = AppSettings(ownServerNames: {'relay': 'Relay', 'deep': 'DeepSeek'}, ownServerOcrProfile: 'relay');
    s.plugins['openai_compatible_ocr'] = {'model': 'gpt-5.6-terra', 'together': true};

    selectOcrConnection(s, 'deep');
    expect(s.ownServerOcrProfile, 'deep');
    expect(s.pluginValues('openai_compatible_ocr')['model'], 'gpt-5.6-terra', reason: 'nothing kept for it yet');

    // Chosen for DeepSeek, then back to the first server and again.
    s.plugins['openai_compatible_ocr'] = {...?s.plugins['openai_compatible_ocr'], 'model': 'deepseek-flash'};
    selectOcrConnection(s, 'relay');
    expect(s.pluginValues('openai_compatible_ocr')['model'], 'gpt-5.6-terra');
    selectOcrConnection(s, 'deep');
    expect(s.pluginValues('openai_compatible_ocr')['model'], 'deepseek-flash');
    expect(s.plugins['openai_compatible_ocr']?['together'], isTrue, reason: 'the other values stay');

    // The address typed for reading keeps its own too.
    selectOcrConnection(s, null);
    s.plugins['openai_compatible_ocr'] = {...?s.plugins['openai_compatible_ocr'], 'model': 'qwen2.5-vl'};
    selectOcrConnection(s, 'relay');
    selectOcrConnection(s, null);
    expect(s.pluginValues('openai_compatible_ocr')['model'], 'qwen2.5-vl');

    // Kept in the settings file.
    final again = AppSettings.fromJson(s.toJson());
    selectOcrConnection(again, 'deep');
    expect(again.pluginValues('openai_compatible_ocr')['model'], 'deepseek-flash');
  });
}

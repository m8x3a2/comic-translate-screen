// The owner, 2026-12-08: one reading of the screen held to about 2000 tokens
// of answer, and what the session spent told near the ball's menu and in the
// screen's settings, with a warning when a model spends tokens on thinking.

import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/pipeline/page_pipeline.dart';
import 'package:comic_translate/screen/screen_mode.dart';
import 'package:comic_translate/screen/screen_pipeline.dart';
import 'package:comic_translate/screen/screen_spend.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/registry.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final registry = builtInRegistry();

  PipelineSpec spec(Map<String, PluginConfig> configs) => PipelineSpec(
    settings: AppSettings(),
    sourceLanguage: 'English',
    targetLanguage: 'Russian',
    translatorId: 'openai_compatible',
    useGpu: false,
    configs: configs,
  );

  PluginConfig config(String id, Map<String, Object?> values) =>
      PluginConfig.resolve(registry.info(id).settings, values, secrets: const {'api_key': 'k'});

  test('the screen’s models by key answer at most the cap; a lower limit of their own stays', () {
    final before = spec({
      'openai_compatible': config('openai_compatible', {}),
      'openai_compatible_ocr': config('openai_compatible_ocr', {'max_tokens': 1000}),
    });
    expect(before.configs['openai_compatible']!.values['max_tokens'], greaterThan(2000));
    final capped = screenTokenCap(registry, before, 2000);
    expect(capped.configs['openai_compatible']!.values['max_tokens'], 2000);
    expect(capped.configs['openai_compatible']!.secrets, {'api_key': 'k'}, reason: 'the key goes along');
    expect(capped.configs['openai_compatible_ocr']!.values['max_tokens'], 1000, reason: 'its own is lower');
    expect(capped.fingerprint, isNot(before.fingerprint), reason: 'a new cap is a new worker');
    expect(screenTokenCap(registry, before, 0).fingerprint, before.fingerprint, reason: '0: as they are');
  });

  test('the cap is kept in the settings file; 2000 by default', () {
    expect(const ScreenToolSettings().maxTokens, 2000);
    expect(const ScreenToolSettings().toJson().containsKey('max_tokens'), isFalse);
    final t = const ScreenToolSettings().copyWith(maxTokens: 0);
    expect(ScreenToolSettings.fromJson(t.toJson()).maxTokens, 0);
    expect(ScreenToolSettings.fromJson({'max_tokens': -5}).maxTokens, 2000);
  });

  test('the session adds up what the screen’s worker spent, anew each time it is turned on', () async {
    final dir = Directory.systemTemp.createTempSync('cts_screen_spend_');
    final services = AppServices.create(
      dataDirOverride: dir.path,
      secretStore: MemorySecretStore(),
      registry: registry,
    );
    final container = ProviderContainer(overrides: [servicesProvider.overrideWithValue(services)]);
    addTearDown(() async {
      container.dispose();
      await services.dispose();
      dir.deleteSync(recursive: true);
    });
    final sub = container.listen(screenSpendProvider, (_, _) {});
    expect(sub.read().isEmpty, isTrue);
    container.read(screenModeProvider.notifier).set(true);
    services.appLog.info('service_usage', {'worker': 'screen', 'requests': 1, 'in': 300, 'out': 900, 'thinking': 700});
    services.appLog.info('service_usage', {'worker': 'gui', 'requests': 1, 'in': 5000, 'out': 5000});
    services.appLog.info('service_usage', {'worker': 'screen', 'requests': 1, 'in': 100, 'out': 50, 'cost': 0.002});
    await Future<void>.delayed(Duration.zero);
    final spend = sub.read();
    expect(spend.requests, 2, reason: 'the editor’s requests are not the screen’s');
    expect(spend.tokens, 1350);
    expect(spend.thinking, 700);
    expect(spend.cost, 0.002);
    container.read(screenModeProvider.notifier).set(false);
    container.read(screenModeProvider.notifier).set(true);
    expect(sub.read().isEmpty, isTrue, reason: 'a new session');
  });
}

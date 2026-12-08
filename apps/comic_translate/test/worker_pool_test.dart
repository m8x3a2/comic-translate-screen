// One pool of background workers for the editor and the Screen Translator
// (2026-11-28): a worker at work is never stopped for another one. Before,
// a reading of the screen with other settings stopped "Translate all" of the
// editor ("The pipeline worker stopped"). With memory for one: the screen
// waits for the editor; with memory for two: they run side by side. A change
// of the screen's translator while it reads does not stop that reading.

import 'dart:convert';
import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/pipeline/page_pipeline.dart';
import 'package:comic_translate/pipeline/pipeline_worker.dart';
import 'package:comic_translate/screen/screen_mode.dart';
import 'package:comic_translate/screen/screen_session.dart' show ScreenWait;
import 'package:comic_translate/screen/screen_spend.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/state/worker_pool.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_plugins.dart';

/// Takes its time: the editor's long job.
class _SlowTranslator implements Translator {
  @override
  PluginInfo get info => fakeInfo('slow_tr', PluginKind.translator);

  @override
  Future<void> translate(TranslationRequest request, PluginContext context) async {
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    for (final b in request.blocks) {
      b.translation = 'медленно ${b.text}';
    }
  }

  @override
  Future<void> dispose() async {}
}

/// Tells each call in the log (the worker is another isolate): what the
/// screen asked of the translator.
class _CountingTranslator implements Translator {
  @override
  PluginInfo get info => fakeInfo('count_tr', PluginKind.translator);

  @override
  Future<void> translate(TranslationRequest request, PluginContext context) async {
    context.log.info('count_tr_ran', {'blocks': request.blocks.length});
    await context.reportUsage(
      const ServiceUsage(
        plugin: 'count_tr',
        host: 'h',
        model: 'm',
        inputTokens: 10,
        outputTokens: 30,
        thinkingTokens: 20,
      ),
    );
    for (final b in request.blocks) {
      b.translation = 'перевод ${b.text}';
    }
  }

  @override
  Future<void> dispose() async {}
}

PluginRegistry poolRegistry() => fakeRegistry()
  ..register(PluginFactory<Translator>(fakeInfo('slow_tr', PluginKind.translator), (c, e) async => _SlowTranslator()))
  ..register(
    PluginFactory<Translator>(fakeInfo('count_tr', PluginKind.translator), (c, e) async => _CountingTranslator()),
  );

AppSettings poolSettings() => fakeSettings()
  ..screenDetector = 'fake_det'
  ..screenTextPrep = textPrepOffId
  ..textMask = ''
  ..sourceLanguage = 'English'
  ..screenTool = const ScreenToolSettings(
    profile: ScreenProfile.own,
    translator: 'mock',
    sourceLanguage: 'English',
    ocr: ScreenOcrSettings(engine: 'fake_ocr'),
  );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory dir;
  late AppServices services;
  late ProviderContainer container;
  late WorkerPool pool;

  Future<void> start({required bool roomForTwo, AppSettings? settings, Duration? idle}) async {
    dir = Directory.systemTemp.createTempSync('cts_worker_pool_');
    services = AppServices.create(
      dataDirOverride: dir.path,
      secretStore: MemorySecretStore(),
      registry: poolRegistry(),
    );
    pool = WorkerPool(roomForSecond: () => roomForTwo, idle: idle == null ? null : () => idle, log: services.appLog);
    container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(settings ?? poolSettings()),
        workerRegistryProvider.overrideWithValue(poolRegistry),
        workerPoolProvider.overrideWithValue(pool),
      ],
    );
  }

  tearDown(() async {
    container.dispose();
    await pool.close();
    await services.dispose();
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Still open somewhere; the folder is in temp.
    }
  });

  /// The editor's "Translate all": its worker, a slow translation.
  Future<List<TextBlock>> editorJob(List<String> events) async {
    final s = poolSettings()..translator = 'slow_tr';
    final spec = await PipelineSpec.resolve(services, s, sourceLanguage: 'English', targetLanguage: 'Russian');
    final setup = WorkerSetup(
      spec: spec,
      modelsDir: services.models.root.path,
      registry: poolRegistry,
      preload: const {},
    );
    final worker = await pool.acquire(setup, 'editor|${spec.fingerprint}', services.appLog);
    events.add('editor started');
    try {
      final done = await worker.translate(
        'page',
        image: RgbImage.filled(64, 48, 255, 255, 255),
        blocks: [TextBlock(xyxy: const BBox(2, 2, 40, 20), text: 'HELLO')],
        sourceLanguage: 'English',
        targetLanguage: 'Russian',
      );
      events.add('editor done');
      return done;
    } finally {
      pool.release(worker);
    }
  }

  Future<void> screenRead(List<String> events) async {
    final reading = await container
        .read(screenPipelineProvider)
        .read(RgbImage.filled(120, 60, 255, 255, 255), CancelToken());
    events.add('screen done: ${reading.blocks.single.translation}');
  }

  test('memory for one: the screen waits, "Translate all" is not stopped', () async {
    await start(roomForTwo: false);
    final events = <String>[];
    final editor = editorJob(events);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final screen = screenRead(events);
    final translated = await editor;
    await screen;
    expect(translated.single.translation, 'медленно HELLO');
    expect(events, ['editor started', 'editor done', startsWith('screen done')]);
    expect(pool.running, 1);
  });

  test('memory for two: side by side, neither stopped', () async {
    await start(roomForTwo: true);
    final events = <String>[];
    final editor = editorJob(events);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await screenRead(events);
    expect(events, ['editor started', startsWith('screen done')], reason: 'the screen did not wait');
    expect(pool.running, 2);
    expect((await editor).single.translation, 'медленно HELLO');
  });

  test('the screen\'s translator changed while it reads: that reading ends well, the next uses the new one', () async {
    final settings = poolSettings()..screenTool = poolSettings().screenTool.copyWith(translator: 'slow_tr');
    await start(roomForTwo: false, settings: settings);
    final pipeline = container.read(screenPipelineProvider);
    final first = pipeline.read(RgbImage.filled(120, 60, 255, 255, 255), CancelToken());
    await Future<void>.delayed(const Duration(milliseconds: 300));
    await container
        .read(settingsProvider.notifier)
        .change((s) => s.screenTool = s.screenTool.copyWith(translator: 'mock'));
    pipeline.reset();
    final second = pipeline.read(RgbImage.filled(120, 60, 255, 255, 255), CancelToken());
    expect((await first).blocks.single.translation, 'медленно HELLO');
    expect((await second).blocks.single.translation, isNot(startsWith('медленно')));
  });

  /// How many times the screen's OCR and translator ran (from the log).
  Future<({int ocr, int translations, List<int> blocks})> screenCalls() async {
    await services.appLog.flush();
    final file = services.paths.appLog;
    final lines = file.existsSync() ? file.readAsLinesSync() : const <String>[];
    final blocks = [
      for (final l in lines)
        if (l.contains('"count_tr_ran"')) (jsonDecode(l) as Map)['data']['blocks'] as int,
    ];
    return (ocr: lines.where((l) => l.contains('"fake_ocr_ran"')).length, translations: blocks.length, blocks: blocks);
  }

  AppSettings counting() => poolSettings()..screenTool = poolSettings().screenTool.copyWith(translator: 'count_tr');

  test('a frame closed while it waits for the editor: nothing of it is read or translated', () async {
    await start(roomForTwo: false, settings: counting());
    final waits = <ScreenWait?>[];
    final pipeline = container.read(screenPipelineProvider)..onWait = waits.add;
    final events = <String>[];
    final editor = editorJob(events);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final frame = CancelToken();
    final reading = pipeline.read(RgbImage.filled(120, 60, 255, 255, 255), frame);
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(waits, [ScreenWait.editor], reason: 'the frame tells it waits for the editor');
    frame.cancel(); // the user closed the frame
    await expectLater(reading, throwsA(isA<CancelledException>()));
    expect((await editor).single.translation, 'медленно HELLO', reason: 'the editor finished well');
    expect(waits.last, isNull, reason: 'no longer waiting');
    final calls = await screenCalls();
    expect(calls.ocr, 0);
    expect(calls.translations, 0);
  });

  test('one frame of a group closed while they wait: the other is read and translated alone', () async {
    await start(roomForTwo: false, settings: counting());
    final pipeline = container.read(screenPipelineProvider);
    final events = <String>[];
    final editor = editorJob(events);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final each = [CancelToken(), CancelToken()];
    final group = CancelToken();
    final readings = pipeline.readMany(
      [(RgbImage.filled(120, 60, 255, 255, 255), false), (RgbImage.filled(120, 60, 255, 255, 255), false)],
      group,
      each: each,
    );
    await Future<void>.delayed(const Duration(milliseconds: 150));
    each.first.cancel(); // the first frame closed; the group goes on
    final done = await readings;
    await editor;
    expect(done.first.blocks, isEmpty);
    expect(done.last.blocks.single.translation, 'перевод HELLO');
    final calls = await screenCalls();
    expect(calls.ocr, 1, reason: 'the closed frame was not read');
    expect(calls.blocks, [1], reason: 'one request with the open frame alone');
  });

  test('a frame closed while its reading goes on: the late answer is not returned for it', () async {
    await start(
      roomForTwo: false,
      settings: counting()..screenTool = counting().screenTool.copyWith(translator: 'slow_tr'),
    );
    final pipeline = container.read(screenPipelineProvider);
    final each = [CancelToken(), CancelToken()];
    final readings = pipeline.readMany(
      [(RgbImage.filled(120, 60, 255, 255, 255), false), (RgbImage.filled(120, 60, 255, 255, 255), false)],
      CancelToken(),
      each: each,
    );
    await Future<void>.delayed(const Duration(milliseconds: 600)); // the slow translation is under way
    each.last.cancel();
    final done = await readings;
    expect(done.last.blocks, isEmpty, reason: 'its answer is left out');
    expect(done.first.blocks.single.translation, 'медленно HELLO');
  });

  test('a waiting reading can be stopped', () async {
    await start(roomForTwo: false);
    final events = <String>[];
    final editor = editorJob(events);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    final cancel = CancelToken();
    final waiting = container.read(screenPipelineProvider).read(RgbImage.filled(120, 60, 255, 255, 255), cancel);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    cancel.cancel();
    await expectLater(waiting, throwsA(isA<CancelledException>()));
    await editor;
  });

  // The owner, 2026-12-08: models unloaded after a few minutes unused, the
  // Screen Translator's too (before, its worker kept them while it was on).
  test(
    'the screen worker unused for the idle time: its models are released, the next reading loads them again',
    () async {
      await start(roomForTwo: false, idle: const Duration(milliseconds: 400));
      final events = <String>[];
      await screenRead(events);
      expect(pool.running, 1, reason: 'loaded right after the reading');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      await screenRead(events);
      await Future<void>.delayed(const Duration(milliseconds: 250));
      expect(pool.running, 1, reason: 'the second reading started the count again');
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(pool.running, 0, reason: 'unused for the idle time');
      await services.appLog.flush();
      expect(services.paths.appLog.readAsStringSync(), contains('"models_unloaded"'));
      await screenRead(events);
      expect(events, everyElement(startsWith('screen done')));
      expect(events, hasLength(3));
      expect(pool.running, 1, reason: 'loaded again for the next reading');
    },
  );

  test('never while at work: a long job outlasts the idle time and keeps its worker', () async {
    await start(roomForTwo: false, idle: const Duration(milliseconds: 100));
    final events = <String>[];
    final editor = editorJob(events);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(pool.running, 1);
    expect((await editor).single.translation, 'медленно HELLO');
  });

  test('"Never": nothing unloads', () async {
    await start(roomForTwo: false, idle: const Duration(days: 1));
    await pool.close();
    pool = WorkerPool(roomForSecond: () => false, idle: () => null);
    container.dispose();
    container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(poolSettings()),
        workerRegistryProvider.overrideWithValue(poolRegistry),
        workerPoolProvider.overrideWithValue(pool),
      ],
    );
    await screenRead([]);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    expect(pool.running, 1);
  });

  test('the idle time is kept in the settings file; unknown values fall back to the device default', () {
    final s = AppSettings()..idleUnloadMinutes = 5;
    expect(AppSettings.fromJson(s.toJson()).idleUnloadMinutes, 5);
    expect(AppSettings.fromJson(AppSettings().toJson()).idleUnloadMinutes, isNull);
    final odd = AppSettings().toJson();
    (odd['tools'] as Map)['idle_unload_min'] = 7;
    expect(AppSettings.fromJson(odd).idleUnloadMinutes, isNull);
    expect(AppSettings().idleUnloadOn(phone: true), 3);
    expect(AppSettings().idleUnloadOn(phone: false), 10);
    expect((AppSettings()..idleUnloadMinutes = 0).idleUnloadOn(phone: true), 0);
  });

  test('what the screen’s worker spends reaches the session’s count (the menu and the settings)', () async {
    await start(roomForTwo: false, settings: counting());
    final spend = container.listen(screenSpendProvider, (_, _) {});
    await screenRead([]);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(spend.read().requests, 1);
    expect(spend.read().tokens, 40);
    expect(spend.read().thinking, 20);
  });
}

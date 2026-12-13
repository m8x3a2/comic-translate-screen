// "Progress" (the owner's wish of 2026-12-05): the last run step by step in
// plain words, live; the Screen Translator's last reading from the log.

import 'dart:async';
import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/state/batch.dart';
import 'package:comic_translate/state/work_log.dart';
import 'package:comic_translate/ui/common/work_log_view.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_plugins.dart';

class _Shown extends WorkLog {
  @override
  WorkLogState build() => WorkLogState(
    lines: [
      WorkLine(DateTime(2026, 12, 5, 10), 'run_start', const {'pages': 2}),
      WorkLine(DateTime(2026, 12, 5, 10, 0, 1), 'translate_retry', const {'attempt': 2}),
      WorkLine(DateTime(2026, 12, 5, 10, 0, 30), 'run_end', const {'done': 1, 'skipped': 0, 'ms': 30000}),
    ],
  );
}

class _Batch extends BatchNotifier {
  void set(BatchState s) => state = s;
}

LogEvent _e(String event, [Map<String, Object?> data = const {}, String? stage]) =>
    LogEvent(level: LogLevel.info, event: event, data: data, stage: stage);

/// A reading of the screen by a model over the network.
List<LogEvent> _reading() => [
  _e('screen_whole', {'own': true}),
  _e('model_ocr_request', {'host': 'https://openrouter.ai', 'blocks': 9, 'pictures': 1}, 'ocr'),
  _e('translate_retry', {'attempt': 2}),
  _e('translate_retry', {'attempt': 2}),
  _e('model_ocr_response', {'ms': 11781}),
  _e('screen_area_read', {'blocks': 9, 'ms': 13402}),
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l = lookupAppLocalizations(const Locale('ru'));
  List<String> texts(List<WorkLine> lines) => [for (final w in lines) ?workLineText(l, w)];

  test('recognition work shows the model and the levels that produced the reading', () {
    final lines = [
      _e('ocr_model_used', {'model': 'ppocr-v5-rec-korean', 'blocks': 2}),
      _e('ocr_level_used', {'level': 'simple', 'blocks': 2}),
      _e('model_ocr_request', {'host': 'openrouter.ai', 'model': 'vision-model', 'blocks': 3}),
    ];
    expect(texts(lines.map(workLineOf).whereType<WorkLine>().toList()), [
      l.workOcrModel(ModelCatalog.ppocrRecKorean.displayName, '2'),
      l.workOcrLevel(l.readLevelSimple, '2'),
      l.workReadSentModel('openrouter.ai', 'vision-model', '3'),
    ]);
  });

  test('the Screen Translator\'s last reading in plain words; a waiting said once', () {
    final lines = lastScreenReading([
      ..._reading(),
      _e('screen_catcher', {'shown': true}),
    ]);
    expect(texts(lines), [
      'Распознаю на openrouter.ai: пузырей — 9',
      'Не вышло, пробую ещё раз (попытка 2)',
      'Ответ пришёл за 12 с',
      'Экран прочитан: пузырей — 9, за 13 с',
    ]);
  });

  test('translation shows the offline model that worked, including custom GGUF files', () {
    final events = [
      _e('offline_llm_done', {'model': ModelCatalog.indexTranslate9b.id, 'blocks': 2}),
      _e('offline_llm_done', {'model': 'my-translator.gguf', 'blocks': 1}),
      _e('opus_mt_done', {'model': ModelCatalog.opusMtBigEnRu.id, 'blocks': 3}),
      _e('offline_llm_done', {'model': ModelCatalog.indexTranslate9b.id, 'blocks': 0}),
    ];
    expect(texts(events.map(workLineOf).whereType<WorkLine>().toList()), [
      l.workTranslationModel(ModelCatalog.indexTranslate9b.displayName, '2'),
      l.workTranslationModel('my-translator.gguf', '1'),
      l.workTranslationModel(ModelCatalog.opusMtBigEnRu.displayName, '3'),
    ]);
  });

  test('only the last reading; what a run of the editor did is not the screen\'s; nothing before the first end', () {
    final events = [
      ..._reading(),
      _e('batch_start', {'pages': 2}),
      _e('translate_request', {'host': 'openrouter.ai', 'blocks': 4}, 'translate'),
      _e('batch_end'),
      _e('model_ocr_request', {'host': 'https://openrouter.ai', 'blocks': 3, 'pictures': 1}, 'ocr'),
      _e('screen_area_empty'),
      _e('model_ocr_request', {'host': 'https://openrouter.ai', 'blocks': 5, 'pictures': 1}, 'ocr'),
    ];
    expect(texts(lastScreenReading(events)), [
      'Распознаю на openrouter.ai: пузырей — 3',
      'На экране не нашлось, что переводить',
    ]);
    expect(lastScreenReading(_reading().sublist(0, 5)), isEmpty);
  });

  test('a failed reading is the last one, with its reason; its events are not the next one\'s (Codex, c85a87e)', () {
    final events = [
      ..._reading(),
      _e('model_ocr_request', {'host': 'https://openrouter.ai', 'blocks': 4, 'pictures': 1}, 'ocr'),
      _e('translate_retry', {'attempt': 3}),
      _e('screen_read_failed', {'error': 'the model gave no whole answer in 180 s'}),
    ];
    expect(texts(lastScreenReading(events)), [
      'Распознаю на openrouter.ai: пузырей — 4',
      'Не вышло, пробую ещё раз (попытка 3)',
      'Чтение не удалось: the model gave no whole answer in 180 s',
    ]);
    expect(texts(lastScreenReading([...events, _e('screen_area_empty')])), [
      'На экране не нашлось, что переводить',
    ], reason: 'the next reading starts clean');
  });

  test('requests of a translator: pictures, the answer, a retry, a download', () {
    final lines = [
      for (final e in [
        _e('translate_request', {'host': 'openrouter.ai', 'blocks': 12, 'image': true}, 'translate'),
        _e('translate_retry', {'attempt': 2}),
        _e('translate_response', {'ms': 4200}),
        _e('model_download_start', {'model': 'rtdetr-v2-int8', 'bytes': 11120765}),
        _e('stage_end', {}),
      ])
        ?workLineOf(e),
    ];
    expect(texts(lines), [
      'Отправлено на openrouter.ai: пузырей — 12, картинок — 1',
      'Не вышло, пробую ещё раз (попытка 2)',
      'Ответ пришёл за 4.2 с',
      'Скачиваю модель rtdetr-v2-int8 (11 МБ)',
    ]);
  });

  group('the editor\'s run', () {
    late Directory dir;
    late AppServices services;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('cts_work_log_');
      services = AppServices.create(
        dataDirOverride: dir.path,
        secretStore: MemorySecretStore(),
        registry: fakeRegistry(),
      );
    });

    tearDown(() async {
      await services.dispose();
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // still open; the folder is in temp
      }
    });

    test('pages and stages from the run, requests from the log, the end', () async {
      final container = ProviderContainer(
        overrides: [
          servicesProvider.overrideWithValue(services),
          initialSettingsProvider.overrideWithValue(fakeSettings()),
          batchProvider.overrideWith(_Batch.new),
        ],
      );
      addTearDown(container.dispose);
      final batch = container.read(batchProvider.notifier) as _Batch;
      container.read(workLogProvider);
      // Before the run: not followed.
      services.appLog.info('model_ocr_response', {'ms': 1000});
      await Future<void>.delayed(Duration.zero);
      expect(container.read(workLogProvider).lines, isEmpty);

      final started = DateTime.now();
      final running = BatchRunning(total: 2, done: 0, started: started, stage: 'loading');
      batch.set(running);
      batch.set(running.copyWith(pageName: '001.png', stage: '01_detect'));
      batch.set(running.copyWith(pageName: '001.png', stage: '02_ocr'));
      services.appLog.child(stage: 'ocr').info('model_ocr_request', {'host': 'https://openrouter.ai', 'blocks': 4});
      services.appLog.info('translate_retry', {'attempt': 2});
      await Future<void>.delayed(Duration.zero);
      batch.set(running.copyWith(done: 1, pageName: '002.png', stage: '01_detect'));
      services.appLog.error('page_failed', Exception('no answer'), null, {'page': '002.png'});
      await Future<void>.delayed(Duration.zero);
      final work = container.read(workLogProvider);
      expect(work.running, isTrue);
      expect(workNow(l, work), 'Страница 002.png: Exception: no answer');
      batch.set(
        BatchIdle(
          BatchReport(total: 2, done: 1, skipped: const [], cancelled: false, duration: const Duration(seconds: 30)),
        ),
      );
      final lines = texts(container.read(workLogProvider).lines);
      expect(lines, [
        'Начало: страниц — 2',
        l.stageLoading,
        'Страница 1 из 2: 001.png',
        l.stageDetect,
        l.stageOcr,
        'Распознаю на openrouter.ai: пузырей — 4',
        'Не вышло, пробую ещё раз (попытка 2)',
        'Страница 2 из 2: 002.png',
        l.stageDetect,
        'Страница 002.png: Exception: no answer',
        'Готово: страниц — 1, пропущено — 0, за 30 с',
      ]);
      expect(container.read(workLogProvider).running, isFalse);
    });

    testWidgets('the window shows the lines in plain words', (tester) async {
      final container = ProviderContainer(
        overrides: [
          servicesProvider.overrideWithValue(services),
          initialSettingsProvider.overrideWithValue(fakeSettings()),
          workLogProvider.overrideWith(_Shown.new),
        ],
      );
      addTearDown(container.dispose);
      tester.view.physicalSize = const Size(1000, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('ru'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: Builder(
              builder: (context) => Center(
                child: TextButton(onPressed: () => unawaited(showWorkLog(context)), child: const Text('open')),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.text(l.workTitle), findsOneWidget);
      expect(find.text('Не вышло, пробую ещё раз (попытка 2)'), findsOneWidget);
      expect(find.text('Готово: страниц — 1, пропущено — 0, за 30 с'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}

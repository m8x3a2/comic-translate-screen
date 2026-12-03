// A plugin in the background worker asks a chat site through the program
// window (PipelineWorker.webChat): the answer comes back, a cancelled step
// stops the window's question, and without a window the user is told so.

import 'dart:async';
import 'dart:io';

import 'package:comic_translate/pipeline/page_pipeline.dart';
import 'package:comic_translate/pipeline/pipeline_worker.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/fake_plugins.dart';

const _siteInfo = PluginInfo(id: 'site_fake', displayName: 'site', kind: PluginKind.translator, privacy: Privacy.cloud);

/// Asks the "site" with the texts of the blocks and writes its answer into
/// every block.
class _SiteTranslator implements Translator {
  @override
  PluginInfo get info => _siteInfo;

  @override
  Future<void> translate(TranslationRequest request, PluginContext context) async {
    final port = context.webChat!;
    final answer = await port(
      WebChatAsk(
        recipeId: 'test',
        prompt: [for (final b in request.blocks) b.text].join('|'),
        page: context.page ?? '',
      ),
      context.cancel,
    );
    for (final b in request.blocks) {
      b.translation = answer;
    }
  }

  @override
  Future<void> dispose() async {}
}

PluginRegistry _siteRegistry() =>
    fakeRegistry()..register(PluginFactory<Translator>(_siteInfo, (c, e) async => _SiteTranslator()));

WorkerSetup _setup(Directory dir) => WorkerSetup(
  spec: PipelineSpec(
    settings: AppSettings(
      detector: 'fake_det',
      ocr: 'fake_ocr',
      translator: 'site_fake',
      inpainter: 'fake_inpaint',
      textPrep: textPrepOffId,
    ),
    sourceLanguage: 'English',
    targetLanguage: 'Russian',
    translatorId: 'site_fake',
    useGpu: false,
    configs: {
      'fake_det': PluginConfig(),
      'fake_ocr': PluginConfig(),
      'site_fake': PluginConfig(),
      'fake_inpaint': PluginConfig(),
    },
  ),
  modelsDir: p.join(dir.path, 'models'),
  registry: _siteRegistry,
  preload: const {PipelinePart.translator},
);

void main() {
  late Directory dir;
  late PipelineWorker worker;
  final image = RgbImage.filled(40, 30, 255, 255, 255);
  List<TextBlock> blocks() => [TextBlock(xyxy: const BBox(1, 1, 20, 20), text: 'Hi')];

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('cts_web_bridge_');
    worker = await PipelineWorker.start(_setup(dir), log: EventLog.silent());
  });

  tearDown(() async {
    PipelineWorker.webChat = null;
    await worker.dispose();
    dir.deleteSync(recursive: true);
  });

  test('the answer of the program window comes back to the plugin', () async {
    final asked = <WebChatAsk>[];
    PipelineWorker.webChat = (ask, cancel) async {
      asked.add(ask);
      return 'Привет от сайта';
    };
    final out = await worker.translate(
      'p1',
      image: image,
      blocks: blocks(),
      sourceLanguage: 'English',
      targetLanguage: 'Russian',
    );
    expect(out.single.translation, 'Привет от сайта');
    expect(asked.single.prompt, 'Hi');
    expect(asked.single.page, 'p1');
  });

  test('a cancelled step stops the question in the program window', () async {
    final stopped = Completer<void>();
    PipelineWorker.webChat = (ask, cancel) {
      final never = Completer<String>();
      cancel.onCancel(() {
        stopped.complete();
        never.completeError(const CancelledException());
      });
      return never.future;
    };
    final cancel = CancelToken();
    final done = worker.translate(
      'p1',
      image: image,
      blocks: blocks(),
      sourceLanguage: 'English',
      targetLanguage: 'Russian',
      cancel: cancel,
    );
    await Future<void>.delayed(const Duration(milliseconds: 300));
    cancel.cancel();
    await expectLater(done, throwsA(isA<CancelledException>()));
    await stopped.future.timeout(const Duration(seconds: 5));
  });

  test('what the site asks of the user reaches the step; without a window it is said', () async {
    PipelineWorker.webChat = (ask, cancel) async =>
        throw TranslationException('the site asks to pass a check', kind: TranslationErrorKind.config);
    await expectLater(
      worker.translate('p1', image: image, blocks: blocks(), sourceLanguage: 'English', targetLanguage: 'Russian'),
      throwsA(isA<TranslationException>().having((e) => e.message, 'message', contains('check'))),
    );
    PipelineWorker.webChat = null;
    await expectLater(
      worker.translate('p1', image: image, blocks: blocks(), sourceLanguage: 'English', targetLanguage: 'Russian'),
      throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', TranslationErrorKind.config)),
    );
  });
}

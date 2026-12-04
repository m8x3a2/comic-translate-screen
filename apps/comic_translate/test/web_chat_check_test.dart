// "Check: ask the site" of the screen's own chat site reader: the permission
// to send is asked for the site the check asks (the screen's recipe), not
// the editor's.

import 'dart:convert';
import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/screen/screen_pipeline.dart' show screenSettings;
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/state/batch.dart';
import 'package:comic_translate/state/exchange.dart' show ExchangeRequest;
import 'package:comic_translate/ui/settings/web_chat_panel.dart' show webChatCheckProvider;
import 'package:comic_translate/web_chat/web_chat_host.dart';
import 'package:comic_translate/web_chat/web_chat_provider.dart';
import 'package:comic_translate/web_chat/web_chat_runner.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _Ui implements BatchUi {
  _Ui(this.choice);

  final NetworkChoice choice;
  final asked = <String>[];

  @override
  Future<NetworkChoice> confirmNetwork(
    PluginInfo translator,
    PluginEndpoint endpoint, {
    required bool sendsImage,
  }) async {
    asked.add(endpoint.host);
    return choice;
  }

  @override
  Future<bool> confirmDownload(List<ModelSpec> models) async => true;

  @override
  void showError(Object error) {}

  @override
  Future<void> explainMissingKey(PluginInfo translator, String host) async {}

  @override
  Future<HandEditedChoice> confirmHandEdited(int count) async => HandEditedChoice.translate;

  @override
  Future<({EmptyFrames choice, bool remember})?> confirmEmptyFrames(int count) async => null;

  @override
  Future<bool> exchange(ExchangeRequest request) async => false;
}

/// A page of the screen's site that answers the question at once.
class _Page implements WebPage {
  String url = 'about:blank';
  var doc = 0;

  @override
  Future<Object?> call(String method, Map<String, Object?> args) async => switch (method) {
    'ready' => {'ready': true, 'url': url, 'doc': 'd$doc'},
    'step' => {'state': 'done', 'index': 0, 'memo': args['memo'], 'text': '[01-001] Привет'},
    'problem' => null,
    _ => null,
  };

  @override
  Future<void> open(Uri url) async {
    this.url = '$url';
    doc++;
  }

  @override
  Future<Uri?> currentUrl() async => Uri.parse(url);

  @override
  Future<void> show() async {}

  @override
  Future<void> hide() async {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the screen\'s own recipe: the permission is asked for its site, "once" lets that site answer', () async {
    final dir = Directory.systemTemp.createTempSync('cts_check_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final recipe = File(p.join(dir.path, 'screen.ctsrecipe.json'))
      ..writeAsStringSync(
        jsonEncode({
          'format': webRecipeFormat,
          'version': 1,
          'id': 'screen_site',
          'name': 'Screen site',
          'start': 'https://screen.example.invalid/',
          'domains': ['screen.example.invalid'],
          'steps': [
            {'do': 'send', 'press': 'Enter'},
            {'do': 'read'},
          ],
        }),
      );
    final services = AppServices.create(dataDirOverride: dir.path, secretStore: MemorySecretStore());
    addTearDown(services.dispose);
    // The editor reads with Google; the screen with a site of its own.
    final settings = AppSettings()
      ..ocr = webChatOcrId
      ..screenTool = ScreenToolSettings(
        profile: ScreenProfile.own,
        ocr: ScreenOcrSettings(
          engine: webChatOcrId,
          values: {
            webChatOcrId: {'recipe_file': recipe.path},
          },
        ),
      );
    final asked = <String>[];
    final page = _Page();
    late ProviderContainer container;
    final host = WebChatHost(
      dataDir: dir,
      loadAsset: (key) => File(p.join(p.normalize(p.absolute('assets')), '..', key)).readAsString(),
      words: () => const WebChatWords(
        title: 't',
        problem: _problem,
        continueLabel: 'c',
        cancelLabel: 'x',
        sentAsk: 's',
        waitLabel: 'w',
        resendLabel: 'r',
        sendUnknown: 'u',
      ),
      windowTitle: (_) => 'Browser',
      approved: (key) {
        asked.add(key);
        // As the program's host asks (networkApproved): kept, or allowed once.
        return container.read(settingsProvider).approvedNetworkPlugins.contains(key) ||
            container.read(onceApprovalsProvider).contains(key);
      },
      testPage: (_) => page,
    );
    container = ProviderContainer(
      overrides: [
        servicesProvider.overrideWithValue(services),
        initialSettingsProvider.overrideWithValue(settings),
        webChatHostProvider.overrideWithValue(host),
      ],
    );
    addTearDown(container.dispose);
    final screen = screenSettings(settings);
    final config = PluginConfig.resolve(
      services.registry.info(webChatOcrId).settings,
      screen.pluginValues(webChatOcrId),
    );
    final ask = WebChatAsk(
      recipeId: '',
      recipeFile: recipe.path,
      prompt: '[01-001] Hello',
      host: WebChatSettings(config, pluginId: webChatOcrId).host,
      pluginId: webChatOcrId,
    );
    expect(ask.host, 'https://screen.example.invalid');
    final ui = _Ui(NetworkChoice.once);
    final answer = await container.read(webChatCheckProvider)(ui, webChatOcrId, ask, connection: screen);
    expect(ui.asked, ['https://screen.example.invalid'], reason: 'the site asked, not the editor\'s Google');
    expect(answer, '[01-001] Привет');
    expect(asked, isNotEmpty);
    expect(container.read(settingsProvider).approvedNetworkPlugins, isEmpty, reason: '"once" keeps nothing');
  });
}

String _problem(WebProblemKind kind) => kind.name;

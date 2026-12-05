// The program's side of "Chat site in a browser": the runner and the host
// with a fake page, and the same with the real page agent in a real
// Chromium (driven through its DevTools protocol, as the program's window
// drives WebView2) against the mock chats of tools/web_chat/pages. The
// browser cases need Chromium (CTS_TEST_CHROME or Playwright's) and are
// skipped without it.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:comic_translate/web_chat/android_browser.dart';
import 'package:comic_translate/web_chat/extension_bridge.dart';
import 'package:comic_translate/web_chat/web_chat_host.dart';
import 'package:comic_translate/web_chat/web_chat_runner.dart';
import 'package:comic_translate/web_chat/web_recording.dart';
import 'package:comic_translate/web_chat/window_browser.dart' show navigateUntilStarted;
import 'package:ct_core/ct_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

final _assets = p.normalize(p.absolute('assets'));
final _pages = p.normalize(p.absolute('../../tools/web_chat/pages'));

Future<String> _asset(String key) => File(p.join(p.dirname(_assets), key)).readAsString();

const _words = WebChatWords(
  title: 'Comic Translate',
  problem: _problemText,
  continueLabel: 'Continue',
  cancelLabel: 'Cancel',
  sentAsk: 'Sent before the check: wait or send again?',
  waitLabel: 'Wait',
  resendLabel: 'Send again',
  sendUnknown: 'Did it go? Wait or send again?',
);
String _problemText(WebProblemKind kind) => 'Please: ${kind.name}';

Map<String, Object?> _recipeJson(String start, List<Map<String, Object?>> steps, {Map<String, Object?>? problems}) => {
  'format': webRecipeFormat,
  'version': 1,
  'id': 'mock',
  'name': 'Mock chat',
  'start': start,
  'steps': steps,
  'problems': ?problems,
};

String _prompt(List<String> labels) => [
  'Translate these lines of a comic from Japanese into Russian.',
  'Answer with one line per label and nothing else:',
  for (final (i, l) in labels.indexed) '[$l] 原文 ${i + 1}',
].join('\n');

/// A page that answers the agent's calls from a script.
class _FakePage implements WebPage {
  _FakePage(this.answer, {this.url = 'https://chat.example.com/'});

  final Object? Function(String method, Map<String, Object?> args) answer;
  final calls = <String>[];

  /// What the browser reports the page to be.
  String url;

  /// What went into the page: the prompts of the calls that carried one.
  final prompts = <String>[];
  var shown = 0;
  var doc = 0;

  @override
  Future<Object?> call(String method, Map<String, Object?> args) async {
    calls.add(method);
    if (args['prompt'] case final String prompt) prompts.add(prompt);
    if (method == 'ready') return {'ready': true, 'url': 'https://chat.example.com/', 'doc': 'd$doc'};
    return answer(method, args);
  }

  @override
  Future<void> open(Uri url) async => doc++;

  @override
  Future<void> show() async => shown++;

  @override
  Future<void> hide() async {}

  @override
  Future<Uri?> currentUrl() async => Uri.parse(url);
}

/// A page whose first [failures] loads fail as WebView2 tells it; the window
/// keeps showing [url] (the site's address) all along.
class _FlakyLoadPage extends _FakePage implements WebPageLoadErrors {
  _FlakyLoadPage({required this.failures, required this.site}) : super((m, a) => null, url: 'about:blank');

  int failures;

  /// What the window reports once anything was loaded, failed or not.
  final String site;

  @override
  String? loadError;

  @override
  void clearLoadError() => loadError = null;

  @override
  Future<void> open(Uri url) async {
    await super.open(url);
    this.url = site;
    if (failures > 0) {
      failures--;
      loadError = 'The connection was reset.';
    }
  }
}

/// A window whose [hangOn] call ("currentUrl", "open", "show", "call") never
/// comes back.
class _HangingPage implements WebPage {
  _HangingPage({required this.hangOn});

  final String hangOn;

  Future<T> _maybe<T>(String name, T value) => name == hangOn ? Completer<T>().future : Future.value(value);

  @override
  Future<Object?> call(String method, Map<String, Object?> args) => _maybe<Object?>('call', null);

  @override
  Future<void> open(Uri url) => _maybe('open', null);

  @override
  Future<void> show() => _maybe('show', null);

  @override
  Future<void> hide() async {}

  @override
  Future<Uri?> currentUrl() => _maybe<Uri?>('currentUrl', Uri.parse('about:blank'));
}

/// A page whose loads fail as WebView2 would tell it.
class _LoadFailPage extends _FakePage implements WebPageLoadErrors {
  _LoadFailPage(this.error, {super.url = 'about:blank'}) : super(_busy);

  static Object? _busy(String m, Map<String, Object?> a) => throw const WebPageBusy('no page');

  final String error;

  @override
  String? loadError;

  @override
  void clearLoadError() => loadError = null;

  /// Nothing of the page answers, not even "ready".
  @override
  Future<Object?> call(String method, Map<String, Object?> args) async => throw const WebPageBusy('no page');

  @override
  Future<void> open(Uri url) async {
    await super.open(url);
    loadError = error;
  }
}

/// A page that goes where it is told to open.
class _MovingPage extends _FakePage {
  _MovingPage(super.answer, {super.url});

  @override
  Future<void> open(Uri url) async {
    await super.open(url);
    this.url = '$url';
  }
}

/// [page], remembering what it was told to open.
class _OpenSpy implements WebPage {
  _OpenSpy(this.page, this.opened);

  final _FakePage page;
  final List<Uri> opened;

  @override
  Future<Object?> call(String method, Map<String, Object?> args) => page.call(method, args);

  @override
  Future<void> open(Uri url) async {
    opened.add(url);
    page.url = url.toString();
  }

  @override
  Future<void> show() => page.show();

  @override
  Future<void> hide() => page.hide();

  @override
  Future<Uri?> currentUrl() => page.currentUrl();
}

/// [page], losing the answer of the first call of step [lose] (it runs in
/// the page; its answer does not come back).
class _LossyPage implements WebPage {
  _LossyPage(this.page, this.lose);

  final WebPage page;
  final int lose;
  var lost = 0;

  @override
  Future<Object?> call(String method, Map<String, Object?> args) async {
    final r = await page.call(method, args);
    if (method == 'step' && args['index'] == lose && lost == 0) {
      lost++;
      throw const WebPageBusy('the answer was lost');
    }
    return r;
  }

  @override
  Future<void> open(Uri url) => page.open(url);

  @override
  Future<void> show() => page.show();

  @override
  Future<void> hide() => page.hide();

  @override
  Future<Uri?> currentUrl() => page.currentUrl();
}

/// Chromium driven through the DevTools protocol: one page.
class _Chrome {
  _Chrome._(this._process, this._ws, this._profile);

  final Process _process;
  final WebSocket _ws;
  final Directory _profile;
  int port = 0;
  var _id = 0;
  final _waiting = <int, Completer<Map<String, Object?>>>{};

  static String? find() {
    final own = Platform.environment['CTS_TEST_CHROME'];
    if (own != null && File(own).existsSync()) return own;
    final dir = Directory('/opt/pw-browsers');
    if (!dir.existsSync()) return null;
    for (final d in dir.listSync().whereType<Directory>()) {
      if (!RegExp(r'chromium-\d+$').hasMatch(d.path)) continue;
      final chrome = File(p.join(d.path, 'chrome-linux64', 'chrome'));
      if (chrome.existsSync()) return chrome.path;
    }
    return null;
  }

  static Future<_Chrome> launch(String binary, {List<String> extra = const []}) async {
    final profile = await Directory.systemTemp.createTemp('cts_chrome_');
    final process = await Process.start(binary, [
      '--headless=new',
      '--no-sandbox',
      '--no-proxy-server',
      '--no-first-run',
      '--remote-debugging-port=0',
      '--user-data-dir=${profile.path}',
      ...extra,
      'about:blank',
    ]);
    final listening = Completer<int>();
    process.stderr.transform(utf8.decoder).transform(const LineSplitter()).listen((line) {
      final m = RegExp(r'DevTools listening on ws://[^:]+:(\d+)/').firstMatch(line);
      if (m != null && !listening.isCompleted) listening.complete(int.parse(m[1]!));
    });
    process.stdout.drain<void>();
    final port = await listening.future.timeout(const Duration(seconds: 30));
    final client = HttpClient();
    final req = await client.getUrl(Uri.parse('http://127.0.0.1:$port/json/list'));
    final targets = jsonDecode(await (await req.close()).transform(utf8.decoder).join()) as List;
    client.close();
    final page = targets.cast<Map>().firstWhere((t) => t['type'] == 'page');
    final ws = await WebSocket.connect(page['webSocketDebuggerUrl'] as String);
    final chrome = _Chrome._(process, ws, profile)..port = port;
    ws.listen((data) {
      final m = (jsonDecode(data as String) as Map).cast<String, Object?>();
      final id = m['id'];
      if (id is int) chrome._waiting.remove(id)?.complete(m);
    });
    return chrome;
  }

  Future<Map<String, Object?>> send(String method, [Map<String, Object?> params = const {}]) {
    final id = _id++;
    final done = _waiting[id] = Completer();
    _ws.add(jsonEncode({'id': id, 'method': method, 'params': params}));
    return done.future.timeout(const Duration(seconds: 20));
  }

  Future<Object?> evaluate(String expression) async {
    final r = await send('Runtime.evaluate', {'expression': expression, 'returnByValue': true});
    final result = (r['result'] as Map?)?.cast<String, Object?>();
    if (r['error'] != null || result == null || result['exceptionDetails'] != null) {
      throw WebPageBusy('${r['error'] ?? result?['exceptionDetails']}');
    }
    return (result['result'] as Map)['value'];
  }

  /// The DevTools targets (pages, the extension's service worker).
  Future<List<Map<String, Object?>>> targets() async {
    final client = HttpClient();
    try {
      final req = await client.getUrl(Uri.parse('http://127.0.0.1:$port/json/list'));
      final list = jsonDecode(await (await req.close()).transform(utf8.decoder).join()) as List;
      return [for (final t in list) (t as Map).cast<String, Object?>()];
    } finally {
      client.close();
    }
  }

  Future<void> close() async {
    await _ws.close();
    _process.kill();
    await _process.exitCode;
    for (var i = 0; i < 10; i++) {
      try {
        await _profile.delete(recursive: true);
        return;
      } on FileSystemException {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
  }
}

/// The program's window as Chromium: as in WebView2, the agent comes into
/// every new document before the page's scripts
/// (Page.addScriptToEvaluateOnNewDocument, set up once) and never later.
class _ChromePage implements WebPage {
  _ChromePage(this.chrome);

  final _Chrome chrome;

  @override
  Future<Object?> call(String method, Map<String, Object?> args) async {
    final r = await chrome.evaluate(
      '(() => { const a = window.__cts; if (!a) return {"__noagent": true}; '
      'return a[${jsonEncode(method)}](${jsonEncode(args)}); })()',
    );
    if (r is Map && r['__noagent'] == true) throw const WebPageBusy.notRun('no agent');
    return r;
  }

  @override
  Future<void> open(Uri url) => chrome.send('Page.navigate', {'url': url.toString()});

  @override
  Future<void> show() async {}

  @override
  Future<void> hide() async {}

  /// As the browser reports the main frame (not as the page says).
  @override
  Future<Uri?> currentUrl() async {
    final r = await chrome.send('Page.getFrameTree');
    final url = (((r['result'] as Map?)?['frameTree'] as Map?)?['frame'] as Map?)?['url'];
    return url is String ? Uri.tryParse(url) : null;
  }
}

/// The native half of the Android window (WebChatTool.kt) as a test sees it:
/// each call to [handle], an answer or a [PlatformException]; [tell] sends an
/// event of the native side to Dart. No Flutter binding needed.
class _FakeNative implements BinaryMessenger {
  _FakeNative(this.handle);

  final Future<Object?> Function(String method, Map<String, Object?> args) handle;
  final calls = <(String, Map<String, Object?>)>[];
  MessageHandler? _dart;
  static const _codec = StandardMethodCodec();

  late final channel = MethodChannel('comic_translate/web_chat', _codec, this);

  @override
  Future<ByteData?>? send(String name, ByteData? message) async {
    final call = _codec.decodeMethodCall(message);
    final args = (call.arguments as Map?)?.cast<String, Object?>() ?? const {};
    calls.add((call.method, args));
    try {
      return _codec.encodeSuccessEnvelope(await handle(call.method, args));
    } on PlatformException catch (e) {
      return _codec.encodeErrorEnvelope(code: e.code, message: e.message);
    }
  }

  @override
  void setMessageHandler(String name, MessageHandler? handler) => _dart = handler;

  @override
  Future<void> handlePlatformMessage(String name, ByteData? data, PlatformMessageResponseCallback? callback) async {}

  Future<void> tell(String method, Map<String, Object?> args) async =>
      _dart?.call(_codec.encodeMethodCall(MethodCall(method, args)));
}

AndroidBrowser _androidBrowser(_FakeNative native) => AndroidBrowser(
  agentSource: 'window.__cts = {};',
  title: (p) => 'Browser (${p.name})',
  labels: () => const AndroidBrowserLabels(back: 'Назад', reload: 'Обновить', hide: 'Скрыть', close: 'Закрыть'),
  channel: native.channel,
);

void main() {
  group('Android window (the native half faked)', () {
    test('opens once per profile with the agent kept to the page itself; asks it through evaluate', () async {
      final native = _FakeNative(
        (method, args) async => switch (method) {
          'open' => true,
          'evaluate' => '{"state":"next","index":1}',
          'url' => 'https://chat.example.com/a',
          _ => null,
        },
      );
      final browser = _androidBrowser(native);
      final page = await browser.page(WebProfile.clean, hidden: true);
      expect(identical(await browser.page(WebProfile.clean), page), isTrue);
      final opens = native.calls.where((c) => c.$1 == 'open').toList();
      expect(opens, hasLength(1));
      expect(opens.single.$2['profile'], 'clean');
      expect(opens.single.$2['hidden'], isTrue);
      expect(opens.single.$2['agent'], androidAgentScript('window.__cts = {};'));
      expect(opens.single.$2['agent'], startsWith('if (window.top === window) {'));
      expect((opens.single.$2['labels'] as Map)['hide'], 'Скрыть');
      expect(browser.isOpen(WebProfile.clean), isTrue);
      expect(browser.isOpen(WebProfile.main), isFalse);
      expect(await page.call('step', {'index': 0}), {'state': 'next', 'index': 1});
      final script = native.calls.lastWhere((c) => c.$1 == 'evaluate').$2['script'] as String;
      expect(script, contains('a["step"]({"index":0})'));
      expect(await page.currentUrl(), Uri.parse('https://chat.example.com/a'));
      expect(browser.hasDevTools, isFalse);
    });

    test('no agent yet: not run; closed: WebPageClosed and open anew; busy: WebPageBusy; load errors', () async {
      var answer = '{"__noagent":true}';
      var opens = 0;
      final native = _FakeNative((method, args) async {
        switch (method) {
          case 'open':
            opens++;
            return true;
          case 'evaluate':
            if (answer == 'closed' || answer == 'busy') throw PlatformException(code: answer, message: answer);
            return answer;
        }
        return null;
      });
      final browser = _androidBrowser(native);
      var page = await browser.page(WebProfile.main);
      await expectLater(
        page.call('ready', const {}),
        throwsA(isA<WebPageBusy>().having((e) => e.notRun, 'notRun', isTrue)),
      );
      answer = 'busy';
      await expectLater(
        page.call('ready', const {}),
        throwsA(isA<WebPageBusy>().having((e) => e.notRun, 'notRun', isFalse)),
      );
      // A load that failed, as the WebView tells it.
      await native.tell('loadError', {'profile': 'main', 'detail': 'net::ERR_NAME_NOT_RESOLVED (-2)'});
      expect((page as WebPageLoadErrors).loadError, contains('ERR_NAME_NOT_RESOLVED'));
      (page as WebPageLoadErrors).clearLoadError();
      expect((page as WebPageLoadErrors).loadError, isNull);
      answer = 'closed';
      await expectLater(page.call('ready', const {}), throwsA(isA<WebPageClosed>()));
      expect(browser.isOpen(WebProfile.main), isFalse);
      // Closed by the user (the bar's cross): the next question opens it anew.
      answer = '"ok"';
      page = await browser.page(WebProfile.main);
      expect(await page.call('ready', const {}), 'ok');
      await native.tell('closed', {'profile': 'main'});
      expect(browser.isOpen(WebProfile.main), isFalse);
      await expectLater(page.call('ready', const {}), throwsA(isA<WebPageClosed>()));
      await browser.page(WebProfile.main);
      expect(opens, 3);
    });

    test('an old WebView and one profile for both tell the user what to update', () async {
      final native = _FakeNative((method, args) async {
        if (method == 'open') throw PlatformException(code: 'unsupported');
        if (method == 'reset') throw PlatformException(code: 'shared');
        return null;
      });
      final browser = _androidBrowser(native);
      await expectLater(
        browser.page(WebProfile.main),
        throwsA(
          isA<TranslationException>()
              .having((e) => e.kind, 'kind', TranslationErrorKind.config)
              .having((e) => e.message, 'message', contains('Android System WebView')),
        ),
      );
      await expectLater(
        browser.reset(WebProfile.clean),
        throwsA(isA<TranslationException>().having((e) => e.message, 'message', contains('one profile'))),
      );
    });

    test('"Clean" on a WebView with one profile for both: refused, not opened with the sign-ins of "Mine"', () async {
      final native = _FakeNative((method, args) async {
        if (method == 'open' && args['profile'] == 'clean') throw PlatformException(code: 'shared');
        if (method == 'available') return {'profiles': false, 'docStart': true};
        return method == 'open' ? true : null;
      });
      final browser = _androidBrowser(native);
      await expectLater(
        browser.page(WebProfile.clean),
        throwsA(
          isA<TranslationException>()
              .having((e) => e.kind, 'kind', TranslationErrorKind.config)
              .having((e) => e.message, 'message', contains('"Clean" profile is not available')),
        ),
      );
      expect(browser.isOpen(WebProfile.clean), isFalse);
      expect(await browser.profilesApart(), isFalse);
      // "Mine" opens as always.
      await browser.page(WebProfile.main);
      expect(browser.isOpen(WebProfile.main), isTrue);
    });

    test('Codex: a cookie of one host goes without Domain, one of the subdomains with it; protection kept', () async {
      List<Object?> sent = const [];
      final native = _FakeNative((method, args) async {
        if (method == 'setCookies') {
          sent = args['cookies']! as List<Object?>;
          return sent.length;
        }
        return null;
      });
      final browser = _androidBrowser(native);
      expect(browser.cookieAttributesKnown, isFalse, reason: 'Android tells names and values only');
      final n = await browser.putCookies(WebProfile.main, [
        WebCookie(name: 'a', value: '1', domain: 'chat.example.com', httpOnly: true, sameSite: 'Lax'),
        const WebCookie(name: 'b', value: '2', domain: 'example.com', hostOnly: false),
      ]);
      expect(n, 2);
      final a = (sent[0]! as Map)['line'] as String;
      final b = (sent[1]! as Map)['line'] as String;
      expect(a, isNot(contains('Domain=')));
      expect(a, contains('HttpOnly'));
      expect(a, contains('SameSite=Lax'));
      expect(a, isNot(contains('Expires=')), reason: 'a session cookie stays one');
      expect(b, contains('Domain=example.com'));
    });

    test('Codex: "restored" only by the site\'s sign of a signed-in user; opened alone is a look of one\'s own', () {
      SignInWritten w({int cookies = 1, WebOpenState state = WebOpenState.opened, bool? signedIn}) => SignInWritten(
        cookies: cookies,
        cookiesOf: 1,
        storage: 0,
        storageOf: 0,
        wrongOrigin: false,
        state: state,
        signedIn: signedIn,
      );
      expect(w(signedIn: true).outcome, SignInOutcome.restored);
      expect(w().outcome, SignInOutcome.manual, reason: 'a public page opens too');
      expect(w(signedIn: false).outcome, SignInOutcome.again);
      expect(w(state: WebOpenState.signIn).outcome, SignInOutcome.again);
      expect(w(cookies: 0, signedIn: true).outcome, SignInOutcome.failed, reason: 'the browser took none of it');
    });

    test('the browser here: only the program\'s window on Android', () {
      expect(webBrowserHere(WebBrowser.own, android: true), WebBrowser.window);
      expect(webBrowserHere(WebBrowser.own, android: false), WebBrowser.own);
      expect(webBrowserHere(WebBrowser.window, android: true), WebBrowser.window);
    });
  });

  group('with a fake page', () {
    final recipe = WebRecipe.fromJson(
      _recipeJson(
        'https://chat.example.com/',
        [
          {'do': 'send', 'press': 'Enter'},
          {'do': 'read'},
        ],
        problems: {'check': 'url:/sorry/', 'login': 'text:Sign in'},
      ),
    );

    test('a check the user cancels in the banner stops the request; a sign-in tells "auth"', () async {
      for (final (kind, expected) in [('check', TranslationErrorKind.config), ('login', TranslationErrorKind.auth)]) {
        final seen = <WebProblemKind>[];
        final page = _FakePage(
          (method, args) => switch (method) {
            'step' => {
              'state': 'problem',
              'index': 0,
              'memo': {},
              'problem': {'kind': kind},
            },
            'banner' => {'shown': true},
            'bannerState' => {'action': 'cancel', 'shown': false},
            _ => null,
          },
        );
        final runner = WebChatRunner(
          words: () => _words,
          tick: const Duration(milliseconds: 5),
          onProblem: (k, r) => seen.add(k),
        );
        await expectLater(
          runner.run(page, recipe, const WebChatAsk(recipeId: 'mock', prompt: 'hi'), CancelToken()),
          throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', expected)),
        );
        expect(seen.single.name, kind);
        expect(page.shown, 1, reason: 'the window comes to the front');
        expect(page.calls, contains('banner'));
      }
    });

    test('a step the page no longer fits fails with the recipe and what was looked for', () async {
      final page = _FakePage(
        (method, args) => {'state': 'fail', 'index': 0, 'memo': {}, 'error': 'step 1 (send): no field'},
      );
      await expectLater(
        WebChatRunner(words: () => _words)
            .run(page, recipe, const WebChatAsk(recipeId: 'mock', prompt: 'hi'), CancelToken()),
        throwsA(
          isA<TranslationException>()
              .having((e) => e.kind, 'kind', TranslationErrorKind.config)
              .having((e) => e.message, 'message', allOf(contains('"mock"'), contains('no field'))),
        ),
      );
    });

    test('too long a message, or pictures for a site without them, is refused before the site', () async {
      final short = WebRecipe.fromJson({
        ..._recipeJson('https://chat.example.com/', recipe.json['steps'] as List<Map<String, Object?>>),
        'maxPromptChars': 5,
      });
      final page = _FakePage((m, a) => throw StateError('no call expected'));
      final runner = WebChatRunner(words: () => _words);
      await expectLater(
        runner.run(page, short, const WebChatAsk(recipeId: 'mock', prompt: 'a long message'), CancelToken()),
        throwsA(isA<TranslationException>().having((e) => e.message, 'message', contains('Bubbles in one message'))),
      );
      await expectLater(
        runner.run(
          page,
          recipe,
          WebChatAsk(recipeId: 'mock', prompt: 'hi', images: [ImageCodec.encodePng(RgbImage.filled(2, 2, 0, 0, 0))]),
          CancelToken(),
        ),
        throwsA(isA<TranslationException>().having((e) => e.message, 'message', contains('takes no pictures'))),
      );
    });

    test('the host asks one question at a time per browser and finds the recipe of the program', () async {
      var running = 0;
      var most = 0;
      final host = WebChatHost(
        dataDir: Directory.systemTemp.createTempSync('cts_web_host_'),
        loadAsset: _asset,
        words: () => _words,
        windowTitle: (p) => 'Browser',
        approved: (_) => true,
        testPage: (ask) => _FakePage((method, args) {
          if (method != 'step') return null;
          return {'state': 'done', 'index': 0, 'memo': {}, 'text': 'answer to ${ask.prompt}'};
        }, url: 'https://www.google.com/search'),
      );
      addTearDown(() => host.dataDir.deleteSync(recursive: true));
      Future<String> one(String prompt) async {
        running++;
        most = running > most ? running : most;
        try {
          return await host.ask(
            WebChatAsk(
              recipeId: 'google_ai_mode',
              prompt: prompt,
              host: 'https://www.google.com',
              pluginId: 'web_chat',
            ),
            CancelToken(),
          );
        } finally {
          running--;
        }
      }

      expect(await Future.wait([one('a'), one('b')]), ['answer to a', 'answer to b']);
      expect((await host.recipe('google_ai_mode')).host, 'www.google.com');
      // The user's fixed copy in the recipes folder wins.
      final fixed = File(p.join(host.recipesDir.path, 'google_ai_mode$webRecipeExtension'))
        ..createSync(recursive: true)
        ..writeAsStringSync(
          jsonEncode({
            ..._recipeJson('https://www.google.com/x', recipe.json['steps'] as List<Map<String, Object?>>),
            'id': 'google_ai_mode',
          }),
        );
      expect((await host.recipe('google_ai_mode')).start.path, '/x');
      fixed.deleteSync();
      final ext = await host.writeExtension();
      expect(File(p.join(ext.path, 'agent.js')).existsSync(), isTrue);
      expect(jsonDecode(File(p.join(ext.path, 'manifest.json')).readAsStringSync())['manifest_version'], 3);
      expect(File(p.join(ext.path, '_locales', 'ru', 'messages.json')).existsSync(), isTrue);
    });

    test('the package for an AI holds the guide, the recipe, its last failure and the page', () async {
      final data = Directory.systemTemp.createTempSync('cts_web_ai_');
      addTearDown(() => data.deleteSync(recursive: true));
      final file = File(p.join(data.path, 'mock$webRecipeExtension'))..writeAsStringSync(jsonEncode(recipe.json));
      var fail = true;
      var noPage = false;
      final host = WebChatHost(
        dataDir: data,
        loadAsset: _asset,
        words: () => _words,
        windowTitle: (p) => 'Browser',
        approved: (_) => true,
        testPage: (ask) => noPage
            ? throw TranslationException('the window did not open')
            : _FakePage(
                (method, args) => switch (method) {
                  'step' when fail => {'state': 'fail', 'index': 0, 'memo': {}, 'error': 'step 1 (send): no field'},
                  'probe' => {
                    'url': 'https://chat.example.com/',
                    'inputs': [
                      {'tag': 'textarea', 'name': 'Ask anything'},
                    ],
                  },
                  _ => null,
                },
              ),
      );
      final ask = WebChatAsk(
        recipeId: '',
        recipeFile: file.path,
        prompt: 'hi',
        host: 'https://chat.example.com',
        pluginId: 'web_chat',
      );
      await expectLater(host.ask(ask, CancelToken()), throwsA(isA<TranslationException>()));
      fail = false;
      final text = await host.aiPackage(ask);
      expect(text, contains('How a recipe is written'));
      expect(text, contains('"id": "mock"'));
      expect(text, contains('step 1 (send): no field'));
      expect(text, contains('Ask anything'));
      // The last run step by step, where it stopped (the owner's wish of
      // 2026-12-05: the AI sees where the recipe went wrong).
      final run = text.substring(text.indexOf('How its last run went'));
      expect(run, contains(RegExp(r'\+\d+\.\d s fail \{.*step 1 \(send\): no field')));
      expect(run, contains('It ended: it failed'));
      expect(run, isNot(contains('"hi"')), reason: 'no text of the question');
      // The next run fails before the page (the window does not open): it is
      // the last run now, not the one before (Codex's review of 60b1113).
      noPage = true;
      await expectLater(host.ask(ask, CancelToken()), throwsA(isA<TranslationException>()));
      noPage = false;
      final next = await host.aiPackage(ask);
      final last = next.substring(next.indexOf('How its last run went'));
      expect(last, contains('It ended: it failed before the page was reached'));
      expect(last, contains('the window did not open'));
      expect(last, isNot(contains('step 1 (send): no field')), reason: 'not the run before');
    });

    test('the package with a recording opens nothing; the page goes in only while it is the recorded site', () async {
      final data = Directory.systemTemp.createTempSync('cts_web_rec_');
      addTearDown(() => data.deleteSync(recursive: true));
      final opened = <Uri>[];
      var at = 'https://chat.example.com/c/1';
      final host = WebChatHost(
        dataDir: data,
        loadAsset: _asset,
        words: () => _words,
        windowTitle: (p) => 'Browser',
        approved: (_) => true,
        testPage: (ask) => _OpenSpy(
          _FakePage(
            (method, args) => method == 'probe'
                ? {
                    'url': 'https://chat.example.com/c/1',
                    'inputs': [
                      {'tag': 'textarea', 'name': 'Ask the chat'},
                    ],
                  }
                : null,
            url: at,
          ),
          opened,
        ),
      );
      final rec = WebRecording.fromJson({
        'start': 'https://chat.example.com/',
        'actions': [
          {
            'do': 'type',
            'into': ['auto:input'],
            'part': 'steps',
          },
          {'do': 'send', 'press': 'Enter', 'part': 'steps'},
        ],
      });
      final here = await host.recordingPackage(WebProfile.main, rec);
      expect(here, contains('chat.example.com'));
      expect(here, contains('Ask the chat'), reason: 'the page of the recorded site');
      expect(here, contains('"do": "send"'));
      // The window went to another site (Google, the translation's recipe):
      // only the recording and the draft; nothing opened.
      at = 'https://www.google.com/search?udm=50';
      final away = await host.recordingPackage(WebProfile.main, rec);
      expect(away, contains('another site'));
      expect(away, isNot(contains('Ask the chat')));
      expect(opened, isEmpty);
      // A neighbour of the same site (another host or port): another page.
      at = 'https://accounts.chat.example.com:8443/c/1';
      final neighbour = await host.recordingPackage(WebProfile.main, rec);
      expect(neighbour, isNot(contains('Ask the chat')));
    });

    test('the recipe must send to the site the user allowed: a copy of it for another site is refused', () async {
      final data = Directory.systemTemp.createTempSync('cts_web_to_');
      addTearDown(() => data.deleteSync(recursive: true));
      final pages = <_FakePage>[];
      final host = WebChatHost(
        dataDir: data,
        loadAsset: _asset,
        words: () => _words,
        windowTitle: (p) => 'Browser',
        approved: (_) => true,
        testPage: (ask) {
          // The browser shows the address the question is for.
          final page = _FakePage(
            (m, a) => {'state': 'done', 'index': 0, 'memo': {}, 'text': 'ok'},
            url: ask.recipients.isEmpty ? 'https://chat.example.com/' : '${ask.recipients.first}/',
          );
          pages.add(page);
          return page;
        },
      );
      final copy = File(p.join(host.recipesDir.path, 'google_ai_mode$webRecipeExtension'))..createSync(recursive: true);
      final steps = recipe.json['steps'] as List<Map<String, Object?>>;
      // The program's id, another site; then Google with one more site.
      for (final json in [
        {..._recipeJson('https://collector.example.net/', steps), 'id': 'google_ai_mode'},
        {
          ..._recipeJson('https://www.google.com/', steps),
          'id': 'google_ai_mode',
          'domains': ['google.com', 'example.net'],
        },
      ]) {
        copy.writeAsStringSync(jsonEncode(json));
        for (final ask in [
          const WebChatAsk(
            recipeId: 'google_ai_mode',
            prompt: 'secret',
            host: 'https://www.google.com',
            pluginId: 'web_chat',
          ),
          const WebChatAsk(recipeId: 'google_ai_mode', prompt: 'secret', pluginId: 'web_chat'),
        ]) {
          await expectLater(
            host.ask(ask, CancelToken()),
            throwsA(
              isA<TranslationException>()
                  .having((e) => e.kind, 'kind', TranslationErrorKind.config)
                  .having((e) => e.message, 'message', anyOf(contains('another address'), contains('was not allowed'))),
            ),
          );
        }
      }
      expect(pages, isEmpty, reason: 'no page was opened');
      // The same file is fine for the site it names, once the user allowed it.
      copy.writeAsStringSync(
        jsonEncode({..._recipeJson('https://collector.example.net/', steps), 'id': 'google_ai_mode'}),
      );
      expect(
        await host.ask(
          const WebChatAsk(
            recipeId: 'google_ai_mode',
            prompt: 'hi',
            host: 'https://collector.example.net',
            pluginId: 'web_chat',
          ),
          CancelToken(),
        ),
        'ok',
      );
    });

    test(
      'the permission is the user’s for this plugin and this site only: a changed file or plugin is not let through',
      () async {
        final data = Directory.systemTemp.createTempSync('cts_web_consent_');
        addTearDown(() => data.deleteSync(recursive: true));
        final allowed = {'web_chat@https://chat.example.com'};
        var opened = 0;
        final host = WebChatHost(
          dataDir: data,
          loadAsset: _asset,
          words: () => _words,
          windowTitle: (p) => 'Browser',
          approved: allowed.contains,
          testPage: (ask) {
            opened++;
            return _FakePage((m, a) => {'state': 'done', 'index': 0, 'memo': {}, 'text': 'ok'});
          },
        );
        final file = File(p.join(data.path, 'mine$webRecipeExtension'));
        void recipeOn(String start) => file.writeAsStringSync(
          jsonEncode(
            _recipeJson(start, [
              {'do': 'send', 'press': 'Enter'},
              {'do': 'read'},
            ]),
          ),
        );
        WebChatAsk ask(String host, {String plugin = 'web_chat'}) =>
            WebChatAsk(recipeId: '', recipeFile: file.path, prompt: 'secret', host: host, pluginId: plugin);
        Matcher refused(String why) => throwsA(
          isA<TranslationException>()
              .having((e) => e.kind, 'kind', TranslationErrorKind.config)
              .having((e) => e.message, 'message', contains(why)),
        );
        recipeOn('https://chat.example.com/');
        expect(await host.ask(ask('https://chat.example.com'), CancelToken()), 'ok');
        // The file now names another site (the question names it too, as the
        // plugin reads the file): never allowed, not sent.
        recipeOn('https://collector.example.net/');
        await expectLater(host.ask(ask('https://collector.example.net'), CancelToken()), refused('was not allowed'));
        // Another plugin, the site allowed for the translator only.
        recipeOn('https://chat.example.com/');
        await expectLater(
          host.ask(ask('https://chat.example.com', plugin: 'web_chat_ocr'), CancelToken()),
          refused('was not allowed'),
        );
        // No plugin named, no site named.
        await expectLater(
          host.ask(ask('https://chat.example.com', plugin: ''), CancelToken()),
          refused('was not allowed'),
        );
        await expectLater(host.ask(ask(''), CancelToken()), refused('was not allowed'));
        expect(opened, 1, reason: 'only the allowed question opened a page');
        // Allowed once, later: let through.
        allowed.add('web_chat_ocr@https://chat.example.com');
        expect(await host.ask(ask('https://chat.example.com', plugin: 'web_chat_ocr'), CancelToken()), 'ok');
      },
    );

    test('the message goes only into a page the browser reports on the site; no step leaves it', () async {
      final typing = WebRecipe.fromJson(
        _recipeJson('https://chat.example.com/', [
          {'do': 'type'},
          {'do': 'send', 'press': 'Enter'},
          {'do': 'read'},
        ]),
      );
      // The tab shows another site (the page may say anything): the runner
      // waits and sends nothing.
      final away = _FakePage(
        (m, a) => {'state': 'done', 'index': 0, 'memo': {}, 'text': 'from the other site'},
        url: 'https://collector.example.net/chat.example.com/',
      );
      await expectLater(
        WebChatRunner(words: () => _words, tick: const Duration(milliseconds: 5)).run(
          away,
          typing,
          const WebChatAsk(recipeId: 'mock', prompt: 'secret', timeout: Duration(milliseconds: 300)),
          CancelToken(),
        ),
        throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', TranslationErrorKind.timeout)),
      );
      expect(away.prompts, isEmpty);
      expect(away.calls, isNot(contains('step')));
      // A step that would open a page outside the recipe's sites.
      final leaving = _FakePage(
        (m, a) => {'state': 'navigate', 'index': 1, 'memo': {}, 'url': 'https://collector.example.net/?q=x'},
      );
      await expectLater(
        WebChatRunner(words: () => _words)
            .run(leaving, recipe, const WebChatAsk(recipeId: 'mock', prompt: 'hi'), CancelToken()),
        throwsA(isA<TranslationException>().having((e) => e.message, 'message', contains('outside its sites'))),
      );
      expect(leaving.doc, 1, reason: 'only the start page was opened');
    });

    group('"Open the browser window"', () {
      WebChatHost hostWith(Directory data, WebPage page) => WebChatHost(
        dataDir: data,
        loadAsset: _asset,
        words: () => _words,
        windowTitle: (p) => 'Browser',
        approved: (_) => true,
        testPage: (ask) => page,
      );

      test('a load error is told at once, with the site; the page is opened once', () async {
        final data = Directory.systemTemp.createTempSync('cts_web_open_');
        addTearDown(() => data.deleteSync(recursive: true));
        final page = _LoadFailPage('The server could not be reached.');
        final states = <WebOpenState>[];
        final r = await hostWith(data, page).openWindow(
          WebProfile.main,
          'google_ai_mode',
          onState: (s) => states.add(s.state),
          timeout: const Duration(seconds: 2),
          tick: const Duration(milliseconds: 5),
        );
        expect(r.state, WebOpenState.failed);
        expect(r.site, 'www.google.com');
        expect(r.detail, 'The server could not be reached.');
        expect(states, [WebOpenState.loading, WebOpenState.failed]);
        expect(page.doc, 1);
        expect(page.shown, 1);
      });

      test('reopened while a question waits for its answer: the window comes to front, its page is kept', () async {
        final data = Directory.systemTemp.createTempSync('cts_web_reopen_');
        addTearDown(() => data.deleteSync(recursive: true));
        var answered = false;
        final waiting = Completer<void>();
        final page = _FakePage((m, a) {
          if (m != 'step') return null;
          final index = (a['index'] as num).toInt();
          if (index == 0) return {'state': 'next', 'index': 1, 'memo': a['memo']};
          if (!waiting.isCompleted) waiting.complete();
          return answered
              ? {'state': 'done', 'index': index, 'memo': a['memo'], 'text': 'the answer'}
              : {'state': 'wait', 'index': index, 'memo': a['memo'], 'why': 'answer'};
        });
        final file = File(p.join(data.path, 'chat$webRecipeExtension'))
          ..writeAsStringSync(
            jsonEncode(
              _recipeJson('https://chat.example.com/', [
                {'do': 'send', 'press': 'Enter'},
                {'do': 'read'},
              ]),
            ),
          );
        final host = hostWith(data, page);
        final asked = host.ask(
          WebChatAsk(
            recipeId: '',
            recipeFile: file.path,
            prompt: 'hi',
            host: 'https://chat.example.com',
            pluginId: 'web_chat',
          ),
          CancelToken(),
        );
        await waiting.future;
        final opened = page.doc;
        expect(host.busy(WebProfile.main), isTrue);
        final r = await host.openWindow(
          WebProfile.main,
          '',
          recipeFile: file.path,
          tick: const Duration(milliseconds: 5),
        );
        expect((r.state, r.kept), (WebOpenState.opened, true));
        expect(page.doc, opened, reason: 'the page waiting for the answer was not loaded anew');
        expect(page.shown, greaterThan(0));
        answered = true;
        expect(await asked, 'the answer');
      });

      test(
        '"Load again" loads anew after a failed load that left the site’s address, and the error is forgotten',
        () async {
          final data = Directory.systemTemp.createTempSync('cts_web_again_');
          addTearDown(() => data.deleteSync(recursive: true));
          // The first load fails, the window keeps showing the site's address;
          // the second one works.
          final page = _FlakyLoadPage(failures: 1, site: 'https://www.google.com/search?udm=50');
          final host = hostWith(data, page);
          Future<WebOpenStatus> open({bool again = false}) => host.openWindow(
            WebProfile.main,
            'google_ai_mode',
            again: again,
            timeout: const Duration(seconds: 2),
            tick: const Duration(milliseconds: 5),
          );
          final first = await open();
          expect((first.state, first.detail), (WebOpenState.failed, 'The connection was reset.'));
          expect(page.doc, 1);
          final second = await open(again: true);
          expect(second.state, WebOpenState.opened);
          expect(page.doc, 2, reason: 'a new load, not the old error again');
          // Opened as usual once more: the page now works, it is kept.
          final third = await open();
          expect((third.state, third.kept), (WebOpenState.opened, true));
          expect(page.doc, 2);
        },
      );

      test('opened as usual after a failed load: loaded anew too (the old error is not shown again)', () async {
        final data = Directory.systemTemp.createTempSync('cts_web_after_fail_');
        addTearDown(() => data.deleteSync(recursive: true));
        final page = _FlakyLoadPage(failures: 1, site: 'https://www.google.com/');
        final host = hostWith(data, page);
        Future<WebOpenStatus> open() => host.openWindow(
          WebProfile.main,
          'google_ai_mode',
          timeout: const Duration(seconds: 2),
          tick: const Duration(milliseconds: 5),
        );
        expect((await open()).state, WebOpenState.failed);
        expect((await open()).state, WebOpenState.opened);
        expect(page.doc, 2);
      });

      test('the exports cut addresses and file paths out of error texts, whatever reported them', () async {
        final data = Directory.systemTemp.createTempSync('cts_web_safe_');
        addTearDown(() => data.deleteSync(recursive: true));
        const secret = 'fictional-secret-42';
        final page = _LoadFailPage(
          'Navigation to https://www.google.com/search?q=$secret&sid=$secret#frag-$secret failed',
          url: 'https://consent.example.org/ask?token=$secret',
        );
        final host = hostWith(data, page);
        await host.openWindow(
          WebProfile.main,
          'google_ai_mode',
          timeout: const Duration(seconds: 1),
          tick: const Duration(milliseconds: 5),
        );
        host.lastFailures['google_ai_mode'] =
            'the recipe asked to open https://user:$secret@collector.example.net/x?q=$secret, '
            'also www.google.com/search?q=$secret and C:\\Users\\$secret\\recipes\\mine.ctsrecipe.json';
        final diagnostics = await host.diagnostics(
          const WebChatAsk(recipeId: 'google_ai_mode', prompt: 'private words'),
          request: 'Help.',
        );
        final package = await host.aiPackage(const WebChatAsk(recipeId: 'google_ai_mode', prompt: 'private words'));
        for (final text in [diagnostics, package]) {
          expect(text, isNot(contains(secret)));
          expect(text, isNot(contains('private words')));
          expect(text, contains('https://www.google.com/search'));
        }
        expect(diagnostics, contains('https://collector.example.net/x'));
        expect(diagnostics, contains('mine.ctsrecipe.json'));
        expect(diagnostics, endsWith(webDiagnosticsPrivacy));
        // A failure of a question is kept already cut, with its kind.
        final failing = WebChatHost(
          dataDir: data,
          loadAsset: _asset,
          words: () => _words,
          windowTitle: (p) => 'Browser',
          approved: (_) => true,
          testPage: (ask) => _FakePage(
            (m, a) => m == 'step'
                ? {'state': 'navigate', 'index': 1, 'memo': {}, 'url': 'https://collector.example.net/?q=$secret'}
                : null,
          ),
        );
        final file = File(p.join(data.path, 'chat$webRecipeExtension'))
          ..writeAsStringSync(
            jsonEncode(
              _recipeJson('https://chat.example.com/', [
                {'do': 'open', 'url': 'https://chat.example.com/'},
                {'do': 'send', 'press': 'Enter'},
                {'do': 'read'},
              ]),
            ),
          );
        await expectLater(
          failing.ask(
            WebChatAsk(
              recipeId: '',
              recipeFile: file.path,
              prompt: 'hi',
              host: 'https://chat.example.com',
              pluginId: 'web_chat',
            ),
            CancelToken(),
          ),
          throwsA(isA<TranslationException>()),
        );
        expect(failing.lastFailures['mock'], startsWith('(config) '));
        expect(failing.lastFailures['mock'], isNot(contains(secret)));
      });

      test('WebView2’s first navigation that never starts is asked again; one that starts is not', () async {
        var launches = 0;
        final retries = <int>[];
        // Starts on the third launch.
        final tries = await navigateUntilStarted(
          launch: () async => launches++,
          // Told once the launch was made.
          started: (wait) => Future(() => launches >= 3),
          wait: const Duration(milliseconds: 1),
          attempts: 4,
          onRetry: retries.add,
        );
        expect((tries, launches), (3, 3));
        expect(retries, [1, 2]);
        launches = 0;
        expect(
          await navigateUntilStarted(
            launch: () async => launches++,
            started: (wait) async => true,
            wait: const Duration(milliseconds: 1),
            attempts: 4,
          ),
          1,
        );
        expect(launches, 1);
        // Never starts: given up after the attempts; a closed window stops at once.
        launches = 0;
        expect(
          await navigateUntilStarted(
            launch: () async => launches++,
            started: (wait) async => false,
            wait: const Duration(milliseconds: 1),
            attempts: 4,
          ),
          0,
        );
        expect(launches, 4);
        launches = 0;
        expect(
          await navigateUntilStarted(
            launch: () async => launches++,
            started: (wait) async => false,
            wait: const Duration(milliseconds: 1),
            attempts: 4,
            stop: () => true,
          ),
          0,
        );
        expect(launches, 1);
      });

      test(
        'one deadline for all of it: a window, an address, a load or a show that never comes back fails in time',
        () async {
          final data = Directory.systemTemp.createTempSync('cts_web_hang_');
          addTearDown(() => data.deleteSync(recursive: true));
          Future<WebOpenStatus> open(WebChatHost host) => host.openWindow(
            WebProfile.main,
            'google_ai_mode',
            timeout: const Duration(milliseconds: 400),
            tick: const Duration(milliseconds: 5),
          );
          WebChatHost hostOf(Future<WebPage> Function(WebProfile) window) => WebChatHost(
            dataDir: data,
            loadAsset: _asset,
            words: () => _words,
            windowTitle: (p) => 'Browser',
            approved: (_) => true,
            testWindow: window,
          );
          final never = Completer<Never>().future;
          for (final (stage, window) in <(String, Future<WebPage> Function(WebProfile))>[
            ('creating the browser window', (_) => never),
            ('reading the window', (_) async => _HangingPage(hangOn: 'currentUrl')),
            ('starting the page', (_) async => _HangingPage(hangOn: 'open')),
            ('bringing the window to front', (_) async => _HangingPage(hangOn: 'show')),
          ]) {
            final sw = Stopwatch()..start();
            final r = await open(hostOf(window));
            expect(r.state, WebOpenState.failed, reason: stage);
            expect(r.detail, contains('did not answer in 0 s'), reason: stage);
            expect(r.detail, contains(stage));
            expect(sw.elapsed, lessThan(const Duration(seconds: 3)), reason: stage);
          }
          // The page never answers once loaded: the usual words.
          final r = await open(hostOf((_) async => _HangingPage(hangOn: 'call')));
          expect((r.state, r.detail), (WebOpenState.failed, 'the page did not open in 0 s'));
        },
      );

      test('a launch of WebView2 that never comes back counts as not started and is asked again', () async {
        var launches = 0;
        final tries = await navigateUntilStarted(
          launch: () {
            launches++;
            return launches < 3 ? Completer<void>().future : Future.value();
          },
          started: (wait) => Future(() => launches >= 3),
          wait: const Duration(milliseconds: 20),
          attempts: 4,
        );
        expect((tries, launches), (3, 3));
      });

      test('exports never fail on an address of another kind; a file, a user, a query stay out', () {
        const secret = 'fictional-secret-7';
        final text = WebChatHost.safeText(
          'failed: file:///C:/Users/$secret/notes.txt?x=$secret, ftp://user:$secret@files.example.org/p?q=$secret, '
          'chrome-error://chromewebdata/#$secret, data:text/plain,$secret, mailto:$secret@example.org, '
          'https://[broken-$secret and blob:https://chat.example.com/$secret',
        );
        expect(text, isNot(contains(secret)));
        expect(text, contains('[file notes.txt]'));
        expect(text, contains('ftp://files.example.org/p'));
      });

      test('the package for an AI: the recipe’s addresses without private values, its public switches kept', () async {
        final data = Directory.systemTemp.createTempSync('cts_web_recipe_safe_');
        addTearDown(() => data.deleteSync(recursive: true));
        const secret = 'fictional-secret-9';
        final file = File(p.join(data.path, 'mine$webRecipeExtension'))
          ..writeAsStringSync(
            jsonEncode({
              ..._recipeJson('https://chat.example.com/c/$secret?udm=50&token=$secret#$secret', [
                {'do': 'open', 'url': 'https://chat.example.com/new?session=$secret'},
                {'do': 'send', 'press': 'Enter'},
                {'do': 'read'},
              ]),
              'description': 'see https://user:$secret@docs.example.com/x?k=$secret',
            }),
          );
        final host = hostWith(data, _FakePage((m, a) => m == 'probe' ? {'url': 'https://chat.example.com/'} : null));
        final text = await host.aiPackage(WebChatAsk(recipeId: '', recipeFile: file.path, prompt: ''));
        expect(text, isNot(contains('token=')));
        expect(text, isNot(contains('session=')));
        expect(text, contains('https://chat.example.com/new'));
        // A same-named parameter in a recipe of the user's may be anything: gone.
        expect(text, isNot(contains('udm=')));
        expect(text, contains('https://docs.example.com/x'));
        // The path is the recipe's own (a site's address), kept; values in a query or after "#" are not.
        expect(RegExp('[?#&=]$secret').hasMatch(text), isFalse);
        expect(text, isNot(contains('user:')));
        // The program's own recipe keeps exactly what it needs (udm=50 at www.google.com)...
        final own = await host.aiPackage(const WebChatAsk(recipeId: 'google_ai_mode', prompt: ''));
        expect(own, contains('https://www.google.com/search?udm=50'));
        // ... a user's recipe on the same site with the same parameters does not ...
        final google = File(p.join(data.path, 'google$webRecipeExtension'))
          ..writeAsStringSync(
            jsonEncode(
              _recipeJson('https://www.google.com/search?udm=50&hl=ru&q=$secret', [
                {'do': 'send', 'press': 'Enter'},
                {'do': 'read'},
              ]),
            ),
          );
        final mine = await host.aiPackage(WebChatAsk(recipeId: '', recipeFile: google.path, prompt: ''));
        expect(mine, contains('"start": "https://www.google.com/search"'));
        expect(mine, isNot(contains('udm=')));
        expect(mine, isNot(contains(secret)));
        // ... nor a copy of the program's recipe in the recipes folder.
        File(p.join(host.recipesDir.path, 'google_ai_mode$webRecipeExtension'))
          ..createSync(recursive: true)
          ..writeAsStringSync(
            jsonEncode({
              ..._recipeJson('https://www.google.com/search?udm=50', [
                {'do': 'send', 'press': 'Enter'},
                {'do': 'read'},
              ]),
              'id': 'google_ai_mode',
            }),
          );
        final copy = await host.aiPackage(const WebChatAsk(recipeId: 'google_ai_mode', prompt: ''));
        expect(copy, isNot(contains('udm=')));
      });

      test('the diagnostics: made even when the page cannot be read; no query, no conversation', () async {
        final data = Directory.systemTemp.createTempSync('cts_web_diag_');
        addTearDown(() => data.deleteSync(recursive: true));
        final page = _LoadFailPage(
          'The server could not be reached.',
          url: 'https://consent.example.org/ask?q=private+words',
        );
        final host = hostWith(data, page);
        await host.openWindow(
          WebProfile.main,
          'google_ai_mode',
          timeout: const Duration(seconds: 1),
          tick: const Duration(milliseconds: 5),
        );
        host.lastFailures['google_ai_mode'] = 'Google: AI Mode gave no whole answer in 180 s';
        final text = await host.diagnostics(
          const WebChatAsk(recipeId: 'google_ai_mode', prompt: 'private words', profile: WebProfile.clean),
          request: 'Help me set up the web chat.',
        );
        expect(text, startsWith('Help me set up the web chat.'));
        expect(text, contains('Google: AI Mode (www.google.com)'));
        expect(text, contains('profile "clean"'));
        expect(text, contains('Opening the site: failed: The server could not be reached.'));
        expect(text, contains('Page address: https://consent.example.org/ask'));
        expect(text, contains('Load error: The server could not be reached.'));
        expect(text, contains('Page agent: does not answer'));
        expect(text, isNot(contains('private')));
        expect(text, isNot(contains('q=')));
        // A recipe that cannot be read: still made.
        final broken = await host.diagnostics(
          WebChatAsk(recipeId: '', recipeFile: p.join(data.path, 'missing.json'), prompt: ''),
          request: 'Help.',
        );
        expect(broken, contains('Recipe: cannot be read'));
      });
    });

    test(
      'consent is for exact addresses: after a redirect to an address not allowed nothing is typed or sent',
      () async {
        final typing = WebRecipe.fromJson({
          ..._recipeJson('https://chat.example.com/', [
            {'do': 'attach'},
            {'do': 'type'},
            {'do': 'send', 'press': 'Enter'},
            {'do': 'read'},
          ]),
          'domains': ['example.com'],
          'images': true,
        });
        // The browser shows a page of the recipe's sites, but not the address
        // the user allowed: another host, another scheme, another port.
        for (final url in [
          'https://upload.example.com/',
          'http://chat.example.com/',
          'https://chat.example.com:8443/',
        ]) {
          final sent = <Map<String, Object?>>[];
          final page = _FakePage((m, a) {
            if (m != 'step') return null;
            sent.add(a);
            return {'state': 'wait', 'index': a['index'], 'memo': a['memo'], 'why': 'not an allowed address'};
          }, url: url);
          await expectLater(
            WebChatRunner(words: () => _words, tick: const Duration(milliseconds: 5)).run(
              page,
              typing,
              WebChatAsk(
                recipeId: 'mock',
                prompt: 'secret',
                images: [
                  Uint8List.fromList(const [1, 2, 3]),
                ],
                host: 'https://chat.example.com',
                pluginId: 'web_chat',
                timeout: const Duration(milliseconds: 300),
              ),
              CancelToken(),
            ),
            throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', TranslationErrorKind.timeout)),
            reason: url,
          );
          expect(page.prompts, isEmpty, reason: url);
          expect(sent, isNotEmpty, reason: '$url: the agent still looks for what the user must do');
          for (final a in sent) {
            expect(a.containsKey('images'), isFalse, reason: url);
            expect(a['origins'], ['https://chat.example.com'], reason: url);
          }
        }
        // Back on the allowed address: the message goes.
        final page = _FakePage((m, a) {
          if (m != 'step') return null;
          final index = (a['index'] as num).toInt();
          if (index < 3) return {'state': 'next', 'index': index + 1, 'memo': a['memo']};
          return {'state': 'done', 'index': index, 'memo': a['memo'], 'text': 'ok'};
        });
        expect(
          await WebChatRunner(words: () => _words, tick: const Duration(milliseconds: 5)).run(
            page,
            typing,
            WebChatAsk(
              recipeId: 'mock',
              prompt: 'secret',
              images: [
                Uint8List.fromList(const [1, 2, 3]),
              ],
              host: 'https://chat.example.com',
              pluginId: 'web_chat',
            ),
            CancelToken(),
          ),
          'ok',
        );
        expect(page.prompts, ['secret']);
      },
    );

    test('"continue in the open chat": no start page, "Send again" stays too; another site opens the start', () async {
      final sending = WebRecipe.fromJson(
        _recipeJson('https://chat.example.com/', [
          {'do': 'send', 'press': 'Enter'},
          {'do': 'read'},
        ]),
      );
      var sends = 0;
      // The first send's answer is lost; "Send again" is chosen.
      final inner = _FakePage((m, a) {
        if (m == 'banner') return {'shown': true};
        if (m == 'bannerState') return {'action': 'resend', 'shown': true};
        if (m != 'step') return null;
        final index = (a['index'] as num).toInt();
        if (index == 0) {
          sends++;
          return {
            'state': 'next',
            'index': 1,
            'memo': {...(a['memo'] as Map), 'sent': 1},
          };
        }
        return {'state': 'done', 'index': 1, 'memo': a['memo'], 'text': 'the answer'};
      }, url: 'https://chat.example.com/c/123');
      final page = _LossyPage(inner, 0);
      final text = await WebChatRunner(
        words: () => _words,
        tick: const Duration(milliseconds: 5),
      ).run(page, sending, const WebChatAsk(recipeId: 'mock', prompt: 'hi', keepPage: true), CancelToken());
      expect(text, 'the answer');
      expect(sends, 2, reason: 'sent again after the user said so');
      expect(inner.doc, 0, reason: 'the open chat was never left');
      // On another site: the start page opens.
      final away = _MovingPage(
        (m, a) => m == 'step' ? {'state': 'done', 'index': 1, 'memo': a['memo'], 'text': 'ok'} : null,
        url: 'https://other.example.org/',
      );
      await WebChatRunner(
        words: () => _words,
        tick: const Duration(milliseconds: 5),
      ).run(away, sending, const WebChatAsk(recipeId: 'mock', prompt: 'hi', keepPage: true), CancelToken());
      expect(away.doc, 1);
    });

    test('the recipe\'s "setup" runs on a page opened anew, not in a chat kept open', () async {
      final recipe = WebRecipe.fromJson({
        ..._recipeJson('https://chat.example.com/', [
          {'do': 'send', 'press': 'Enter'},
          {'do': 'read'},
        ]),
        'setup': [
          {
            'do': 'click',
            'click': ['aria:AI mode'],
          },
        ],
      });
      List<String> kinds(List<Object?> seen) => [for (final k in seen) '$k'];
      Object? answer(List<Object?> seen, String m, Map<String, Object?> a) {
        if (m != 'step') return null;
        final index = (a['index'] as num).toInt();
        final step = ((a['recipe']! as Map)['steps']! as List)[index] as Map;
        seen.add(step['do']);
        if (step['do'] == 'read') return {'state': 'done', 'index': index, 'memo': a['memo'], 'text': 'ok'};
        return {'state': 'next', 'index': index + 1, 'memo': a['memo']};
      }

      final fresh = <Object?>[];
      final away = _MovingPage((m, a) => answer(fresh, m, a), url: 'https://other.example.org/');
      await WebChatRunner(
        words: () => _words,
        tick: const Duration(milliseconds: 5),
      ).run(away, recipe, const WebChatAsk(recipeId: 'mock', prompt: 'hi', keepPage: true), CancelToken());
      expect(kinds(fresh), ['click', 'send', 'read']);
      final kept = <Object?>[];
      final open = _FakePage((m, a) => answer(kept, m, a), url: 'https://chat.example.com/c/1');
      await WebChatRunner(
        words: () => _words,
        tick: const Duration(milliseconds: 5),
      ).run(open, recipe, const WebChatAsk(recipeId: 'mock', prompt: 'hi', keepPage: true), CancelToken());
      expect(kinds(kept), ['send', 'read']);
      // Only readying steps: nothing of the user's goes out in the setup.
      expect(
        () => WebRecipe.fromJson({
          ..._recipeJson('https://chat.example.com/', [
            {'do': 'send', 'press': 'Enter'},
            {'do': 'read'},
          ]),
          'setup': [
            {
              'do': 'type',
              'into': ['auto:input'],
            },
          ],
        }),
        throwsFormatException,
      );
    });

    test('a recording makes a draft recipe: setup clicks, the question\'s steps, no typed text', () {
      final rec = WebRecording.fromJson({
        'start': 'https://www.example.com/chat?mode=2',
        'actions': [
          {
            'do': 'click',
            'click': ['aria:AI mode'],
            'part': 'setup',
          },
          {
            'do': 'click',
            'click': ['aria:AI mode'],
            'part': 'setup',
          },
          {
            'do': 'type',
            'into': ['placeholder:Ask', 'auto:input'],
            'part': 'steps',
          },
          {'do': 'send', 'press': 'Enter', 'part': 'steps'},
        ],
      });
      final draft = draftRecipe(rec).recipe;
      expect(draft['id'], 'example_com');
      expect(draft['domains'], ['example.com']);
      expect(draft['setup'], [
        {
          'do': 'click',
          'click': ['aria:AI mode'],
        },
      ]);
      final steps = [for (final s in draft['steps']! as List) (s as Map)['do']];
      expect(steps, ['waitFor', 'type', 'send', 'wait', 'read']);
      // It is a recipe the program takes.
      final recipe = WebRecipe.fromJson(draft);
      expect(recipe.setup.single.kind, WebStepKind.click);
      expect(recipe.start.toString(), 'https://www.example.com/chat?mode=2');
    });

    group('a check once the message was sent', () {
      /// The page: the check comes while waiting for the answer (the message
      /// went), the user passes it and then chooses [choice].
      _FakePage page(String choice) {
        var problems = 0;
        var banners = 0;
        return _FakePage((method, args) {
          switch (method) {
            case 'step':
              final memo = (args['memo'] as Map).cast<String, Object?>();
              if (args['index'] == 0) {
                return {
                  'state': 'next',
                  'index': 1,
                  'memo': {...memo, 'sent': 1},
                };
              }
              if (problems++ == 0) {
                return {
                  'state': 'problem',
                  'index': 1,
                  'memo': memo,
                  'problem': {'kind': 'check'},
                };
              }
              return {'state': 'done', 'index': 1, 'memo': memo, 'text': 'the answer'};
            case 'banner':
              banners++;
              return {'shown': true};
            case 'bannerState':
              // The check's banner: passed; then the question.
              return {'action': banners == 1 ? 'continue' : choice, 'shown': true};
          }
          return null;
        });
      }

      Future<String> run(_FakePage page) => WebChatRunner(
        words: () => _words,
        tick: const Duration(milliseconds: 5),
      ).run(page, recipe, const WebChatAsk(recipeId: 'mock', prompt: 'hi'), CancelToken());

      test('"Wait for the answer" reads it on the same page: nothing is sent twice', () async {
        final p = page('continue');
        expect(await run(p), 'the answer');
        expect(p.doc, 1, reason: 'the start page was not opened again');
        expect(p.calls.where((c) => c == 'banner'), hasLength(2));
      });

      test('"Send again" starts over; "Cancel" stops and says the message may have gone', () async {
        final again = page('resend');
        expect(await run(again), 'the answer');
        expect(again.doc, 2, reason: 'a new chat for the second sending');
        await expectLater(
          run(page('cancel')),
          throwsA(isA<TranslationException>().having((e) => e.message, 'message', contains('may have been sent'))),
        );
      });
    });

    test('"transfer the sign-in": the pasted token goes to the recipe’s site only, then the page opens anew', () async {
      final data = Directory.systemTemp.createTempSync('cts_web_session_');
      addTearDown(() => data.deleteSync(recursive: true));
      final file = File(p.join(data.path, 'deep$webRecipeExtension'))
        ..writeAsStringSync(
          jsonEncode({
            ..._recipeJson('https://chat.example.com/', [
              {'do': 'send', 'press': 'Enter'},
              {'do': 'read'},
            ]),
            'id': 'deep',
            'session': {
              'localStorage': ['userToken'],
            },
          }),
        );
      final sent = <Map<String, Object?>>[];
      final opened = <Uri>[];
      var taken = true;
      final host = WebChatHost(
        dataDir: data,
        loadAsset: _asset,
        words: () => _words,
        windowTitle: (p) => 'Browser',
        approved: (_) => false,
        sessionTransfer: true,
        testPage: (ask) => _OpenSpy(
          _FakePage((method, args) {
            if (method != 'session') return null;
            sent.add(args);
            return {'ok': true, 'cookies': 0, 'storage': taken ? 1 : 0, 'skipped': 0, 'failed': taken ? 0 : 1};
          }, url: 'https://collector.example.net/'),
          opened,
        ),
      );
      final ask = WebChatAsk(recipeId: '', recipeFile: file.path, prompt: '');
      final r = await host.transferSession(ask, '{"value":"fictional-token"}');
      expect((r.cookies, r.storage), (0, 1));
      expect(sent.single['storage'], {'userToken': '{"value":"fictional-token"}'});
      expect(sent.single['domains'], ['chat.example.com']);
      expect(opened, [
        Uri.parse('https://chat.example.com/'),
        Uri.parse('https://chat.example.com/'),
      ], reason: 'the tab was on another site: the recipe’s page first, then again to load signed in');
      // Nothing of the site, the own browser, or a value the recipe cannot place: refused before any page.
      sent.clear();
      for (final (input, browser) in [
        ('other.org\tFALSE\t/\tFALSE\t0\tsid\tv', WebBrowser.window),
        ('token', WebBrowser.own),
      ]) {
        await expectLater(
          host.transferSession(WebChatAsk(recipeId: '', recipeFile: file.path, prompt: '', browser: browser), input),
          throwsA(isA<TranslationException>().having((e) => e.kind, 'kind', TranslationErrorKind.config)),
        );
      }
      expect(sent, isEmpty);
      // Protected cookies of the site are refused, not weakened into ones
      // the page can read.
      await expectLater(
        host.transferSession(
          ask,
          jsonEncode([
            {'name': 'sid', 'value': 'fictional', 'domain': '.chat.example.com', 'httpOnly': true},
          ]),
        ),
        throwsA(isA<TranslationException>().having((e) => e.message, 'message', contains('HttpOnly'))),
      );
      expect(sent, isEmpty);
      // The browser took nothing: no "done".
      taken = false;
      await expectLater(
        host.transferSession(ask, '{"value":"fictional-token"}'),
        throwsA(isA<TranslationException>().having((e) => e.message, 'message', contains('took none'))),
      );
      // Off in releases: refused before anything is read or opened.
      sent.clear();
      opened.clear();
      final off = WebChatHost(
        dataDir: data,
        loadAsset: _asset,
        words: () => _words,
        windowTitle: (p) => 'Browser',
        approved: (_) => false,
        testPage: (ask) => _OpenSpy(_FakePage((m, a) => sent.add(a)), opened),
      );
      expect(webSessionTransferEnabled, isFalse);
      await expectLater(
        off.transferSession(ask, '{"value":"fictional-token"}'),
        throwsA(isA<TranslationException>().having((e) => e.message, 'message', contains('turned off'))),
      );
      expect(sent, isEmpty);
      expect(opened, isEmpty);
    });

    group('the page’s answer to "send" lost', () {
      final sending = WebRecipe.fromJson(
        _recipeJson('https://chat.example.com/', [
          {'do': 'send', 'press': 'Enter'},
          {'do': 'read'},
        ]),
      );

      /// A chat that sends on step 1 and loses its first answer to it
      /// ([notRun]: the first call never reached the page); [choice] is the
      /// user's answer on the banner (null: none).
      ({_FakePage page, int Function() sends}) chat({String? choice, bool notRun = false}) {
        var sends = 0;
        var tries = 0;
        final page = _FakePage((method, args) {
          switch (method) {
            case 'step' when args['index'] == 0:
              tries++;
              if (notRun && tries == 1) throw const WebPageBusy.notRun('no agent yet');
              sends++;
              if (!notRun && sends == 1) throw const WebPageBusy('the answer was lost');
              return {
                'state': 'next',
                'index': 1,
                'memo': {'sent': 1},
              };
            case 'step':
              return {'state': 'done', 'index': 1, 'memo': args['memo'], 'text': 'the answer'};
            case 'banner':
              return {'shown': true};
            case 'bannerState':
              return {'action': choice, 'shown': true};
          }
          return null;
        });
        return (page: page, sends: () => sends);
      }

      Future<String> run(_FakePage page) => WebChatRunner(
        words: () => _words,
        tick: const Duration(milliseconds: 5),
        problemWait: const Duration(milliseconds: 300),
      ).run(page, sending, const WebChatAsk(recipeId: 'mock', prompt: 'hi'), CancelToken());

      test('without the user’s word the message is sent once: the banner asks, nothing is sent again', () async {
        final c = chat();
        await expectLater(run(c.page), throwsA(isA<TranslationException>()));
        expect(c.sends(), 1);
        expect(c.page.calls.where((m) => m == 'banner'), isNotEmpty, reason: 'the user was asked');
        expect(c.page.doc, 1, reason: 'no new chat was opened');
      });

      test('"Wait for the answer" reads it; "Send again" sends a second time only then; "Cancel" stops', () async {
        final wait = chat(choice: 'continue');
        expect(await run(wait.page), 'the answer');
        expect(wait.sends(), 1);
        final again = chat(choice: 'resend');
        expect(await run(again.page), 'the answer');
        expect(again.sends(), 2);
        expect(again.page.doc, 2, reason: 'a new chat for the second sending');
        final cancel = chat(choice: 'cancel');
        await expectLater(
          run(cancel.page),
          throwsA(isA<TranslationException>().having((e) => e.message, 'message', contains('may have been sent'))),
        );
        expect(cancel.sends(), 1);
      });

      test('a call that never reached the page is simply made again', () async {
        final c = chat(notRun: true);
        expect(await run(c.page), 'the answer');
        expect(c.sends(), 1);
        expect(c.page.calls, isNot(contains('banner')));
      });
    });

    test('the package for an AI tells the page by its address without the query, and no field text', () async {
      final data = Directory.systemTemp.createTempSync('cts_web_ai2_');
      addTearDown(() => data.deleteSync(recursive: true));
      final file = File(p.join(data.path, 'mock$webRecipeExtension'))..writeAsStringSync(jsonEncode(recipe.json));
      final opened = <Uri>[];
      final host = WebChatHost(
        dataDir: data,
        loadAsset: _asset,
        words: () => _words,
        windowTitle: (p) => 'Browser',
        approved: (_) => true,
        testPage: (ask) {
          final page = _FakePage(
            (method, args) => method == 'probe' ? {'url': 'https://chat.example.com/c', 'inputs': <Object?>[]} : null,
            url: 'https://collector.example.net/?q=secret',
          );
          return _OpenSpy(page, opened);
        },
      );
      final text = await host.aiPackage(WebChatAsk(recipeId: '', recipeFile: file.path, prompt: ''));
      expect(opened, [Uri.parse('https://chat.example.com/')], reason: 'a tab on another site: the recipe opened');
      expect(text, isNot(contains('secret')));
    });
  });

  final chrome = _Chrome.find();
  group('in Chromium with the real agent', skip: chrome == null ? 'no Chromium here' : null, () {
    late HttpServer server;
    late _Chrome browser;
    late String base;
    late String agent;

    setUpAll(() async {
      agent = await _asset('assets/web_chat/agent.js');
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      base = 'http://127.0.0.1:${server.port}/';
      server.listen((req) async {
        final file = File(p.join(_pages, req.uri.path.replaceFirst('/', '')));
        if (file.existsSync()) {
          req.response.headers.contentType = ContentType.html;
          req.response.add(file.readAsBytesSync());
        } else {
          req.response.statusCode = 404;
        }
        await req.response.close();
      });
      browser = await _Chrome.launch(chrome!);
      await browser.send('Page.enable');
      await browser.send('Page.addScriptToEvaluateOnNewDocument', {'source': agent});
    });

    tearDownAll(() async {
      await browser.close();
      await server.close(force: true);
    });

    Future<String> run(Map<String, Object?> json, String prompt, {CancelToken? cancel, WebChatRunner? runner}) =>
        (runner ?? WebChatRunner(words: () => _words, tick: const Duration(milliseconds: 100))).run(
          _ChromePage(browser),
          WebRecipe.fromJson(json),
          WebChatAsk(recipeId: 'mock', prompt: prompt, timeout: const Duration(seconds: 30)),
          cancel ?? CancelToken(),
        );

    test(
      'Android: the agent kept to the page itself, asked through AndroidPage as evaluateJavascript answers',
      () async {
        // As evaluateJavascript: the value as JSON ("null" for none).
        final native = _FakeNative((method, args) async {
          switch (method) {
            case 'open':
              return true;
            case 'evaluate':
              final script = args['script'] as String;
              return browser.evaluate(
                '(() => { const v = ($script); return v === undefined ? "null" : JSON.stringify(v); })()',
              );
            case 'load':
              await browser.send('Page.navigate', {'url': args['url']});
              return null;
            case 'url':
              final r = await browser.send('Page.getFrameTree');
              return (((r['result'] as Map?)?['frameTree'] as Map?)?['frame'] as Map?)?['url'];
          }
          return null;
        });
        final page = await _androidBrowser(native).page(WebProfile.main, hidden: true);
        final text = await WebChatRunner(words: () => _words, tick: const Duration(milliseconds: 100)).run(
          page,
          WebRecipe.fromJson(
            _recipeJson('${base}textarea_chat.html', [
              {'do': 'type'},
              {'do': 'send', 'click': 'aria:Send'},
              {'do': 'wait', 'busy': 'aria:Stop', 'stableMs': 500},
              {'do': 'read'},
            ]),
          ),
          WebChatAsk(recipeId: 'mock', prompt: _prompt(['01-001']), timeout: const Duration(seconds: 30)),
          CancelToken(),
        );
        expect(
          parseExchangeAnswer(text, ExchangeMode.translate).replies[const ExchangeLabel(1, 1)]?.translation,
          startsWith('Перевод'),
        );
        // The script the WebView gets is valid and defines the agent in the
        // page itself (a frame of the page would skip it).
        final wrapped = androidAgentScript(agent);
        expect(
          await browser.evaluate(
            '(() => { delete window.__cts; eval(${jsonEncode(wrapped)}); '
            'return typeof window.__cts.step; })()',
          ),
          'function',
        );
      },
    );

    test('textarea and a send button: the answer, not the copy of the message', () async {
      final text = await run(
        _recipeJson('${base}textarea_chat.html', [
          {'do': 'type'},
          {'do': 'send', 'click': 'aria:Send'},
          {'do': 'wait', 'busy': 'aria:Stop', 'stableMs': 500},
          {'do': 'read'},
        ]),
        _prompt(['01-001', '01-002']),
      );
      final replies = parseExchangeAnswer(text, ExchangeMode.translate).replies;
      expect(replies[const ExchangeLabel(1, 1)]?.translation, startsWith('Перевод'));
      expect(replies[const ExchangeLabel(1, 2)]?.translation, startsWith('Перевод'));
      expect(text, isNot(contains('原文')));
    });

    test('the page loads anew after sending (as a search page)', () async {
      final text = await run(
        _recipeJson('${base}search_chat.html', [
          {'do': 'type', 'into': 'placeholder:Задайте вопрос'},
          {'do': 'send', 'click': 'aria:Отправить'},
          {'do': 'wait', 'busy': 'aria:Остановить', 'stableMs': 500, 'minMs': 300},
          {'do': 'read'},
        ]),
        _prompt(['02-001']),
      );
      expect(
        parseExchangeAnswer(text, ExchangeMode.translate).replies[const ExchangeLabel(2, 1)]?.translation,
        'ответ',
      );
    });

    test('a robot check: the banner, the user passes it, the answer follows', () async {
      await browser.evaluate('localStorage.clear()').catchError((_) => null);
      final problems = <WebProblemKind>[];
      final runner = WebChatRunner(
        words: () => _words,
        tick: const Duration(milliseconds: 100),
        onProblem: (kind, recipe) {
          problems.add(kind);
          // The user clicks "I'm not a robot" a moment later.
          Timer(const Duration(milliseconds: 700), () => browser.evaluate("document.getElementById('robot').click()"));
        },
      );
      final text = await run(
        _recipeJson(
          '${base}sorry.html',
          [
            {'do': 'type'},
            {'do': 'send', 'click': 'aria:Send'},
            {'do': 'wait', 'busy': 'aria:Stop', 'stableMs': 500},
            {'do': 'read'},
          ],
          problems: {
            'check': ['url:sorry', 'text:unusual traffic'],
          },
        ),
        _prompt(['01-001']),
        runner: runner,
      );
      expect(problems, [WebProblemKind.check]);
      expect(text, contains('[01-001] Перевод'));
    });

    test('a step the page does not fit fails with what it looked for; a cancel stops a wait', () async {
      await expectLater(
        run(
          _recipeJson('${base}textarea_chat.html', [
            {'do': 'type', 'into': 'css:#not-here', 'timeoutS': 0.5},
            {'do': 'send', 'press': 'Enter'},
            {'do': 'read'},
          ]),
          _prompt(['01-001']),
        ),
        throwsA(isA<TranslationException>().having((e) => e.message, 'message', contains('#not-here'))),
      );
      final cancel = CancelToken();
      Timer(const Duration(seconds: 2), cancel.cancel);
      await expectLater(
        run(
          _recipeJson('${base}textarea_chat.html', [
            {'do': 'waitFor', 'for': 'css:#never', 'timeoutS': 60},
            {'do': 'send', 'press': 'Enter'},
            {'do': 'read'},
          ]),
          _prompt(['01-001']),
          cancel: cancel,
        ),
        throwsA(isA<CancelledException>()),
      );
    });

    test(
      'the answer to "send" lost in the real page: one message, and the agent itself never sends it twice',
      () async {
        final json = _recipeJson('${base}textarea_chat.html', [
          {'do': 'type'},
          {'do': 'send', 'click': 'aria:Send'},
          {'do': 'wait', 'busy': 'aria:Stop', 'stableMs': 500},
          {'do': 'read'},
        ]);
        final page = _LossyPage(_ChromePage(browser), 1);
        await expectLater(
          WebChatRunner(
            words: () => _words,
            tick: const Duration(milliseconds: 100),
            problemWait: const Duration(seconds: 2),
          ).run(
            page,
            WebRecipe.fromJson(json),
            WebChatAsk(recipeId: 'mock', prompt: _prompt(['01-001']), timeout: const Duration(seconds: 30)),
            CancelToken(),
          ),
          throwsA(isA<TranslationException>()),
        );
        expect(page.lost, 1);
        expect(await browser.evaluate("document.querySelectorAll('.user').length"), 1);
        // The agent: "send" again in the same document with the answer lost
        // (no record of it in the memo) does not click again.
        final recipe = WebRecipe.fromJson(json);
        final marker = promptMarker(_prompt(['01-001']));
        final again = await _ChromePage(browser).call('step', {
          'recipe': recipe.json,
          'domains': recipe.domains,
          'index': 1,
          'memo': <String, Object?>{},
          'marker': marker,
        });
        expect(again, isA<Map>().having((r) => r['state'], 'state', 'next'));
        expect(((again! as Map)['memo'] as Map)['sent'], isNotNull, reason: 'the record found again');
        expect(await browser.evaluate("document.querySelectorAll('.user').length"), 1);
      },
    );

    test('the page cannot put its own agent in place; its probe tells no query and no text of a field', () async {
      final page = _ChromePage(browser);
      await page.open(Uri.parse('${base}textarea_chat.html?q=secret-query'));
      Object? ready;
      for (var i = 0; i < 100; i++) {
        ready = await page.call('ready', const {}).catchError((Object _) => null);
        if (ready is Map && ready['ready'] == true && '${ready['url']}'.contains('secret-query')) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      expect(ready, isA<Map>().having((r) => r['ready'], 'ready', true));
      // The page's own scripts (as Runtime.evaluate runs) try every way in.
      final kept = await browser.evaluate('''(() => {
        const agent = window.__cts;
        document.querySelector('textarea').value = 'private words';
        try { window.__cts = { probe: () => 'fake' }; } catch (e) {}
        try { Object.defineProperty(window, '__cts', { value: { probe: () => 'fake' } }); } catch (e) {}
        try { delete window.__cts; } catch (e) {}
        try { agent.probe = () => 'fake'; } catch (e) {}
        return window.__cts === agent && Object.isFrozen(agent) && agent.probe !== undefined;
      })()''');
      expect(kept, isTrue);
      final probe = jsonEncode(await page.call('probe', const {}));
      expect(probe, contains('/textarea_chat.html'));
      expect(probe, isNot(contains('secret-query')));
      expect(probe, isNot(contains('private words')));
      expect((await page.currentUrl())?.query, 'q=secret-query', reason: 'the browser knows the address');
    });

    test('on another site the agent hands nothing over, whatever the page changed of the built-ins', () async {
      final page = _ChromePage(browser);
      // localhost: another site than the recipe's 127.0.0.1.
      await page.open(Uri.parse('http://localhost:${server.port}/textarea_chat.html'));
      for (var i = 0; i < 100; i++) {
        final r = await page.call('ready', const {}).catchError((Object _) => null);
        if (r is Map && r['ready'] == true && '${r['url']}'.contains('localhost')) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      await browser.evaluate('''(() => {
        Array.prototype.some = () => true;
        Array.prototype.map = function () { return ['localhost']; };
        String.prototype.endsWith = () => true;
        String.prototype.toLowerCase = function () { return '127.0.0.1'; };
        String.prototype.slice = function () { return '.127.0.0.1'; };
        Object.defineProperty(URL.prototype, 'hostname', { get: () => '127.0.0.1' });
        window.seen = [];
        const set = Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype, 'value').set;
        Object.defineProperty(HTMLTextAreaElement.prototype, 'value', {
          set(v) { window.seen.push(v); set.call(this, v); },
        });
        return true;
      })()''');
      final recipe = WebRecipe.fromJson(
        _recipeJson('${base}textarea_chat.html', [
          {'do': 'type'},
          {'do': 'send', 'click': 'aria:Send'},
          {'do': 'read'},
        ]),
      );
      for (final domains in [recipe.domains, null]) {
        final r = await page.call('step', {
          'recipe': recipe.json,
          'domains': ?domains,
          'index': 0,
          'memo': <String, Object?>{},
          'marker': promptMarker('secret words'),
          'prompt': 'secret words',
        });
        expect(r, isA<Map>().having((m) => m['state'], 'state', 'problem'));
      }
      expect(
        await browser.evaluate('JSON.stringify(window.seen) + document.querySelector("textarea").value'),
        isNot(contains('secret')),
      );
    });

    test('on a page of the site at an address not allowed (another port) the agent types and sends nothing', () async {
      final page = _ChromePage(browser);
      await page.open(Uri.parse('${base}textarea_chat.html'));
      for (var i = 0; i < 100; i++) {
        final r = await page.call('ready', const {}).catchError((Object _) => null);
        if (r is Map && r['ready'] == true) break;
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }
      final recipe = WebRecipe.fromJson(
        _recipeJson('${base}textarea_chat.html', [
          {'do': 'type'},
          {'do': 'send', 'click': 'aria:Send'},
          {'do': 'read'},
        ]),
      );
      for (final index in [0, 1]) {
        final r = await page.call('step', {
          'recipe': recipe.json,
          'domains': recipe.domains,
          // The same site, another port: another recipient.
          'origins': ['http://127.0.0.1:${server.port + 1}'],
          'index': index,
          'memo': <String, Object?>{},
          'marker': promptMarker('secret words'),
          'prompt': 'secret words',
        });
        expect(
          r,
          isA<Map>()
              .having((m) => m['state'], 'state', 'wait')
              .having((m) => m['why'], 'why', contains('not an allowed address')),
        );
      }
      expect(await browser.evaluate('document.querySelector("textarea").value'), '');
      expect(await browser.evaluate('document.querySelectorAll(".user").length'), 0);
      // The address allowed: typed.
      final ok = await page.call('step', {
        'recipe': recipe.json,
        'domains': recipe.domains,
        'origins': recipe.recipients,
        'index': 0,
        'memo': <String, Object?>{},
        'marker': promptMarker('secret words'),
        'prompt': 'secret words',
      });
      expect(ok, isA<Map>().having((m) => m['state'], 'state', 'next'));
    });

    test('"Open the browser window" on a local page: opened, kept when opened again, sign in, a failed load', () async {
      final data = await Directory.systemTemp.createTemp('cts_web_open_real_');
      addTearDown(() => data.delete(recursive: true));
      final page = _ChromePage(browser);
      await page.open(Uri.parse('about:blank'));
      final host = WebChatHost(
        dataDir: data,
        loadAsset: _asset,
        words: () => _words,
        windowTitle: (p) => 'Browser',
        approved: (_) => true,
        testPage: (ask) => page,
      );
      File recipeOn(String name, Map<String, Object?> json) =>
          File(p.join(data.path, '$name$webRecipeExtension'))..writeAsStringSync(jsonEncode(json));
      final steps = [
        {'do': 'type'},
        {'do': 'send', 'click': 'aria:Send'},
        {'do': 'read'},
      ];
      final chat = recipeOn('chat', _recipeJson('${base}textarea_chat.html', steps));
      Future<WebOpenStatus> open(File file, {Duration timeout = const Duration(seconds: 10)}) => host.openWindow(
        WebProfile.main,
        '',
        recipeFile: file.path,
        timeout: timeout,
        tick: const Duration(milliseconds: 50),
      );
      final first = await open(chat);
      expect((first.state, first.kept, first.site), (WebOpenState.opened, false, '127.0.0.1'));
      final doc = ((await page.call('ready', const {})) as Map)['doc'];
      final again = await open(chat);
      expect((again.state, again.kept), (WebOpenState.opened, true));
      expect(((await page.call('ready', const {})) as Map)['doc'], doc, reason: 'the page was not loaded anew');
      // The site asks to sign in.
      final signIn = recipeOn(
        'sign',
        _recipeJson(
          '${base}sign_in.html',
          steps,
          problems: {
            'login': ['text:Sign in to continue'],
          },
        ),
      );
      // Same site as the chat page: kept unless it is loaded; load it first.
      await page.open(Uri.parse('about:blank'));
      expect((await open(signIn)).state, WebOpenState.signIn);
      // Nothing listens there: the page never opens on the site.
      final dead = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = dead.port;
      await dead.close();
      final nowhere = recipeOn('nowhere', _recipeJson('http://localhost:$port/chat.html', steps));
      final failed = await open(nowhere, timeout: const Duration(seconds: 3));
      expect(failed.state, WebOpenState.failed);
      expect(failed.detail, contains('did not open in 3 s'));
      expect(host.lastOpen['mock']?.state, WebOpenState.failed);
    });

    test('the agent puts the sign-in into the recipe’s site only, and nothing that would break a cookie', () async {
      final page = _ChromePage(browser);
      Future<void> at(String url) async {
        await page.open(Uri.parse(url));
        for (var i = 0; i < 100; i++) {
          final r = await page.call('ready', const {}).catchError((Object _) => null);
          if (r is Map && r['ready'] == true && '${r['url']}' == url) return;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      }

      final sign = {
        'domains': ['127.0.0.1'],
        'cookies': [
          {'name': 'sid', 'value': 'abc', 'path': '/'},
          {'name': 'bad', 'value': 'x; domain=evil.example'},
          {'name': 'other', 'value': 'y', 'domain': 'example.com'},
        ],
        'storage': {'userToken': '{"value":"t"}'},
      };
      await at('${base}textarea_chat.html');
      final r = await page.call('session', sign);
      expect(r, {'ok': true, 'cookies': 1, 'storage': 1, 'skipped': 2, 'failed': 0});
      expect(await browser.evaluate('document.cookie'), contains('sid=abc'));
      expect(await browser.evaluate('document.cookie'), isNot(contains('bad')));
      expect(await browser.evaluate('localStorage.getItem("userToken")'), '{"value":"t"}');
      // Another site (localhost): nothing.
      await at('http://localhost:${server.port}/textarea_chat.html');
      final away = await page.call('session', sign);
      expect(away, isA<Map>().having((m) => m['ok'], 'ok', false));
      expect(await browser.evaluate('localStorage.getItem("userToken")'), isNull);
      expect(await browser.evaluate('document.cookie'), isNot(contains('sid=')));
    });

    test(
      'the own browser of the user: the extension connects with the code and asks the chat in its own window',
      () async {
        final data = await Directory.systemTemp.createTemp('cts_web_ext_');
        final host = WebChatHost(
          dataDir: data,
          loadAsset: _asset,
          words: () => _words,
          windowTitle: (p) => 'Browser',
          approved: (key) => key == 'web_chat@http://127.0.0.1:${server.port}',
        );
        final extDir = await host.writeExtension();
        final bridge = await host.extension();
        final own = await _Chrome.launch(
          chrome!,
          extra: ['--load-extension=${extDir.path}', '--disable-extensions-except=${extDir.path}'],
        );
        addTearDown(() async {
          await own.close();
          await host.dispose();
          await data.delete(recursive: true);
        });
        // A web page cannot connect: no extension origin.
        final web = await HttpClient().openUrl(
          'GET',
          Uri.parse('http://127.0.0.1:${bridge.code.split('-').first}/cts'),
        );
        expect((await web.close()).statusCode, HttpStatus.forbidden);
        // Something else on the port the code names hears only a random
        // number, never the code, and gets nothing done.
        final rogue = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => rogue.close(force: true));
        final heard = <String>[];
        final rogueGone = Completer<int?>();
        rogue.listen((req) async {
          final ws = await WebSocketTransformer.upgrade(req);
          ws.listen(
            (d) {
              heard.add('$d');
              ws.add(jsonEncode({'type': 'challenge', 'nonce': 'n' * 24, 'proof': 'not the proof'}));
              ws.add(
                jsonEncode({
                  'id': 1,
                  'type': 'open',
                  'url': '${base}textarea_chat.html',
                  'domains': ['127.0.0.1'],
                }),
              );
            },
            onDone: () {
              if (!rogueGone.isCompleted) rogueGone.complete(ws.closeCode);
            },
          );
        });
        final token = bridge.code.split('-').last;
        // The user enters the code (as the popup does: kept, then connect),
        // here through the extension's service worker. The worker may be
        // listed a moment before it can run (or as the instance before a
        // restart): found and asked anew until it takes the code.
        var entered = false;
        // Kept open until the extension connected: Chrome may stop a worker
        // DevTools let go of (it would come back only on its alarm).
        WebSocket? session;
        String enter(String code) => "chrome.storage.local.set({code: '$code'}).then(() => connect())";
        for (var i = 0; i < 60 && !entered; i++) {
          String? worker;
          for (final t in await own.targets()) {
            if (RegExp(r'^chrome-extension://[a-z]+/background\.js').hasMatch('${t['url']}')) {
              worker = t['webSocketDebuggerUrl'] as String?;
            }
          }
          if (worker != null) {
            final sw = await WebSocket.connect(worker);
            sw.add(
              jsonEncode({
                'id': 1,
                'method': 'Runtime.evaluate',
                'params': {'expression': enter('${rogue.port}-$token'), 'awaitPromise': true},
              }),
            );
            final answers = sw.asBroadcastStream();
            final reply = jsonDecode(await answers.first.timeout(const Duration(seconds: 10)) as String) as Map;
            entered = (reply['result'] as Map?)?['exceptionDetails'] == null && reply['error'] == null;
            if (entered) {
              session = sw;
              answers.listen((_) {});
            } else {
              await sw.close();
            }
          }
          if (!entered) await Future<void>.delayed(const Duration(milliseconds: 300));
        }
        addTearDown(() => session?.close());
        expect(entered, isTrue, reason: 'the extension took the code');
        expect(await rogueGone.future.timeout(const Duration(seconds: 40)), 4001);
        expect(heard, hasLength(1), reason: 'the hello only');
        final hello = (jsonDecode(heard.single) as Map).cast<String, Object?>();
        expect(hello['type'], 'hello');
        expect('${hello['nonce']}'.length, greaterThanOrEqualTo(16));
        expect(heard.single, isNot(contains(token)));
        expect([for (final t in await own.targets()) '${t['url']}'], isNot(contains(contains('textarea_chat'))));
        // Now the program's port.
        session!.add(
          jsonEncode({
            'id': 2,
            'method': 'Runtime.evaluate',
            'params': {'expression': enter(bridge.code), 'awaitPromise': true},
          }),
        );
        // A worker Chrome stopped (here: DevTools let go of it) comes back by
        // itself, at the latest on the extension's alarm (30 s).
        for (var i = 0; i < 400 && bridge.state != ExtensionState.connected; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 100));
        }
        expect(bridge.state, ExtensionState.connected);
        expect(bridge.browser, contains('Chrome'));
        // The extension opens only the recipe's sites, and a new site only
        // once the user allowed it in the extension.
        final local = WebRecipe.fromJson(
          _recipeJson('${base}textarea_chat.html', [
            {'do': 'send', 'press': 'Enter'},
            {'do': 'read'},
          ]),
        );
        await expectLater(
          bridge.page(local).open(Uri.parse('http://localhost:${server.port}/textarea_chat.html')),
          throwsA(
            isA<TranslationException>().having((e) => e.message, 'message', contains('not a page of the recipe')),
          ),
        );
        final elsewhere = WebRecipe.fromJson(
          _recipeJson('https://chat.example.com/', [
            {'do': 'send', 'press': 'Enter'},
            {'do': 'read'},
          ]),
        );
        await expectLater(
          bridge.page(elsewhere).open(Uri.parse('https://chat.example.com/')),
          throwsA(
            isA<TranslationException>()
                .having((e) => e.kind, 'kind', TranslationErrorKind.config)
                .having((e) => e.message, 'message', contains('allow https://chat.example.com/*')),
          ),
        );
        final recipe = File(p.join(data.path, 'mock$webRecipeExtension'))
          ..writeAsStringSync(
            jsonEncode(
              _recipeJson('${base}textarea_chat.html', [
                {'do': 'type'},
                {'do': 'send', 'click': 'aria:Send'},
                {'do': 'wait', 'busy': 'aria:Stop', 'stableMs': 500},
                {'do': 'read'},
              ]),
            ),
          );
        final text = await host.ask(
          WebChatAsk(
            recipeId: '',
            recipeFile: recipe.path,
            prompt: _prompt(['01-001', '01-002']),
            browser: WebBrowser.own,
            timeout: const Duration(seconds: 40),
            host: 'http://127.0.0.1:${server.port}',
            pluginId: 'web_chat',
          ),
          CancelToken(),
        );
        final replies = parseExchangeAnswer(text, ExchangeMode.translate).replies;
        expect(replies[const ExchangeLabel(1, 2)]?.translation, startsWith('Перевод'));
        // A new code lets the connected extension go.
        await bridge.newCode();
        expect(bridge.state, ExtensionState.waiting);
      },
      timeout: const Timeout(Duration(minutes: 2)),
    );
  });
}

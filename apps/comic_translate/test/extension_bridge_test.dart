// The program's side of the extension's connection: only an extension that
// proves it knows the code gets in, and the code itself never goes over the
// connection (the program proves it knows it first).

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:comic_translate/web_chat/extension_bridge.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;
  late ExtensionBridge bridge;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync('cts_ext_bridge_');
    bridge = ExtensionBridge(codeFile: File(p.join(dir.path, 'extension.json')), preferredPort: 0);
    await bridge.start();
  });

  tearDown(() async {
    await bridge.dispose();
    dir.deleteSync(recursive: true);
  });

  /// A connection as the extension's: its messages, and how it ended.
  Future<(WebSocket, StreamIterator<Object?>)> connect() async {
    final port = bridge.code.split('-').first;
    final ws = await WebSocket.connect(
      'ws://127.0.0.1:$port/cts',
      headers: {'origin': 'chrome-extension://abcdefghijklmnop'},
    );
    return (ws, StreamIterator<Object?>(ws));
  }

  /// The next message ([raw]: as it came, under `raw`).
  Future<Map<String, Object?>> next(StreamIterator<Object?> messages, {bool raw = false}) async {
    expect(await messages.moveNext().timeout(const Duration(seconds: 5)), isTrue);
    if (raw) return {'raw': messages.current};
    return (jsonDecode(messages.current! as String) as Map).cast<String, Object?>();
  }

  test('the program proves the code first and never sends it; the right proof connects', () async {
    final token = bridge.code.split('-').last;
    final (ws, messages) = await connect();
    const mine = 'extension-number-0123456789';
    ws.add(jsonEncode({'type': 'hello', 'nonce': mine, 'version': '1', 'browser': 'Chrome'}));
    final challenge = await next(messages);
    expect(challenge['type'], 'challenge');
    expect(jsonEncode(challenge), isNot(contains(token)));
    final theirs = challenge['nonce']! as String;
    expect(challenge['proof'], ExtensionBridge.proofOf(token, 'app', mine, theirs));
    // Not connected before the extension proved itself.
    expect(bridge.state, ExtensionState.waiting);
    ws.add(jsonEncode({'type': 'proof', 'proof': ExtensionBridge.proofOf(token, 'ext', mine, theirs)}));
    // From now on every message is sealed with the key of this connection.
    final key = ExtensionBridge.sessionKey(token, mine, theirs);
    final welcome = ExtensionBridge.unseal(key, 'app', (await next(messages, raw: true))['raw']! as String);
    expect(welcome, {'type': 'welcome', 'seq': 1});
    expect(bridge.state, ExtensionState.connected);
    expect(bridge.browser, 'Chrome');
    await ws.close();
  });

  /// A connection that passed the handshake, with its key.
  Future<(WebSocket, StreamIterator<Object?>, List<int>)> connected() async {
    final token = bridge.code.split('-').last;
    final (ws, messages) = await connect();
    const mine = 'extension-number-0123456789';
    ws.add(jsonEncode({'type': 'hello', 'nonce': mine}));
    final theirs = (await next(messages))['nonce']! as String;
    ws.add(jsonEncode({'type': 'proof', 'proof': ExtensionBridge.proofOf(token, 'ext', mine, theirs)}));
    await next(messages, raw: true);
    return (ws, messages, ExtensionBridge.sessionKey(token, mine, theirs));
  }

  test('after the handshake requests and answers are sealed and numbered both ways', () async {
    final (ws, messages, key) = await connected();
    final answer = bridge.request('url', const {});
    final request = ExtensionBridge.unseal(key, 'app', (await next(messages, raw: true))['raw']! as String)!;
    expect(request['type'], 'url');
    expect(request['seq'], 2, reason: 'welcome was 1');
    ws.add(
      ExtensionBridge.seal(key, 'ext', {'id': request['id'], 'ok': true, 'result': 'https://x.example/', 'seq': 1}),
    );
    expect(await answer, 'https://x.example/');
    await ws.close();
  });

  test('an answer changed, played again, unsealed or sealed with another key ends the connection', () async {
    for (final bad in ['changed', 'again', 'unsealed', 'other key']) {
      final (ws, messages, key) = await connected();
      final answer = bridge.request('url', const {});
      final request = ExtensionBridge.unseal(key, 'app', (await next(messages, raw: true))['raw']! as String)!;
      final reply = {'id': request['id'], 'ok': true, 'result': 'https://x.example/', 'seq': 1};
      final sealed = ExtensionBridge.seal(key, 'ext', reply);
      switch (bad) {
        case 'changed':
          final env = (jsonDecode(sealed) as Map).cast<String, Object?>();
          ws.add(jsonEncode({...env, 'p': (env['p']! as String).replaceFirst('x.example', 'evil.example')}));
        case 'again':
          ws.add(sealed);
          await expectLater(answer, completion('https://x.example/'));
          ws.add(sealed);
        case 'unsealed':
          ws.add(jsonEncode(reply));
        case 'other key':
          ws.add(ExtensionBridge.seal(ExtensionBridge.sessionKey('not-the-code', 'a', 'b'), 'ext', reply));
      }
      expect(await messages.moveNext().timeout(const Duration(seconds: 5)), isFalse, reason: bad);
      expect(ws.closeCode, 4003, reason: bad);
      if (bad != 'again') await expectLater(answer, throwsA(anything), reason: bad);
    }
  });

  test('a wrong proof, the program\'s own proof sent back, or the old hello with the code are refused', () async {
    final token = bridge.code.split('-').last;
    for (final wrong in ['wrong', 'reflect', 'old']) {
      final (ws, messages) = await connect();
      const mine = 'extension-number-0123456789';
      if (wrong == 'old') {
        ws.add(jsonEncode({'type': 'hello', 'code': token}));
      } else {
        ws.add(jsonEncode({'type': 'hello', 'nonce': mine}));
        final challenge = await next(messages);
        ws.add(
          jsonEncode({
            'type': 'proof',
            'proof': wrong == 'reflect'
                ? challenge['proof']
                : ExtensionBridge.proofOf('not-the-code', 'ext', mine, '${challenge['nonce']}'),
          }),
        );
      }
      expect(await messages.moveNext().timeout(const Duration(seconds: 5)), isFalse, reason: wrong);
      expect(ws.closeCode, 4001, reason: wrong);
      expect(bridge.state, ExtensionState.waiting, reason: wrong);
    }
  });

  test('a web page cannot connect, and a connection that says nothing is closed', () async {
    final port = bridge.code.split('-').first;
    await expectLater(
      WebSocket.connect('ws://127.0.0.1:$port/cts', headers: {'origin': 'https://example.com'}),
      throwsA(isA<WebSocketException>()),
    );
    final (ws, messages) = await connect();
    expect(await messages.moveNext().timeout(const Duration(seconds: 10)), isFalse);
    expect(ws.closeCode, 4000);
  });
}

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

  Future<Map<String, Object?>> next(StreamIterator<Object?> messages) async {
    expect(await messages.moveNext().timeout(const Duration(seconds: 5)), isTrue);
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
    expect((await next(messages))['type'], 'welcome');
    expect(bridge.state, ExtensionState.connected);
    expect(bridge.browser, 'Chrome');
    await ws.close();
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

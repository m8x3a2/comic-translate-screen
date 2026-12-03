/// The user's own Chrome or Edge as the browser of the chat sites: the
/// program's extension (assets/web_chat/extension) connects to this
/// computer only (127.0.0.1) and does what the program asks in a tab of its
/// own. The browser stays the user's, updated by itself, signed in as the
/// user is. New in this project.
///
/// Only extensions may connect (the browser sets the Origin of their
/// connections), and only one that knows the code the program shows. The
/// code itself never goes over the connection: each side proves it knows it
/// (HMAC-SHA-256 over both sides' random numbers), the program first, so
/// something else on the port learns nothing and a stranger cannot pass.
/// After that every message both ways is sealed: signed with a key of this
/// connection (from the code and both numbers) and numbered, so a message
/// put in, changed or played again ends the connection.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:ct_core/ct_core.dart';

import 'web_chat_runner.dart';

/// The port tried first (another free one when it is taken; the code tells
/// the extension which).
const extensionBridgePort = 47815;

/// Connection state, for the settings.
enum ExtensionState { off, waiting, connected }

class ExtensionBridge {
  ExtensionBridge({required this.codeFile, this.preferredPort = extensionBridgePort, EventLog? log})
    : log = log ?? EventLog.silent();

  /// Keeps the code between starts (`web_chat/extension.json`).
  final File codeFile;
  final int preferredPort;
  final EventLog log;

  HttpServer? _server;
  WebSocket? _socket;
  _Seal? _seal;
  String _token = '';
  String _browser = '';
  var _nextId = 0;
  final Map<int, Completer<Object?>> _calls = {};
  final _states = StreamController<ExtensionState>.broadcast();
  Timer? _ping;

  /// What the user types into the extension: `port-secret`.
  String get code => _server == null ? '' : '${_server!.port}-$_token';

  ExtensionState get state => _server == null
      ? ExtensionState.off
      : _socket == null
      ? ExtensionState.waiting
      : ExtensionState.connected;

  /// The browser the extension runs in (its user agent), once connected.
  String get browser => _browser;

  Stream<ExtensionState> get states => _states.stream;

  /// Starts listening on 127.0.0.1 (nothing listens until the user chose
  /// their own browser).
  Future<void> start() async {
    if (_server != null) return;
    var saved = <String, Object?>{};
    try {
      saved = (jsonDecode(await codeFile.readAsString()) as Map).cast<String, Object?>();
    } on Object {
      saved = {};
    }
    _token = saved['token'] is String && (saved['token'] as String).length >= 16
        ? saved['token'] as String
        : _newToken();
    final port = (saved['port'] as num?)?.toInt() ?? preferredPort;
    try {
      _server = await HttpServer.bind(InternetAddress.loopbackIPv4, port);
    } on SocketException {
      _server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    }
    await _save();
    _server!.listen(_onRequest, onError: (Object e) => log.warn('extension_bridge_error', {'error': '$e'}));
    log.info('extension_bridge_start', {'port': _server!.port});
    _states.add(state);
  }

  /// A new code: the extension connected with the old one is let go.
  Future<void> newCode() async {
    _token = _newToken();
    await _save();
    await _socket?.close(4001, 'new code');
    _socket = null;
    _seal = null;
    _states.add(state);
  }

  Future<void> _save() async {
    await codeFile.parent.create(recursive: true);
    await codeFile.writeAsString(jsonEncode({'port': _server?.port ?? preferredPort, 'token': _token}));
  }

  static String _newToken() {
    const letters = 'abcdefghijkmnpqrstuvwxyz23456789';
    final r = Random.secure();
    return List.generate(20, (_) => letters[r.nextInt(letters.length)]).join();
  }

  Future<void> _onRequest(HttpRequest req) async {
    final origin = req.headers.value('origin') ?? '';
    final fromExtension = RegExp(r'^(chrome-extension|moz-extension|extension)://').hasMatch(origin);
    if (req.uri.path != '/cts' || !WebSocketTransformer.isUpgradeRequest(req) || !fromExtension) {
      req.response.statusCode = HttpStatus.forbidden;
      await req.response.close();
      return;
    }
    final socket = await WebSocketTransformer.upgrade(req);
    // hello (the extension's number) → challenge (the program's number and
    // proof) → proof (the extension's) → welcome.
    String? theirs;
    String? mine;
    Map<String, Object?>? hello;
    var trusted = false;
    final timer = Timer(const Duration(seconds: 5), () {
      if (!trusted) socket.close(4000, 'no hello');
    });
    socket.listen(
      (data) {
        final Map<String, Object?> m;
        try {
          m = (jsonDecode(data as String) as Map).cast<String, Object?>();
        } on Object {
          if (trusted) socket.close(4003, 'not sealed');
          return;
        }
        if (!trusted) {
          if (theirs == null) {
            final nonce = m['nonce'];
            if (m['type'] != 'hello' || nonce is! String || nonce.length < 16) {
              socket.close(4001, 'no hello');
              return;
            }
            theirs = nonce;
            hello = m;
            mine = base64Encode(List.generate(16, (_) => Random.secure().nextInt(256)));
            socket.add(
              jsonEncode({'type': 'challenge', 'nonce': mine, 'proof': proofOf(_token, 'app', theirs!, mine!)}),
            );
            return;
          }
          final proof = m['proof'];
          if (m['type'] != 'proof' || proof is! String || !_same(proof, proofOf(_token, 'ext', theirs!, mine!))) {
            log.warn('extension_bridge_refused', {'origin': origin});
            socket.close(4001, 'wrong code');
            return;
          }
          trusted = true;
          timer.cancel();
          _accept(socket, hello!, _Seal(sessionKey(_token, theirs!, mine!)));
          return;
        }
        if (socket != _socket) return;
        final seal = _seal!;
        final payload = unseal(seal.key, 'ext', data);
        final seq = payload?['seq'];
        if (payload == null || seq is! int || seq != seal.received + 1) {
          log.warn('extension_bridge_tampered', {});
          socket.close(4003, 'not sealed');
          return;
        }
        seal.received = seq;
        handleReply(payload);
      },
      onDone: () {
        timer.cancel();
        if (socket == _socket) {
          _socket = null;
          _seal = null;
          _browser = '';
          for (final c in _calls.values) {
            c.completeError(const WebPageClosed());
          }
          _calls.clear();
          log.info('extension_bridge_gone', {});
          _states.add(state);
        }
      },
    );
  }

  /// A sealed answer of the extension to a request.
  void handleReply(Map<String, Object?> m) {
    final id = (m['id'] as num?)?.toInt();
    final call = id == null ? null : _calls.remove(id);
    if (call == null) return;
    if (m['ok'] == true) {
      call.complete(m['result']);
    } else if (m['permission'] is String) {
      call.completeError(
        TranslationException(
          'allow ${m['permission']} in the extension: click its icon in the browser, then "Allow"',
          kind: TranslationErrorKind.config,
        ),
      );
    } else if (m['refused'] == true) {
      call.completeError(
        TranslationException('the extension refused: ${m['error']}', kind: TranslationErrorKind.config),
      );
    } else {
      final error = '${m['error'] ?? 'failed'}';
      call.completeError(
        error.contains('closed')
            ? const WebPageClosed()
            : m['notRun'] == true
            ? WebPageBusy.notRun(error)
            : WebPageBusy(error),
      );
    }
  }

  /// The key that seals the messages of one connection: HMAC-SHA-256 of
  /// `session|extension's number|program's number` with [secret].
  static List<int> sessionKey(String secret, String extensionNonce, String programNonce) =>
      Hmac(sha256, utf8.encode(secret)).convert(utf8.encode('session|$extensionNonce|$programNonce')).bytes;

  /// [payload] (with its `seq`) sealed by [side] (`app`, `ext`):
  /// `{"p": payload as JSON, "m": HMAC-SHA-256 of "side|p", Base64}`.
  static String seal(List<int> key, String side, Map<String, Object?> payload) {
    final p = jsonEncode(payload);
    return jsonEncode({'p': p, 'm': base64Encode(Hmac(sha256, key).convert(utf8.encode('$side|$p')).bytes)});
  }

  /// The payload of a message sealed by [side], or null when the seal does
  /// not hold.
  static Map<String, Object?>? unseal(List<int> key, String side, String data) {
    try {
      final env = (jsonDecode(data) as Map).cast<String, Object?>();
      final p = env['p'];
      final m = env['m'];
      if (p is! String || m is! String) return null;
      final expected = base64Encode(Hmac(sha256, key).convert(utf8.encode('$side|$p')).bytes);
      if (!_same(m, expected)) return null;
      return (jsonDecode(p) as Map).cast<String, Object?>();
    } on Object {
      return null;
    }
  }

  /// [payload] to the extension, sealed and numbered.
  void _send(WebSocket socket, _Seal seal, Map<String, Object?> payload) =>
      socket.add(ExtensionBridge.seal(seal.key, 'app', {...payload, 'seq': ++seal.sent}));

  /// What one side sends to show it knows [secret]: HMAC-SHA-256 of
  /// `side|extension's number|program's number`, Base64.
  static String proofOf(String secret, String side, String extensionNonce, String programNonce) =>
      base64Encode(Hmac(sha256, utf8.encode(secret)).convert(utf8.encode('$side|$extensionNonce|$programNonce')).bytes);

  /// Compares in the same time whatever the strings (a stranger learns
  /// nothing from how long a wrong proof took).
  static bool _same(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  void _accept(WebSocket socket, Map<String, Object?> hello, _Seal seal) {
    final old = _socket;
    _socket = socket;
    _seal = seal;
    _browser = '${hello['browser'] ?? ''}';
    old?.close(4002, 'another extension connected');
    _send(socket, seal, {'type': 'welcome'});
    _ping?.cancel();
    // Messages keep the extension's service worker awake.
    _ping = Timer.periodic(const Duration(seconds: 20), (_) {
      if (_socket == socket) _send(socket, seal, {'type': 'ping'});
    });
    log.info('extension_bridge_connected', {'version': '${hello['version'] ?? ''}'});
    _states.add(state);
  }

  /// Asks the extension to do [type] with [args]; its result.
  Future<Object?> request(String type, Map<String, Object?> args, {Duration timeout = const Duration(seconds: 60)}) {
    final socket = _socket;
    final seal = _seal;
    if (socket == null || seal == null) throw const WebPageClosed();
    final id = _nextId++;
    final done = _calls[id] = Completer<Object?>();
    _send(socket, seal, {'id': id, 'type': type, ...args});
    return done.future.timeout(
      timeout,
      onTimeout: () {
        _calls.remove(id);
        throw WebPageBusy('the extension did not answer "$type" in ${timeout.inSeconds} s');
      },
    );
  }

  /// The extension's tab for [recipe] (requests carry its sites: the
  /// extension acts only on them), or an error the user can act on.
  WebPage page(WebRecipe recipe) {
    if (_socket == null) {
      throw TranslationException(
        'the extension in your browser is not connected: open Chrome or Edge, and in the extension enter the code '
        'shown in Settings (the chat site)',
        kind: TranslationErrorKind.config,
      );
    }
    return _ExtensionPage(this, recipe.domains);
  }

  Future<void> dispose() async {
    _ping?.cancel();
    await _socket?.close(1001, 'the program closes');
    _socket = null;
    await _server?.close(force: true);
    _server = null;
    await _states.close();
  }
}

class _ExtensionPage implements WebPage {
  _ExtensionPage(this.bridge, this.domains);

  final ExtensionBridge bridge;

  /// The recipe's sites: the extension refuses a page of any other.
  final List<String> domains;

  @override
  Future<Object?> call(String method, Map<String, Object?> args) async {
    if (bridge.state != ExtensionState.connected) throw const WebPageClosed();
    return bridge.request('call', {
      'method': method,
      'args': args,
      'domains': domains,
    }, timeout: const Duration(seconds: 30));
  }

  @override
  Future<void> open(Uri url) async {
    if (bridge.state != ExtensionState.connected) throw const WebPageClosed();
    await bridge.request('open', {'url': url.toString(), 'domains': domains});
  }

  /// As the browser reports the tab's document.
  @override
  Future<Uri?> currentUrl() async {
    if (bridge.state != ExtensionState.connected) return null;
    final url = await bridge.request('url', const {});
    return url is String ? Uri.tryParse(url) : null;
  }

  @override
  Future<void> show() async {
    if (bridge.state != ExtensionState.connected) throw const WebPageClosed();
    await bridge.request('show', const {});
  }

  @override
  Future<void> hide() async {
    if (bridge.state != ExtensionState.connected) return;
    await bridge.request('hide', const {});
  }
}

/// The seal of the connection: its key and the numbers sent and received.
class _Seal {
  _Seal(this.key);

  final List<int> key;
  int sent = 0;
  int received = 0;
}

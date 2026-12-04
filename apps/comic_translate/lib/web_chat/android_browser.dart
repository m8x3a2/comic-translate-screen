/// The chat sites' browser window on Android: the Android System WebView in
/// a window of the program (`android/.../WebChatTool.kt`, channel
/// `comic_translate/web_chat`). One window per profile; shown, it covers the
/// screen (over other apps when the program may draw over them) with a bar of
/// its own: back, load again, hide, close. Hidden, the page goes on working.
/// The page agent goes into every document before the site's own scripts, as
/// in WebView2 on Windows. New in this project.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io' show HttpDate;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/services.dart';

import 'chat_browser.dart';
import 'web_chat_runner.dart';

/// What the window's bar says, in the interface language (back, load again
/// and close show as arrows and a cross; these are their names for
/// TalkBack and a long press).
class AndroidBrowserLabels {
  const AndroidBrowserLabels({required this.back, required this.reload, required this.hide, required this.close});

  final String back;
  final String reload;
  final String hide;
  final String close;

  Map<String, String> toMap() => {'back': back, 'reload': reload, 'hide': hide, 'close': close};
}

/// The agent as the WebView puts it into every document of the window: the
/// page itself only (the WebView puts it into frames too, WebView2 does not).
String androidAgentScript(String agent) => 'if (window.top === window) {\n$agent\n}';

class AndroidBrowser implements ChatBrowser {
  AndroidBrowser({
    required this.agentSource,
    required this.title,
    required this.labels,
    EventLog? log,
    MethodChannel? channel,
  }) : log = log ?? EventLog.silent(),
       _channel = channel ?? const MethodChannel('comic_translate/web_chat') {
    _channel.setMethodCallHandler(_onCall);
  }

  /// The page agent (`assets/web_chat/agent.js`).
  final String agentSource;

  /// The window's title for a profile.
  final String Function(WebProfile profile) title;
  final AndroidBrowserLabels Function() labels;
  final EventLog log;
  final MethodChannel _channel;

  final Map<WebProfile, AndroidPage> _pages = {};
  final Map<WebProfile, Future<AndroidPage>> _opening = {};

  Future<Object?> _onCall(MethodCall call) async {
    final args = (call.arguments as Map?)?.cast<String, Object?>() ?? const {};
    final profile = WebProfile.values.asNameMap()['${args['profile']}'];
    final page = profile == null ? null : _pages[profile];
    switch (call.method) {
      case 'closed':
        if (page != null) {
          page.closed = true;
          _pages.remove(profile);
        }
        log.info('web_window_closed', {'profile': profile?.name});
      case 'loadError':
        final detail = '${args['detail'] ?? ''}';
        page?.loadError = detail.isEmpty ? 'error' : detail;
        log.warn('web_window_load_error', {'profile': profile?.name, 'detail': detail});
    }
    return null;
  }

  @override
  Future<WebPage> page(WebProfile profile, {bool hidden = false}) {
    final open = _pages[profile];
    if (open != null && !open.closed) return Future.value(open);
    return _opening[profile] ??= _create(profile, hidden).whenComplete(() {
      // Returning the removed entry would make this Future wait for itself.
      _opening.remove(profile);
    });
  }

  Future<AndroidPage> _create(WebProfile profile, bool hidden) async {
    final sw = Stopwatch()..start();
    try {
      await _channel.invokeMethod<bool>('open', {
        'profile': profile.name,
        'hidden': hidden,
        'agent': androidAgentScript(agentSource),
        'title': title(profile),
        'labels': labels().toMap(),
      });
    } on PlatformException catch (e) {
      if (e.code == 'shared') throw TranslationException(cleanUnavailable, kind: TranslationErrorKind.config);
      if (e.code == 'unsupported') {
        throw TranslationException(
          'the Android System WebView of this phone is too old for the chat sites: update "Android System WebView" '
          '(or Chrome) in Google Play',
          kind: TranslationErrorKind.config,
        );
      }
      throw TranslationException('the browser window did not open: ${e.message ?? e.code}');
    }
    final page = AndroidPage(_channel, profile);
    _pages[profile] = page;
    log.info('web_window_open', {'profile': profile.name, 'hidden': hidden, 'ms': sw.elapsedMilliseconds});
    return page;
  }

  @override
  bool isOpen(WebProfile profile) => !(_pages[profile]?.closed ?? true);

  @override
  WebPage? openPage(WebProfile profile) => isOpen(profile) ? _pages[profile] : null;

  @override
  Future<void> reset(WebProfile profile) async {
    _pages.remove(profile)?.closed = true;
    try {
      await _channel.invokeMethod<bool>('reset', {'profile': profile.name});
    } on PlatformException catch (e) {
      if (e.code == 'shared') {
        throw TranslationException(
          'this phone\'s Android System WebView keeps one profile for both windows, so "Clean" cannot be wiped '
          'alone: update "Android System WebView" in Google Play',
          kind: TranslationErrorKind.config,
        );
      }
      rethrow;
    }
    log.info('web_window_reset', {'profile': profile.name});
  }

  /// Android's cookie store tells only names and values for an address: the
  /// cookies read here are of the site's host, for its whole path, secure,
  /// for 30 days (the site renews them as it does).
  @override
  Future<List<WebCookie>> cookiesOf(WebProfile profile, WebRecipe recipe) async {
    final urls = {recipe.start.origin, for (final d in recipe.domains) 'https://$d'};
    final Map<Object?, Object?>? found;
    try {
      found = await _channel.invokeMapMethod<Object?, Object?>('getCookies', {
        'profile': profile.name,
        'urls': [...urls],
      });
    } on PlatformException catch (e) {
      if (e.code == 'shared') throw TranslationException(cleanUnavailable, kind: TranslationErrorKind.config);
      rethrow;
    }
    final expires = DateTime.now().toUtc().add(const Duration(days: 30));
    final out = <String, WebCookie>{};
    for (final MapEntry(:key, :value) in (found ?? const {}).entries) {
      final host = Uri.tryParse('$key')?.host ?? '';
      for (final part in '${value ?? ''}'.split(';')) {
        final i = part.indexOf('=');
        if (i <= 0) continue;
        final name = part.substring(0, i).trim();
        out['$host $name'] = WebCookie(name: name, value: part.substring(i + 1).trim(), domain: host, expires: expires);
      }
    }
    return [...out.values];
  }

  @override
  Future<int> putCookies(WebProfile profile, List<WebCookie> cookies) async {
    String line(WebCookie c) => [
      '${c.name}=${c.value}',
      // A Domain makes it one of the subdomains too: only when it was.
      if (!c.hostOnly && c.domain.isNotEmpty && !c.name.startsWith('__Host-')) 'Domain=${c.domain}',
      'Path=${c.path}',
      if (c.expires != null) 'Expires=${HttpDate.format(c.expires!)}',
      if (c.secure) 'Secure',
      if (c.httpOnly) 'HttpOnly',
      if (c.sameSite.isNotEmpty) 'SameSite=${c.sameSite}',
    ].join('; ');
    try {
      final n = await _channel.invokeMethod<int>('setCookies', {
        'profile': profile.name,
        'cookies': [
          for (final c in cookies) {'url': 'https://${c.domain}${c.path}', 'line': line(c)},
        ],
      });
      return n ?? 0;
    } on PlatformException catch (e) {
      if (e.code == 'shared') throw TranslationException(cleanUnavailable, kind: TranslationErrorKind.config);
      rethrow;
    }
  }

  @override
  bool get cookieAttributesKnown => false;

  @override
  bool get hasDevTools => false;

  @override
  Future<void> openDevTools(WebProfile profile) =>
      throw UnsupportedError('the developer tools are on Windows (for recipes made on a computer)');

  /// Why "Clean" does not open on a WebView without profiles of its own.
  static const cleanUnavailable =
      'the "Clean" profile is not available on this phone: its Android System WebView keeps one profile for both '
      'windows, so "Clean" would show what you signed in to in "Mine". Choose "Mine", or update "Android System '
      'WebView" in Google Play';

  /// Whether the WebView keeps the profiles apart (null: unknown).
  Future<bool?> profilesApart() async {
    final info = await _channel.invokeMapMethod<String, Object?>('available').catchError((Object _) => null);
    final v = info?['profiles'];
    return v is bool ? v : null;
  }

  @override
  Future<List<String>> describe() async {
    final info = await _channel.invokeMapMethod<String, Object?>('available').catchError((Object _) => null);
    if (info == null) return ['- WebView: unknown'];
    return [
      '- WebView: ${info['webview'] ?? 'unknown'}',
      '- Page agent before the site\'s scripts: ${info['docStart'] == true ? 'yes' : 'no (WebView too old)'}',
      '- Profiles kept apart: ${info['profiles'] == true ? 'yes' : 'no (one for both)'}',
      '- Over other apps: ${info['overlay'] == true ? 'allowed' : 'not allowed (the window shows in the program)'}',
    ];
  }

  @override
  Future<void> dispose() async {
    for (final profile in [..._pages.keys]) {
      _pages.remove(profile)?.closed = true;
      await _channel.invokeMethod<void>('close', {'profile': profile.name}).catchError((Object _) {});
    }
  }
}

class AndroidPage implements WebPage, WebPageLoadErrors {
  AndroidPage(this._channel, this.profile);

  final MethodChannel _channel;
  final WebProfile profile;
  bool closed = false;

  @override
  String? loadError;

  @override
  void clearLoadError() {
    loadError = null;
    unawaited(_channel.invokeMethod<void>('clearLoadError', {'profile': profile.name}).catchError((Object _) {}));
  }

  Map<String, Object?> get _args => {'profile': profile.name};

  Never _lost(PlatformException e) {
    if (e.code == 'closed') {
      closed = true;
      throw const WebPageClosed();
    }
    throw WebPageBusy(e.message ?? e.code);
  }

  @override
  Future<Object?> call(String method, Map<String, Object?> args) async {
    if (closed) throw const WebPageClosed();
    // As in WebView2: the agent is put into every document before the
    // page's own scripts and never later.
    final script =
        '(() => { const a = window.__cts; if (!a) return {"__noagent": true}; '
        'return a[${jsonEncode(method)}](${jsonEncode(args)}); })()';
    final String? json;
    try {
      json = await _channel.invokeMethod<String>('evaluate', {..._args, 'script': script});
    } on PlatformException catch (e) {
      _lost(e);
    }
    final Object? result;
    try {
      result = json == null ? null : jsonDecode(json);
    } on FormatException {
      throw const WebPageBusy('no answer');
    }
    if (result is Map && result['__noagent'] == true) throw const WebPageBusy.notRun('no agent');
    return result;
  }

  @override
  Future<void> open(Uri url) async {
    if (closed) throw const WebPageClosed();
    loadError = null;
    try {
      await _channel.invokeMethod<void>('load', {..._args, 'url': url.toString()});
    } on PlatformException catch (e) {
      _lost(e);
    }
  }

  @override
  Future<void> show() async {
    if (closed) throw const WebPageClosed();
    try {
      await _channel.invokeMethod<void>('show', _args);
    } on PlatformException catch (e) {
      _lost(e);
    }
  }

  @override
  Future<void> hide() async {
    if (closed) return;
    await _channel.invokeMethod<void>('hide', _args).catchError((Object _) {});
  }

  @override
  Future<Uri?> currentUrl() async {
    if (closed) return null;
    final url = await _channel.invokeMethod<String>('url', _args).catchError((Object _) => null);
    return url == null ? null : Uri.tryParse(url);
  }
}

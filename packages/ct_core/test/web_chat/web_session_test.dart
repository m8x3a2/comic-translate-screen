// "Transfer the sign-in": what the user pastes, read for one recipe's site.

import 'dart:convert';

import 'package:ct_core/ct_core.dart';
import 'package:test/test.dart';

WebRecipe _recipe({Map<String, Object?>? session}) => WebRecipe.fromJson({
  'format': webRecipeFormat,
  'version': 1,
  'id': 'deep',
  'name': 'Deep',
  'start': 'https://chat.example.com/',
  'domains': ['example.com'],
  'steps': [
    {'do': 'send', 'press': 'Enter'},
    {'do': 'read'},
  ],
  'session': ?session,
});

void main() {
  test('a recipe says where its site keeps the sign-in', () {
    final keys = _recipe(
      session: {
        'localStorage': ['userToken'],
        'help': 'F12 → Application',
      },
    ).session!;
    expect(keys.localStorage, ['userToken']);
    expect(keys.help, 'F12 → Application');
    expect(_recipe().session, isNull);
    expect(() => _recipe(session: {'help': 'x'}), throwsFormatException, reason: 'names nothing');
    expect(() => _recipe(session: {'cookies': 'sid'}), throwsFormatException);
  });

  test('the bare value of the one key the recipe names', () {
    final r = _recipe(
      session: {
        'localStorage': ['userToken'],
      },
    );
    // DeepSeek keeps a JSON object under its key: the whole of it is the value.
    final s = WebSession.parse(' {"value":"abc","__version":"0"} ', r);
    expect(s.storage, {'userToken': '{"value":"abc","__version":"0"}'});
    // Names the recipe lists: names and values.
    expect(WebSession.parse('{"userToken": "t"}', r).storage, {'userToken': 't'});
    expect(WebSession.parse('{"a": "1", "b": 2}', _recipe()).storage, {'a': '1', 'b': '2'}, reason: 'no session');
    final bare = WebSession.parse('eyJhbGciOi.secret', r);
    expect(bare.storage, {'userToken': 'eyJhbGciOi.secret'});
    expect(bare.cookies, isEmpty);
    expect(WebSession.parse('"quoted-token"', r).storage, {'userToken': 'quoted-token'});
    expect(WebSession.parse('userToken=abc', r).storage, {'userToken': 'abc'});
  });

  test('name=value lines: a name the recipe lists as a cookie becomes a cookie of its site', () {
    final r = _recipe(
      session: {
        'localStorage': ['userToken'],
        'cookies': ['sid'],
      },
    );
    final s = WebSession.parse('userToken = t1\nsid=c2', r);
    expect(s.storage, {'userToken': 't1'});
    expect(s.cookies.single.name, 'sid');
    expect(s.cookies.single.value, 'c2');
    expect(() => WebSession.parse('just a value', r), throwsFormatException, reason: 'two keys: which one?');
  });

  test('a Cookie-Editor export: only the cookies of the recipe’s sites, with their attributes; HttpOnly refused', () {
    final export = jsonEncode([
      {'domain': '.example.com', 'name': 'guard', 'value': 'fictional', 'httpOnly': true},
      {
        'domain': '.example.com',
        'name': 'sid',
        'value': 'v1',
        'path': '/',
        'secure': true,
        'httpOnly': false,
        'expirationDate': 1893456000,
        'sameSite': 'no_restriction',
      },
      {'domain': 'chat.example.com', 'name': 'pref', 'value': 'dark', 'secure': false, 'sameSite': 'lax'},
      {'domain': '.collector.example.net', 'name': 'x', 'value': 'y'},
    ]);
    final s = WebSession.parse(export, _recipe());
    expect([for (final c in s.cookies) c.name], ['sid', 'pref']);
    expect(s.skipped, 1);
    expect(s.refused, 1, reason: 'a protected cookie is not weakened into one the page can read');
    final sid = s.cookies.first;
    expect(sid.domain, 'example.com');
    expect(sid.expires, DateTime.utc(2030));
    expect(sid.sameSite, 'None');
    expect(s.cookies.last.secure, isFalse);
    expect(s.cookies.last.sameSite, 'Lax');
    expect(s.toJson()['cookies'], hasLength(2));
  });

  test('cookies.txt (Netscape): HttpOnly lines refused; nothing of the site is an error', () {
    const txt =
        '# Netscape HTTP Cookie File\n'
        '#HttpOnly_.example.com\tTRUE\t/\tTRUE\t1893456000\tguard\tfictional\n'
        '.example.com\tTRUE\t/\tTRUE\t1893456000\tsid\tv1\n'
        'other.org\tFALSE\t/\tFALSE\t0\tz\tq\n';
    final s = WebSession.parse(txt, _recipe());
    expect(s.cookies.single.name, 'sid');
    expect(s.cookies.single.secure, isTrue);
    expect(s.skipped, 1);
    expect(s.refused, 1);
    expect(
      () => WebSession.parse('#HttpOnly_.example.com\tTRUE\t/\tTRUE\t0\tguard\tfictional', _recipe()),
      throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('HttpOnly'))),
    );
    expect(
      () => WebSession.parse('other.org\tFALSE\t/\tFALSE\t0\tz\tq', _recipe()),
      throwsA(isA<FormatException>().having((e) => e.message, 'message', contains('nothing for chat.example.com'))),
    );
    expect(() => WebSession.parse('   ', _recipe()), throwsFormatException);
    expect(() => WebSession.parse('a value', _recipe()), throwsFormatException, reason: 'no session in the recipe');
  });

  test('the program\'s window sets protected cookies itself: kept with protectedToo, refused without', () {
    final export = jsonEncode([
      {'name': 'ds_session_id', 'value': 's1', 'domain': '.chat.example.com', 'httpOnly': true, 'secure': true},
      {'name': 'aws-waf-token', 'value': 'w', 'domain': 'chat.example.com', 'httpOnly': false},
    ]);
    final kept = WebSession.parse(export, _recipe(), protectedToo: true);
    expect(kept.cookies.map((c) => c.name), ['ds_session_id', 'aws-waf-token']);
    expect(kept.cookies.first.httpOnly, isTrue);
    expect(kept.refused, 0);
    expect(WebSession.parse(export, _recipe()).refused, 1);
  });

  test('the sign-in copied as text comes back whole: cookies with their attributes and local storage', () {
    final session = WebSession(
      cookies: [
        WebCookie(
          name: 'ds_session_id',
          value: 'v=1',
          domain: 'chat.example.com',
          httpOnly: true,
          sameSite: 'Lax',
          expires: DateTime.utc(2027, 1, 2),
        ),
      ],
      storage: const {'userToken': '{"value":"t"}'},
    );
    final text = session.toExportText('chat.example.com');
    expect(jsonDecode(text)['format'], webSignInFormat);
    final back = WebSession.parse(text, _recipe(), protectedToo: true);
    final c = back.cookies.single;
    expect(
      (c.name, c.value, c.domain, c.httpOnly, c.sameSite),
      ('ds_session_id', 'v=1', 'chat.example.com', true, 'Lax'),
    );
    expect(c.expires, DateTime.utc(2027, 1, 2));
    expect(back.storage, {'userToken': '{"value":"t"}'});
  });

  test('Codex: a sign-in of another origin or site is refused, never written into this one', () {
    final other = const WebSession(
      storage: {'k': 'v'},
      origin: 'https://evil.example.org',
    ).toExportText('evil.example.org');
    expect(() => WebSession.parse(other, _recipe(), protectedToo: true), throwsFormatException);
    // An older text without its origin: by its site.
    final oldOther = jsonEncode({
      'format': webSignInFormat,
      'site': 'evil.example.org',
      'cookies': [],
      'localStorage': {'k': 'v'},
    });
    expect(() => WebSession.parse(oldOther, _recipe(), protectedToo: true), throwsFormatException);
    final mine = const WebSession(
      storage: {'k': 'v'},
      origin: 'https://chat.example.com',
    ).toExportText('chat.example.com');
    final back = WebSession.parse(mine, _recipe(), protectedToo: true);
    expect(back.origin, 'https://chat.example.com');
    expect(back.storage, {'k': 'v'});
  });

  test('Codex: a cookie of one host and one of the subdomains too stay apart in every format', () {
    final export = jsonEncode([
      {'name': 'a', 'value': '1', 'domain': 'chat.example.com', 'hostOnly': true},
      {'name': 'b', 'value': '2', 'domain': '.example.com', 'hostOnly': false},
      {'name': 'c', 'value': '3', 'domain': '.example.com'},
    ]);
    final s = WebSession.parse(export, _recipe(), protectedToo: true);
    expect(
      [for (final c in s.cookies) (c.name, c.domain, c.hostOnly)],
      [('a', 'chat.example.com', true), ('b', 'example.com', false), ('c', 'example.com', false)],
    );
    // Copied and pasted back: the same.
    final again = WebSession.parse(s.toExportText('chat.example.com'), _recipe(), protectedToo: true);
    expect([for (final c in again.cookies) c.hostOnly], [true, false, false]);
    // cookies.txt: the second field says the subdomains.
    final txt = WebSession.parse(
      'chat.example.com\tFALSE\t/\tTRUE\t0\tx\t1\n.example.com\tTRUE\t/\tTRUE\t0\ty\t2',
      _recipe(),
      protectedToo: true,
    );
    expect([for (final c in txt.cookies) c.hostOnly], [true, false]);
  });

  test('Codex: only the cookies the browser sends to the site\'s own host, whatever the recipe\'s domains', () {
    final export = jsonEncode([
      {'name': 'mine', 'value': '1', 'domain': 'chat.example.com', 'hostOnly': true},
      {'name': 'parent', 'value': '2', 'domain': '.example.com', 'hostOnly': false},
      {'name': 'other', 'value': '3', 'domain': 'mail.example.com', 'hostOnly': true},
    ]);
    final s = WebSession.parse(export, _recipe(), protectedToo: true);
    expect(s.cookies.map((c) => c.name), ['mine', 'parent']);
    expect(s.skipped, 1);
    expect(
      const WebCookie(name: 'a', value: '', domain: 'example.com', hostOnly: false).appliesTo('chat.example.com'),
      isTrue,
    );
    expect(const WebCookie(name: 'a', value: '', domain: 'example.com').appliesTo('chat.example.com'), isFalse);
  });
}

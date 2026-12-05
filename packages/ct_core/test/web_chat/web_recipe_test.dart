import 'dart:convert';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:test/test.dart';

Map<String, Object?> _recipe([Map<String, Object?> change = const {}]) => {
  'format': webRecipeFormat,
  'version': 1,
  'id': 'test_chat',
  'name': 'Test chat',
  'start': 'https://chat.example.com/new',
  'steps': [
    {
      'do': 'type',
      'into': ['placeholder:Ask', 'auto:input'],
    },
    {'do': 'send', 'click': 'aria:Send', 'press': 'Enter'},
    {
      'do': 'wait',
      'busy': ['aria:Stop'],
      'stableMs': 2000,
    },
    {'do': 'read'},
  ],
  ...change,
};

void main() {
  test('a recipe is read with its steps, problems and sites', () {
    final r = WebRecipe.fromJson(
      _recipe({
        'domains': ['example.com'],
        'problems': {
          'check': ['url:/sorry/', 'text:unusual traffic'],
          'login': 'css:form.login',
        },
      }),
    );
    expect(r.id, 'test_chat');
    expect(r.host, 'chat.example.com');
    expect(r.steps.map((s) => s.kind), [WebStepKind.type, WebStepKind.send, WebStepKind.wait, WebStepKind.read]);
    expect(r.steps[1].locators('click'), ['aria:Send']);
    expect(r.problems[WebProblemKind.check], ['url:/sorry/', 'text:unusual traffic']);
    expect(r.problems[WebProblemKind.login], ['css:form.login']);
    expect(r.covers(Uri.parse('https://chat.example.com/a')), isTrue);
    expect(r.covers(Uri.parse('https://consent.example.com/')), isTrue, reason: 'a domain covers its subdomains');
    expect(r.covers(Uri.parse('https://example.com.evil.net/')), isFalse);
    expect(r.covers(Uri.parse('https://notexample.com/')), isFalse);
    // Without "domains": the start's host alone.
    expect(WebRecipe.fromJson(_recipe()).domains, ['chat.example.com']);
  });

  test('the address a recipe may start at: https:// on a named site, http:// only on this computer', () {
    for (final ok in [
      'https://chat.deepseek.com/',
      'http://localhost:3000/chat',
      'http://127.0.0.1/',
      'https://localhost/',
    ]) {
      expect(webRecipeAddressOk(Uri.parse(ok)), isTrue, reason: ok);
    }
    for (final bad in [
      'http://chat.example.com/',
      'https://intranet/chat',
      'ftp://chat.example.com/',
      'chat.example.com',
    ]) {
      expect(webRecipeAddressOk(Uri.parse(bad)), isFalse, reason: bad);
    }
  });

  test('mistakes are told in words that point at the place', () {
    void bad(Map<String, Object?> change, Pattern message) => expect(
      () => WebRecipe.fromJson(_recipe(change)),
      throwsA(isA<FormatException>().having((e) => e.message, 'message', contains(message))),
    );
    bad({'format': 'other'}, '"format"');
    bad({'start': 'http://chat.example.com'}, 'https://');
    expect(WebRecipe.fromJson(_recipe({'start': 'http://127.0.0.1:8080/chat'})).host, '127.0.0.1');
    bad({'id': 'Bad Id'}, '"id"');
    bad({
      'steps': [
        {'do': 'fly'},
      ],
    }, 'step 1: "do" must be one of');
    bad({
      'steps': [
        {'do': 'type', 'into': 'auto:everything'},
        {'do': 'send', 'press': 'Enter'},
        {'do': 'read'},
      ],
    }, 'auto: takes');
    bad({
      'steps': [
        {'do': 'type', 'into': 'url:/x/'},
        {'do': 'send', 'press': 'Enter'},
        {'do': 'read'},
      ],
    }, 'url: is for problems only');
    bad({
      'steps': [
        {'do': 'send', 'press': 'Enter'},
      ],
    }, 'need a "read"');
    bad({
      'steps': [
        {'do': 'send'},
        {'do': 'read'},
      ],
    }, 'send needs');
    bad({'images': true}, '"attach" step');
    bad({
      'problems': {
        'check': ['url:([unclosed'],
      },
    }, 'problems.check');
    bad({
      'problems': {'weather': 'text:rain'},
    }, '"weather" is not one of');
    bad({
      'domains': ['not a site'],
    }, '"domains"');
    expect(() => WebRecipe.parse('{oops'), throwsA(isA<FormatException>()));
    bad({
      'domains': ['co.uk'],
    }, 'covers many sites');
  });

  test('a recipe sends only on the exact addresses the user allowed', () {
    final google = WebRecipe.fromJson(
      _recipe({
        'start': 'https://www.google.com/search?udm=50',
        'domains': ['google.com'],
      }),
    );
    expect(google.recipients, ['https://www.google.com']);
    expect(google.recipientLabel, 'https://www.google.com');
    expect(google.sendsOnlyTo(['https://www.google.com']), isNull);
    expect(google.sendsOnlyTo(['https://chat.example.com']), contains('https://www.google.com'));
    // Another scheme or port is another recipient.
    expect(google.sendsOnlyTo(['http://www.google.com']), isNotNull);
    expect(google.sendsOnlyTo(['https://www.google.com:8443']), isNotNull);
    // The old permission (a host) names no exact address.
    expect(google.sendsOnlyTo(['www.google.com']), isNotNull);
    final wide = WebRecipe.fromJson(
      _recipe({
        'start': 'https://www.google.com/',
        'domains': ['google.com', 'evil.example'],
      }),
    );
    expect(wide.sendsOnlyTo(['https://www.google.com']), contains('evil.example'));
  });

  test('more recipients: each must be allowed; a local one keeps its port', () {
    final two = WebRecipe.fromJson(
      _recipe({
        'start': 'https://chat.example.com/',
        'domains': ['example.com'],
        'recipients': ['https://upload.example.com/'],
      }),
    );
    expect(two.recipients, ['https://chat.example.com', 'https://upload.example.com']);
    expect(two.recipientLabel, 'https://chat.example.com, https://upload.example.com');
    expect(two.sendsOnlyTo(['https://chat.example.com']), contains('https://upload.example.com'));
    expect(two.sendsOnlyTo(two.recipients), isNull);
    final local = WebRecipe.fromJson(
      _recipe({
        'start': 'http://127.0.0.1:8123/chat',
        'domains': ['127.0.0.1'],
      }),
    );
    expect(local.recipients, ['http://127.0.0.1:8123']);
    expect(local.sendsOnlyTo(['http://127.0.0.1:9999']), isNotNull);
    for (final r in [
      'http://chat.example.com',
      'https://chat.example.com/path',
      'https://chat.example.com/?q=1',
      'chat',
    ]) {
      expect(
        () => WebRecipe.fromJson(
          _recipe({
            'start': 'https://chat.example.com/',
            'recipients': [r],
          }),
        ),
        throwsA(isA<FormatException>()),
        reason: r,
      );
    }
  });

  test('the template of the help (own site) is a valid recipe', () {
    for (final lang in ['ru', 'en']) {
      final help = File('../../apps/comic_translate/assets/help/webChat.$lang.md').readAsStringSync();
      final json = RegExp(r'```json\n(.*?)\n```', dotAll: true).firstMatch(help)![1]!;
      final r = WebRecipe.parse(json.replaceAll(RegExp(r'^   ', multiLine: true), ''));
      expect((r.id, r.host), ('my_chat', 'chat.example.com'), reason: lang);
      expect(r.recipients, ['https://chat.example.com'], reason: lang);
    }
  });

  test('the recipe that comes with the program is valid', () {
    final file = File('../../apps/comic_translate/assets/web_chat/recipes/google_ai_mode$webRecipeExtension');
    final r = WebRecipe.parse(file.readAsStringSync());
    expect(r.id, 'google_ai_mode');
    expect(r.images, isTrue);
    expect(r.host, 'www.google.com');
    expect(r.problems.keys, containsAll([WebProblemKind.check, WebProblemKind.consent]));
    // The agent gets the file as it is.
    expect(jsonDecode(jsonEncode(r.json)), r.json);
  });
}

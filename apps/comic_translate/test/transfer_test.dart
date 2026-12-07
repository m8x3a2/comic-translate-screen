// "Export and import": parts chosen, keys only under a password, and an
// import applied all or nothing.

import 'dart:convert';
import 'dart:io';

import 'package:comic_translate/state/settings_templates.dart';
import 'package:comic_translate/state/transfer.dart';
import 'package:ct_core/ct_core.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter_test/flutter_test.dart';

/// A store that refuses its second write.
class _FailingStore extends MemorySecretStore {
  _FailingStore(super.initial);

  var writes = 0;

  @override
  Future<void> write(String key, String value) async {
    if (++writes == 2) throw StateError('the store refused');
    await super.write(key, value);
  }
}

/// A store that writes once, then refuses every write (putting back too).
class _BrokenAfterFirst extends MemorySecretStore {
  _BrokenAfterFirst(super.initial);

  var writes = 0;

  @override
  Future<void> write(String key, String value) async {
    if (++writes > 1) throw StateError('the store broke');
    await super.write(key, value);
  }
}

void main() {
  final registry = builtInRegistry();
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('cts_transfer_'));
  tearDown(() => dir.deleteSync(recursive: true));

  AppSettings mine() {
    final s = AppSettings(translator: 'openrouter', theme: 'light', modelsDir: r'C:\models', useGpu: true)
      ..sourceLanguage = 'Japanese'
      ..uiScale = 0.7
      ..screenTool = const ScreenToolSettings(swipeToClose: true)
      ..plugins['${AppSettings.ownServerStoragePrefix}home'] = {'api_url': 'https://home.example.org/v1'};
    s.ownServerNames['home'] = 'Home';
    s.recentProjects.add(r'C:\a.ctsproj');
    return s;
  }

  test('only the chosen parts go; without keys nothing secret', () async {
    final text = await encodeTransfer(
      settings: mine(),
      parts: {TransferPart.screen, TransferPart.comic},
      registry: registry,
      secrets: const {'plugin.openrouter.api_key': 'fictional-key'},
    );
    expect(text, isNot(contains('fictional-key')));
    expect(text, isNot(contains('home.example.org')), reason: 'own servers not chosen');
    expect(text, isNot(contains('a.ctsproj')));
    final package = decodeTransfer(text);
    expect(package.parts, {TransferPart.comic, TransferPart.screen});
    expect(package.keys, isNull);
    expect(package.settings.translator, 'openrouter');
    expect(package.settings.screenTool.swipeToClose, isTrue);
    expect(package.settings.theme, AppSettings().theme, reason: 'the interface not chosen');
  });

  test('the keys only under a password; the right one opens them; old sign-ins never go', () async {
    await expectLater(
      encodeTransfer(settings: mine(), parts: {TransferPart.keys}, registry: registry, secrets: const {'k': 'v'}),
      throwsArgumentError,
    );
    final text = await encodeTransfer(
      settings: mine(),
      parts: {TransferPart.keys, TransferPart.servers},
      registry: registry,
      secrets: const {'plugin.openrouter.api_key': 'fictional-key', 'signin:https://chat.example.org': 'cookie'},
      password: 'right horse',
      iterations: 10000,
    );
    expect(text, isNot(contains('fictional-key')));
    final package = decodeTransfer(text);
    expect(package.settings.ownServerNames, {'home': 'Home'});
    expect(await openTransferKeys(package, 'right horse'), {'plugin.openrouter.api_key': 'fictional-key'});
    await expectLater(openTransferKeys(package, 'wrong horse'), throwsA(isA<TransferPasswordException>()));
  });

  test('applied to this device: the chosen parts only, its own things stay', () async {
    final package = decodeTransfer(
      await encodeTransfer(settings: mine(), parts: {TransferPart.comic, TransferPart.interface}, registry: registry),
    );
    final here = AppSettings(modelsDir: '/data/models', useGpu: false)
      ..uiScale = 1.1
      ..recentProjects.add('/b.ctsproj');
    final next = settingsWithTransfer(here, package, {TransferPart.comic}, registry);
    expect((next.translator, next.sourceLanguage), ('openrouter', 'Japanese'));
    expect(next.theme, here.theme, reason: 'the interface was in the file but not ticked');
    expect((next.modelsDir, next.useGpu, next.uiScale), ('/data/models', false, 1.1));
    expect(next.recentProjects, ['/b.ctsproj']);
  });

  test('all or nothing: a key refused puts back the keys, the settings are not touched', () async {
    final store = _FailingStore({'a': 'old-a', 'b': 'old-b'});
    var saved = 0;
    await expectLater(
      applyTransfer(
        next: AppSettings(theme: 'dark'),
        saveSettings: (_) async => saved++,
        store: store,
        secrets: const {'a': 'new-a', 'b': 'new-b'},
      ),
      throwsStateError,
    );
    expect(saved, 0);
    expect(await store.read('a'), 'old-a');
    expect(await store.read('b'), 'old-b');
    // The settings refused at the end: the keys go back too (a key that was
    // not there before is taken away again).
    final store2 = MemorySecretStore({'a': 'old-a'});
    await expectLater(
      applyTransfer(
        next: AppSettings(theme: 'dark'),
        saveSettings: (_) async => throw const FileSystemException('disk full'),
        store: store2,
        secrets: const {'a': 'new-a', 'c': 'new-c'},
      ),
      throwsA(isA<FileSystemException>()),
    );
    expect(await store2.read('a'), 'old-a');
    expect(await store2.read('c'), isNull);
  });

  test(
    'a backup of the build before (af5b37c, its own file): read with its password, this device keeps its own',
    () async {
      final package = decodeTransfer(File('test/fixtures/af5b37c.ctsbackup').readAsStringSync());
      expect(package.legacy, isNotNull);
      expect(package.locked, isTrue);
      await expectLater(unlockTransfer(package, 'wrong horse'), throwsA(isA<TransferPasswordException>()));
      final opened = await unlockTransfer(package, 'right horse');
      expect(opened.secrets.values, containsAll(['fictional-key-1', 'fictional-key-2']));
      expect(opened.package.settings.translator, 'openrouter');
      final here = AppSettings(modelsDir: '/data/models', useGpu: false)..recentProjects.add('/b.ctsproj');
      final next = settingsWithTransfer(here, opened.package, opened.package.parts, registry);
      expect((next.translator, next.theme), ('openrouter', 'light'));
      expect(next.screenTool.swipeToClose, isTrue);
      expect(next.ownServerNames, {'home': 'Home'});
      expect((next.modelsDir, next.useGpu), ('/data/models', false), reason: 'this device\'s own');
      expect(next.recentProjects, ['/b.ctsproj']);
    },
  );

  test('one part imported changes no other: the screen\'s reading stays with the comics alone', () async {
    final from = AppSettings(translator: 'deepl')
      ..screenDetector = 'other_detector'
      ..screenTextPrep = 'other_prep'
      ..screenReadLevel = ReadLevel.high
      ..screenTool = const ScreenToolSettings(swipeToClose: true);
    final package = decodeTransfer(
      await encodeTransfer(settings: from, parts: {TransferPart.comic, TransferPart.screen}, registry: registry),
    );
    final here = mine();
    final screenOnly = settingsWithTransfer(here, package, {TransferPart.screen}, registry);
    expect(screenOnly.screenTool.swipeToClose, isTrue);
    expect(screenOnly.screenDetector, 'other_detector');
    expect(screenOnly.translator, 'openrouter');
    final comicOnly = settingsWithTransfer(here, package, {TransferPart.comic}, registry);
    expect(comicOnly.translator, 'deepl');
    expect(
      (comicOnly.screenDetector, comicOnly.screenTextPrep, comicOnly.screenReadLevel),
      (here.screenDetector, here.screenTextPrep, here.screenReadLevel),
    );
  });

  test('"to give to someone else": no login, query or fragment in any address', () async {
    final s = mine()
      ..plugins['${AppSettings.ownServerStoragePrefix}home'] = {
        'api_url': 'https://user:pass@home.example.org/v1?token=private&n=184239#frag',
      };
    final text = await encodeTransfer(settings: s, parts: {TransferPart.servers}, registry: registry, share: true);
    expect(text, contains('https://home.example.org/v1'));
    expect(text, isNot(contains('private')));
    expect(text, isNot(contains('pass@')));
    expect(text, isNot(contains('#frag')));
    expect(text, isNot(contains('184239')), reason: 'a number is no less private');
    // Kept as it is otherwise.
    final own = await encodeTransfer(settings: s, parts: {TransferPart.servers}, registry: registry);
    expect(own, contains('token=private'));
  });

  test('putting back fails too: told apart, with what stays changed', () async {
    final store = _BrokenAfterFirst({'a': 'old-a'});
    await expectLater(
      applyTransfer(
        next: AppSettings(),
        saveSettings: (_) async => throw const FileSystemException('disk full'),
        store: store,
        secrets: const {'a': 'new-a'},
      ),
      throwsA(
        isA<TransferRollbackException>()
            .having((e) => e.keys, 'keys', ['a'])
            .having((e) => e.cause, 'cause', isA<FileSystemException>()),
      ),
    );
    expect(await store.read('a'), 'new-a', reason: 'what is left, as told');
  });

  test('not a file of these: refused; a file with parts of builds before reads', () async {
    for (final bad in ['', 'not json', '{"format": "other"}', '{"format": "cts-settings", "version": 1}']) {
      expect(() => decodeTransfer(bad), throwsA(isA<TransferFormatException>()), reason: bad);
    }
    final text = await encodeTransfer(settings: mine(), parts: {TransferPart.comic}, registry: registry);
    final old = (jsonDecode(text) as Map)
      ..['parts'] = ['comic', 'aPartOfOld']
      ..['aPartOfOld'] = {'x': '{}'};
    expect(decodeTransfer(jsonEncode(old)).parts, {TransferPart.comic});
    final keysWithoutBox = (jsonDecode(text) as Map)..['parts'] = ['keys'];
    expect(() => decodeTransfer(jsonEncode(keysWithoutBox)), throwsA(isA<TransferFormatException>()));
  });

  test('the settings templates go when chosen, and come back as templates', () async {
    final manga = SettingsTemplate('Для манги', AppSettings(translator: 'deepl')..sourceLanguage = 'Japanese');
    final game = SettingsTemplate('Для игры', AppSettings(translator: 'openrouter'));
    final without = await encodeTransfer(
      settings: mine(),
      parts: {TransferPart.comic},
      registry: registry,
      templates: [manga, game],
    );
    expect(decodeTransfer(without).templates, isEmpty, reason: 'not chosen');
    final text = await encodeTransfer(
      settings: mine(),
      parts: {TransferPart.templates},
      registry: registry,
      templates: [manga, game],
    );
    final package = decodeTransfer(text);
    expect(package.parts, {TransferPart.templates});
    expect([for (final t in package.templates) t.name], ['Для манги', 'Для игры']);
    expect(package.templates.first.settings.sourceLanguage, 'Japanese');
    expect(package.templates.last.settings.translator, 'openrouter');
    // Saved here as templates of this device.
    for (final t in package.templates) {
      await saveTemplate(dir, t.name, t.settings);
    }
    expect([for (final t in await listTemplates(dir)) t.name], ['Для игры', 'Для манги']);
  });
}

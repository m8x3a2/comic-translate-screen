// Fonts to download (the owner's wish of 2026-12-05): the catalog pinned to
// one commit and checked file by file, the download whole or not at all,
// the gallery with the samples and filters, the names in their own fonts.

import 'dart:async';
import 'dart:io';

import 'package:comic_translate/bootstrap.dart';
import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/render/bundled_fonts.dart';
import 'package:comic_translate/render/font_catalog.dart';
import 'package:comic_translate/services/font_download.dart';
import 'package:comic_translate/state/app_state.dart';
import 'package:comic_translate/ui/common/font_gallery.dart';
import 'package:comic_translate/ui/common/font_picker.dart';
import 'package:comic_translate/ui/common/fonts.dart';
import 'package:comic_translate/ui/settings/settings_screen.dart';
import 'package:crypto/crypto.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'support/fake_plugins.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final l = lookupAppLocalizations(const Locale('ru'));

  group('the catalog', () {
    test('the three large fonts by download; the rest come with the program, each with its licence', () {
      // The owner's choice of 2026-12-05: 37 built in, 3 downloaded.
      expect(fontCatalog.map((f) => f.family).toSet(), {'Merriweather', 'Noto Sans', 'Noto Serif'});
      for (final b in bundledFonts) {
        expect(
          fontCatalog.map((f) => f.family),
          isNot(contains(b.family)),
          reason: '${b.family} comes with the program',
        );
        for (final file in [...b.files, b.licence]) {
          expect(File(p.join('assets', 'fonts', file)).existsSync(), isTrue, reason: file);
        }
        expect(fontKinds[b.family], isNotNull, reason: b.family);
      }
      expect(bundledFonts.length, greaterThanOrEqualTo(53));
      final pubspec = File('pubspec.yaml').readAsStringSync();
      for (final b in bundledFonts) {
        expect(pubspec, contains('family: ${b.family}\n'), reason: '${b.family} declared');
      }
    });

    test('every file pinned: the commit, its size, its sha256, a font file of the OFL folder', () {
      for (final f in fontCatalog) {
        expect(f.sha256, matches(RegExp(r'^[0-9a-f]{64}$')), reason: f.family);
        expect(f.size, greaterThan(10000), reason: f.family);
        expect(f.path, matches(RegExp(r'^ofl/[a-z0-9]+/[^/]+\.ttf$')), reason: f.family);
        final url = f.url.toString();
        expect(url, startsWith('https://raw.githubusercontent.com/google/fonts/$fontCatalogCommit/ofl/'));
        expect(url, isNot(contains('[')), reason: 'the brackets of variable fonts are encoded: $url');
        expect(catalogFontOfFile(f.fileName), same(f));
      }
      expect(
        fontCatalog.firstWhere((f) => f.family == 'Noto Sans').url.toString(),
        endsWith('/ofl/notosans/NotoSans%5Bwdth,wght%5D.ttf'),
      );
    });

    test('each font has its picture', () {
      for (final f in fontCatalog) {
        expect(File(f.preview).existsSync(), isTrue, reason: f.preview);
      }
    });

    test('what a font suits: catalog files, the program\'s and Windows fonts by name, other files are own', () {
      expect(fontKindOf(p.join('fonts', 'Lobster.ttf')), FontKind.handwriting);
      expect(fontKindOf('Impact'), FontKind.shouts);
      expect(fontKindOf('Press Start 2P'), FontKind.tech);
      expect(fontKindOf(p.join('fonts', 'Wild Words.ttf')), FontKind.own);
      for (final b in bundledFonts) {
        expect(fontKinds[b.family], isNotNull, reason: b.family);
      }
    });
  });

  group('the download', () {
    late HttpServer server;
    late Directory dir;
    var body = <int>[];
    var status = 200;

    setUp(() async {
      dir = Directory.systemTemp.createTempSync('cts_font_download_');
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((r) async {
        r.response.statusCode = status;
        r.response.add(body);
        await r.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
      dir.deleteSync(recursive: true);
    });

    CatalogFont font(List<int> bytes) =>
        CatalogFont('Test Font', FontKind.speech, 'ofl/test/Test.ttf', bytes.length, sha256.convert(bytes).toString());
    Uri from() => Uri.parse('http://127.0.0.1:${server.port}/font');

    // The test binding answers every request with HTTP 400: the real client here.
    Future<T> real<T>(Future<T> Function() body) => HttpOverrides.runWithHttpOverrides(body, _RealHttp());

    test('the right file: saved under the family name, nothing else left', () async {
      body = List.generate(30000, (i) => i % 251);
      final seen = <int>[];
      final file = await real(() => downloadCatalogFont(font(body), dir, from: from(), onBytes: seen.add));
      expect(p.basename(file.path), 'Test Font.ttf');
      expect(file.readAsBytesSync(), body);
      expect(seen.last, body.length);
      expect(dir.listSync().map((e) => p.basename(e.path)), ['Test Font.ttf']);
    });

    test('another file (a changed repository, a proxy page): refused, nothing saved', () async {
      final expected = font(List.filled(1000, 7));
      body = List.filled(1000, 8);
      await expectLater(
        real(() => downloadCatalogFont(expected, dir, from: from())),
        throwsA(isA<FontDownloadException>()),
      );
      body = List.filled(400, 7);
      await expectLater(
        real(() => downloadCatalogFont(expected, dir, from: from())),
        throwsA(isA<FontDownloadException>()),
      );
      body = List.filled(5000, 7);
      await expectLater(
        real(() => downloadCatalogFont(expected, dir, from: from())),
        throwsA(isA<FontDownloadException>()),
      );
      expect(dir.listSync(), isEmpty);
    });

    test('an error of the server or a cancel: nothing saved', () async {
      body = List.filled(1000, 7);
      status = 404;
      await expectLater(
        real(() => downloadCatalogFont(font(body), dir, from: from())),
        throwsA(isA<FontDownloadException>()),
      );
      status = 200;
      await expectLater(
        real(() => downloadCatalogFont(font(body), dir, from: from(), stop: () => true)),
        throwsA(isA<FontDownloadException>()),
      );
      expect(dir.listSync(), isEmpty);
    });
  });

  test(
    'a font file Windows keeps (in use) is not deleted: false, the file and the list as they were, logged',
    () async {
      final dir = Directory.systemTemp.createTempSync('cts_font_busy_');
      final services = AppServices.create(
        dataDirOverride: dir.path,
        secretStore: MemorySecretStore(),
        registry: fakeRegistry(),
      );
      final container = ProviderContainer(
        overrides: [
          servicesProvider.overrideWithValue(services),
          initialSettingsProvider.overrideWithValue(fakeSettings()),
        ],
      );
      addTearDown(() async {
        container.dispose();
        await services.dispose();
        dir.deleteSync(recursive: true);
      });
      services.paths.fonts.createSync(recursive: true);
      final font = File(p.join(services.paths.fonts.path, 'Lobster.ttf'))..writeAsBytesSync([0, 1, 0, 0]);
      AddedFonts.deleteFontFile = (f) => throw FileSystemException('busy', f.path, const OSError('in use', 32));
      addTearDown(() => AddedFonts.deleteFontFile = (f) => f.deleteSync());
      final fonts = container.read(addedFontsProvider.notifier);
      expect(fonts.remove(font.path), isFalse);
      expect(font.existsSync(), isTrue);
      expect(container.read(addedFontsProvider), [font.path]);
      expect(services.live.events.map((e) => e.event), contains('font_delete_failed'));
      AddedFonts.deleteFontFile = (f) => f.deleteSync();
      expect(fonts.remove(font.path), isTrue);
      expect(container.read(addedFontsProvider), isEmpty);
    },
  );

  group('on the screen', () {
    late Directory dir;
    late AppServices services;

    setUp(() {
      dir = Directory.systemTemp.createTempSync('cts_font_gallery_');
      services = AppServices.create(
        dataDirOverride: dir.path,
        secretStore: MemorySecretStore(),
        registry: fakeRegistry(),
      );
    });

    tearDown(() async {
      await services.dispose();
      try {
        dir.deleteSync(recursive: true);
      } on FileSystemException {
        // still open; the folder is in temp
      }
    });

    Future<ProviderContainer> pump(
      WidgetTester tester,
      Widget home, {
      Size size = const Size(1200, 900),
      bool busyFonts = false,
    }) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final container = ProviderContainer(
        overrides: [
          servicesProvider.overrideWithValue(services),
          initialSettingsProvider.overrideWithValue(fakeSettings()),
          workerRegistryProvider.overrideWithValue(fakeRegistry),
          // A font file kept by another program: its delete says no (the
          // file and the log: the fonts' own test above).
          if (busyFonts) addedFontsProvider.overrideWith(_BusyFonts.new),
        ],
      );
      addTearDown(container.dispose);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            locale: const Locale('ru'),
            supportedLocales: AppLocalizations.supportedLocales,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: home,
          ),
        ),
      );
      await tester.pump();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await tester.pumpAndSettle();
      return container;
    }

    testWidgets('the gallery: the program\'s fonts with the sample, the catalog\'s with a button; filters; a '
        'tap chooses', (tester) async {
      String? chosen = 'none';
      await pump(
        tester,
        Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async => chosen = await showFontGallery(context, selected: ''),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      // The default font is marked chosen; a catalog font offers its download.
      expect(find.text(l.fontSampleDefault), findsWidgets);
      expect(find.byKey(const ValueKey('font/download/Noto Serif')), findsNothing, reason: 'not scrolled to yet');
      await tester.tap(find.byKey(const ValueKey('font/place/catalog')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('font/card/Pangolin')), findsNothing);
      expect(find.byKey(const ValueKey('font/download/Noto Sans')), findsOneWidget);
      expect(find.byKey(const ValueKey('font/download_all')), findsOneWidget);
      // Speech to download only (the catalog keeps the three large fonts).
      await tester.tap(find.byKey(const ValueKey('font/kind/speech')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('font/card/Noto Sans')), findsOneWidget);
      expect(find.byKey(const ValueKey('font/card/Noto Serif')), findsNothing);
      // The program's own: a tap chooses.
      await tester.tap(find.byKey(const ValueKey('font/place/here')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('font/download_all')), findsNothing);
      // Still under "Speech": a speech font of the program.
      await _tapCard(tester, 'font/card/Balsamiq Sans');
      expect(chosen, 'Balsamiq Sans');
    });

    testWidgets('own words in the sample; a downloaded catalog font is a font of the program', (tester) async {
      // As a download leaves it: the font's file in the fonts folder.
      services.paths.fonts.createSync(recursive: true);
      final lobster = File(p.join(services.paths.fonts.path, 'Noto Serif.ttf'))
        ..writeAsBytesSync(File(p.join('assets', 'fonts', 'Caveat-Regular.ttf')).readAsBytesSync());
      String? chosen;
      await pump(
        tester,
        Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () async => chosen = await showFontGallery(context, selected: ''),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('font/sample_text')), 'БАБАХ!');
      await tester.tap(find.byKey(const ValueKey('font/kind/captions')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('font/download/Noto Serif')), findsNothing);
      expect(find.text('БАБАХ!'), findsWidgets);
      await _tapCard(tester, 'font/card/Noto Serif');
      expect(chosen, lobster.path);
    });

    testWidgets('Settings → Text: the names in their own fonts, the sample as the text settings draw it, "All '
        'fonts…" chooses', (tester) async {
      final container = await pump(tester, const SettingsScreen(initial: SettingsSection.text));
      expect(find.byKey(const ValueKey('font/sample')), findsOneWidget);
      // Upper case of the text settings reaches the sample.
      unawaited(
        container.read(settingsProvider.notifier).change((s) => s.render = s.render.copyWith(textCase: TextCase.upper)),
      );
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('font/sample')),
          matching: find.text(l.fontSampleDefault.toUpperCase()),
        ),
        findsWidgets,
      );
      // The list draws each name in its font.
      await tester.tap(find.byKey(const ValueKey('font/dropdown/')));
      await tester.pumpAndSettle();
      final caveat = tester.widget<Text>(find.text('Caveat').last);
      expect(caveat.style?.fontFamily, 'Caveat');
      await tester.tap(find.text('Caveat').last);
      await tester.pumpAndSettle();
      expect(container.read(settingsProvider).render.fontFamily, 'Caveat');
      // The gallery chooses too.
      await tester.tap(find.byKey(const ValueKey('font/all')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('font/place/here')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('font/card/Neucha')));
      await tester.pumpAndSettle();
      expect(container.read(settingsProvider).render.fontFamily, 'Neucha');
      expect(tester.takeException(), isNull);
    });

    testWidgets('the sample\'s outline stays on its letters, aligned right too (Codex, c85a87e)', (tester) async {
      await pump(
        tester,
        const Scaffold(
          body: SizedBox(
            width: 600,
            child: FontSampleView(
              render: RenderSettings(outline: true, outlineWidth: 2, alignment: TextAlignment.right),
            ),
          ),
        ),
      );
      final texts = find.descendant(of: find.byKey(const ValueKey('font/sample')), matching: find.byType(Text));
      expect(texts, findsNWidgets(2), reason: 'outline and fill');
      final outline = tester.renderObject<RenderParagraph>(texts.first);
      final fill = tester.renderObject<RenderParagraph>(texts.last);
      expect(outline.size, fill.size);
      expect(outline.localToGlobal(Offset.zero), fill.localToGlobal(Offset.zero));
    });

    testWidgets('a star makes a favourite: its filter, first in the font list; a downloaded font is deleted by its '
        'card (the owner\'s wish of 2026-12-05)', (tester) async {
      services.paths.fonts.createSync(recursive: true);
      final lobster = File(p.join(services.paths.fonts.path, 'Noto Serif.ttf'))
        ..writeAsBytesSync(File(p.join('assets', 'fonts', 'Caveat-Regular.ttf')).readAsBytesSync());
      final container = await pump(tester, const SettingsScreen(initial: SettingsSection.text));
      unawaited(
        container.read(settingsProvider.notifier).change((s) => s.render = s.render.copyWith(fontFamily: lobster.path)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('font/all')));
      await tester.pumpAndSettle();
      // Starred: Neucha and the downloaded Noto Serif.
      await tester.tap(find.byKey(const ValueKey('font/place/here')));
      await tester.pumpAndSettle();
      // The grid builds its cards lazily (a card far down is not built yet,
      // as on Windows: Codex's review of 60b1113): scrolled to.
      final scroll = find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first;
      for (final name in ['Neucha', 'Noto Serif']) {
        await tester.scrollUntilVisible(find.byKey(ValueKey('font/star/$name')), 200, scrollable: scroll);
        await tester.tap(find.byKey(ValueKey('font/star/$name')));
        await tester.pumpAndSettle();
      }
      expect(container.read(settingsProvider).fontFavorites, ['Neucha', lobster.path]);
      // Back to the top, where the filters are.
      await tester.drag(find.byType(CustomScrollView), const Offset(0, 5000));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('font/place/favorites')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('font/card/Neucha')), findsOneWidget);
      expect(find.byKey(const ValueKey('font/card/Caveat')), findsNothing);
      expect(find.byKey(const ValueKey('font/delete/Neucha')), findsNothing, reason: 'a font of the program stays');
      // The cards read the font file: in a widget test real reading stops
      // midway (the file stays open, which Windows refuses to delete) until
      // the test lets it run; the program reads it to the end at once.
      await _letFontsLoad(tester);
      // Deleted: the file goes, the star too, and the text's font is the default again.
      await tester.tap(find.byKey(const ValueKey('font/delete/Noto Serif')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('font/delete_yes')));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pumpAndSettle();
      expect(lobster.existsSync(), isFalse);
      expect(container.read(settingsProvider).fontFavorites, ['Neucha']);
      expect(container.read(settingsProvider).render.fontFamily, '');
      await tester.tap(find.byKey(const ValueKey('font/gallery_close')));
      await tester.pumpAndSettle();
      // The font list: the favourite first, with its star.
      await tester.tap(find.byKey(const ValueKey('font/dropdown/')));
      await tester.pumpAndSettle();
      final names = [for (final e in find.byType(FontName).evaluate()) (e.widget as FontName).setting];
      expect(names.where((n) => n.isNotEmpty).toSet().first, 'Neucha');
      expect(tester.widgetList<FontName>(find.byType(FontName)).where((f) => f.starred).map((f) => f.setting).toSet(), {
        'Neucha',
      });
    });

    testWidgets('a font file in use is not deleted: told, the settings as they were (Codex, 60b1113)', (tester) async {
      services.paths.fonts.createSync(recursive: true);
      final lobster = File(p.join(services.paths.fonts.path, 'Wild Words.ttf'))
        ..writeAsBytesSync(File(p.join('assets', 'fonts', 'Caveat-Regular.ttf')).readAsBytesSync());
      // Windows keeps a file being read (errno 32): the fonts' delete says
      // no (its own test below: the file and the log).
      final container = await pump(
        busyFonts: true,
        tester,
        Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => unawaited(showFontGallery(context, selected: lobster.path)),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      unawaited(
        container.read(settingsProvider.notifier).change((s) {
          s.render = s.render.copyWith(fontFamily: lobster.path);
          s.starFont(lobster.path, true);
        }),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('font/place/favorites')));
      await tester.pumpAndSettle();
      await _letFontsLoad(tester);
      await tester.tap(find.byKey(const ValueKey('font/delete/Wild Words')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('font/delete_yes')));
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.textContaining('Wild Words не удалён'), findsOneWidget);
      expect(lobster.existsSync(), isTrue);
      expect(find.byKey(const ValueKey('font/card/Wild Words')), findsOneWidget, reason: 'to try again');
      expect(container.read(settingsProvider).fontFavorites, [lobster.path]);
      expect(container.read(settingsProvider).render.fontFamily, lobster.path);
    });

    testWidgets('the gallery on a narrow phone fits', (tester) async {
      await pump(
        tester,
        Builder(
          builder: (context) => Center(
            child: TextButton(
              onPressed: () => unawaited(showFontGallery(context, selected: '')),
              child: const Text('open'),
            ),
          ),
        ),
        size: const Size(320, 640),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('font/gallery_close')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'nothing overflows');
    });
  });
}

class _RealHttp extends HttpOverrides {}

/// The fonts whose delete Windows refuses (a file in use).

/// A card of the gallery's lazily built grid, scrolled to first.
Future<void> _tapCard(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  if (target.evaluate().isEmpty) {
    final grid = find.descendant(of: find.byType(CustomScrollView), matching: find.byType(Scrollable)).first;
    await tester.scrollUntilVisible(target, 200, scrollable: grid);
  }
  await tester.tap(find.byKey(ValueKey(key)));
  await tester.pumpAndSettle();
}

/// The gallery's cards read their font files for real; a widget test's
/// clock stops such reading midway (the test then waits for it at its end,
/// and Windows sees the file open). Let it run to the end, as the program
/// does at once.
Future<void> _letFontsLoad(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }
}

class _BusyFonts extends AddedFonts {
  @override
  bool remove(String path) => false;
}

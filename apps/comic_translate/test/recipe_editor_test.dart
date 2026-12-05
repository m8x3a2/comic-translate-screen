// The recipe editor of "Chat sites": what the fields make is checked before
// it is saved; a wrong address or steps that are not a list are told and
// keep "Save" off, never a silent old address or a throw.

import 'dart:convert';
import 'dart:io';

import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/ui/settings/web_chats_section.dart';
import 'package:comic_translate/web_chat/recipe_library.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late RecipeLibrary library;

  setUp(() {
    root = Directory.systemTemp.createTempSync('cts_editor');
    library = RecipeLibrary(Directory(p.join(root.path, 'library')));
  });
  tearDown(() => root.deleteSync(recursive: true));

  Future<LibraryRecipe> open(WidgetTester tester, Map<String, Object?> recipe) async {
    final entry = library.add(jsonEncode(recipe), name: 'Мой чат');
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => editRecipe(context, library, entry: entry),
              child: const Text('edit'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('edit'));
    await tester.pumpAndSettle();
    return entry;
  }

  FilledButton save(WidgetTester tester) => tester.widget<FilledButton>(find.byType(FilledButton));

  testWidgets('Codex: an http address is told and keeps "Save" off; the https one saves', (tester) async {
    final entry = await open(tester, starterRecipe('Мой чат', Uri.parse('https://chat.example.com/')));
    final l = await AppLocalizations.delegate.load(const Locale('ru'));
    expect(save(tester).onPressed, isNotNull);
    final address = find.byType(TextField).at(1);
    await tester.enterText(address, 'http://chat.example.com/');
    await tester.pump();
    expect(save(tester).onPressed, isNull);
    expect(find.textContaining(l.webChatsAddressBad), findsOneWidget);
    await tester.enterText(address, 'https://chat.example.com/new');
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(library.byId(entry.id)!.recipe.start, Uri.parse('https://chat.example.com/new'));
  });

  testWidgets('Codex: a recipe of this computer (http://localhost) saves; a plain http:// address does not', (
    tester,
  ) async {
    final entry = await open(tester, starterRecipe('Мой чат', Uri.parse('http://localhost:3000/chat')));
    await tester.enterText(find.byType(TextField).first, 'Локальный чат');
    await tester.pump();
    expect(save(tester).onPressed, isNotNull);
    await tester.enterText(find.byType(TextField).at(1), 'http://chat.example.com/');
    await tester.pump();
    expect(save(tester).onPressed, isNull);
    await tester.enterText(find.byType(TextField).at(1), 'http://localhost:3000/chat');
    await tester.pump();
    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(library.byId(entry.id)!.name, 'Локальный чат');
  });

  testWidgets('Codex: steps that are not a list with "Accepts pictures" on: told, no throw', (tester) async {
    await open(tester, {...starterRecipe('Мой чат', Uri.parse('https://chat.example.com/')), 'images': false});
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    final json = find.byType(TextField).at(2);
    final text = (jsonDecode(tester.widget<TextField>(json).controller!.text) as Map).cast<String, Object?>();
    await tester.enterText(json, jsonEncode({...text, 'steps': 'mistyped'}));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(save(tester).onPressed, isNull);
  });
}

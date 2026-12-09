// Android saves a project into the projects folder or a folder of it (the
// owner's wish of 2026-12-09: projects sorted into folders).

import 'dart:io';

import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/ui/projects/save_project_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('cts_save_project_test_'));
  tearDown(() => dir.deleteSync(recursive: true));

  testWidgets('a name, a folder made on the way; a taken name gets a number', (tester) async {
    Directory(p.join(dir.path, 'Manga')).createSync();
    File(p.join(dir.path, 'Manga', 'Witch.ctsproj')).writeAsStringSync('');
    String? chosen;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => chosen = await askProjectPath(context, projectsDir: dir.path, suggested: 'Witch'),
            child: const Text('save'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('save'));
    await tester.pumpAndSettle();

    // Into "Manga": the name is taken there.
    await tester.tap(find.byKey(const ValueKey('save-project-folder')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Проекты / Manga').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-project-ok')));
    await tester.pumpAndSettle();
    expect(chosen, p.join(dir.path, 'Manga', 'Witch (2).ctsproj'));

    // A new folder inside "Manga", chosen at once.
    await tester.tap(find.text('save'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-project-folder')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Проекты / Manga').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('save-project-new-folder')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('project-name-field')), 'Witches');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('project-name-ok')));
    // The folder is made once the name's dialog has closed.
    for (var i = 0; i < 5; i++) {
      await tester.pumpAndSettle();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    }
    await tester.pumpAndSettle();
    expect(find.text('Проекты / Manga / Witches'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('save-project-name')), 'Chapter 1');
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('save-project-ok')));
    await tester.pumpAndSettle();
    expect(chosen, p.join(dir.path, 'Manga', 'Witches', 'Chapter 1.ctsproj'));
  });
}

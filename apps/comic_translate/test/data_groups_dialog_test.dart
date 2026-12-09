// The window where the user picks a folder and the groups kept there.

import 'dart:io';

import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/services/data_folder.dart';
import 'package:comic_translate/ui/settings/data_groups_dialog.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory tmp;
  setUp(() => tmp = Directory.systemTemp.createTempSync('cts_data_groups_test_'));
  tearDown(() {
    debugPickDataFolder = null;
    tmp.deleteSync(recursive: true);
  });

  testWidgets('a folder picked, the projects ticked at first, the history added: the plan', (tester) async {
    final standard = p.join(tmp.path, 'standard');
    final mine = p.join(tmp.path, 'mine');
    await tester.runAsync(() async {
      File(p.join(standard, 'projects', 'a.ctsproj'))
        ..createSync(recursive: true)
        ..writeAsStringSync('project');
      File(p.join(standard, 'translator_history.json')).writeAsStringSync('[]');
      Directory(mine).createSync();
    });
    debugPickDataFolder = () async => mine;
    final paths = AppPaths(standard, standard: standard);
    DataMovePlan? plan;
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
            onPressed: () async => plan = await showDataGroupsDialog(context, paths: paths),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // No folder yet: nothing to do.
    expect(find.text('Сначала выберите папку'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byKey(const ValueKey('data-folder-confirm'))).onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('data-groups-pick')));
    await tester.pumpAndSettle();
    expect(find.text(mine), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('data-group-history')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('data-group-history')));
    // The sizes are read in another isolate.
    for (var i = 0; i < 20 && find.textContaining('…').evaluate().isNotEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
      await tester.pumpAndSettle();
    }
    expect(find.textContaining('Будет скопировано: 9 B'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('data-groups-total')));
    await tester.tap(find.byKey(const ValueKey('data-folder-confirm')));
    await tester.pumpAndSettle();
    expect(plan!.place, p.normalize(mine));
    expect(plan!.groups, {DataGroup.projects, DataGroup.history});
    expect([for (final m in plan!.moves) m.group], [DataGroup.projects, DataGroup.history]);
  });
}

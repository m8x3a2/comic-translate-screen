import 'dart:convert';
import 'dart:io';

import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/ui/common/help_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// UI names the exchange help must call by their current wording, so the
/// help follows when a button is renamed.
const _exchangeNames = [
  'chatMenuBoth',
  'chatMenuRecognize',
  'chatMenuTranslate',
  'chatMenuFolder',
  'glossaryMenu',
  'textExportMenu',
  'chatModeBoth',
  'chatModeRecognize',
  'chatModeTranslate',
  'chatCopyPictures',
  'chatCopyPrompt',
  'chatCopyText',
  'chatCopyOne',
  'chatGalleryOpen',
  'chatSheets',
  'chatSheetSize',
  'chatGroups',
  'chatSheetPerPage',
  'chatContextImage',
  'chatShowPrompt',
  'chatPromptTemplate',
  'chatPaste',
  'chatFromFiles',
  'chatOpenTxt',
  'chatOpenFolder',
  'chatApply',
  'chatApplyContinue',
  'chatAskAgain',
  'chatResendMissing',
  'chatResendAgain',
  'chatRoundBack',
  'chatNewTermsAdd',
  'chatStylesOwn',
  'chatSharedTexts',
  'chatAnswerFromClipboard',
  'chatPlaceholder',
  'chatSeparator',
  'chatTogether',
  'chatApart',
  'chatTextFiles',
  'chatPromptsTitle',
  'chatPromptDefault',
  'styleNone',
  'styleLiteral',
  'styleLively',
  'styleSoften',
  'styleKeepSwearing',
  'styleHonorifics',
];

/// The names the help on work and safety must call by their current wording.
const _workNames = [
  'projectAutosave',
  'recoveryEvery',
  'recoveryTitle',
  'incognitoOn',
  'incognitoOff',
  'incognitoCrashRestore',
  'incognitoCrashRemove',
  'memoryButton',
  'memoryUnload',
  'workTitle',
  'phoneMore',
  'immersive',
  'orientation',
];

/// The names the screen's help must call by their current wording.
const _screenNames = [
  'screenModeImage',
  'screenModeOcr',
  'screenOnlyTranslation',
  'screenWholeFrame',
  'screenOneRequest',
  'screenDisplayOver',
  'screenDisplayWindow',
  'screenFrameButtons',
  'screenHighlight',
  'screenViewSimple',
  'screenViewFull',
  'screenDetails',
  'screenAgain',
  'screenWatch',
  'historyOpen',
];

/// A UI string without its placeholders: "Copy the pictures ({count})" is
/// "Copy the pictures".
String _bare(String s) => s.replaceAll(RegExp(r'\s*\(\{\w+\}\)'), '').replaceAll(RegExp(r'\{\w+\}'), '').trim();

void main() {
  for (final language in helpLanguages) {
    test('the exchange help in "$language" names the buttons as the app does', () {
      // Lines of the page are broken anywhere.
      final help = File(helpAsset(HelpTopic.exchange, language)).readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');
      final arb = jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync()) as Map<String, dynamic>;
      final missing = [
        for (final key in _exchangeNames)
          if (!help.contains(_bare(arb[key] as String))) '$key: ${_bare(arb[key] as String)}',
      ];
      expect(missing, isEmpty);
    });
  }

  for (final language in helpLanguages) {
    test('the screen help in "$language" names the switches as the app does', () {
      final help = File(helpAsset(HelpTopic.screen, language)).readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');
      final arb = jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync()) as Map<String, dynamic>;
      final missing = [
        for (final key in _screenNames)
          if (!help.toLowerCase().contains(_bare(arb[key] as String).toLowerCase()))
            '$key: ${_bare(arb[key] as String)}',
      ];
      expect(missing, isEmpty);
    });
  }

  for (final language in helpLanguages) {
    test('the work help in "$language" names the switches and buttons as the app does', () {
      final help = File(helpAsset(HelpTopic.work, language)).readAsStringSync().replaceAll(RegExp(r'\s+'), ' ');
      final arb = jsonDecode(File('lib/l10n/app_$language.arb').readAsStringSync()) as Map<String, dynamic>;
      final missing = [
        for (final key in _workNames)
          if (!help.toLowerCase().contains(_bare(arb[key] as String).toLowerCase()))
            '$key: ${_bare(arb[key] as String)}',
      ];
      expect(missing, isEmpty);
      expect(
        helpSections(File(helpAsset(HelpTopic.work, language)).readAsStringSync()).length,
        helpSections(File(helpAsset(HelpTopic.work, 'en')).readAsStringSync()).length,
      );
    });
  }

  test('the help pages of every language have the same sections', () {
    final counts = {
      for (final language in helpLanguages)
        language: helpSections(File(helpAsset(HelpTopic.exchange, language)).readAsStringSync()).length,
    };
    expect(counts.values.toSet(), hasLength(1), reason: '$counts');
    expect(counts.values.first, greaterThan(10));
    final screen = {
      for (final language in helpLanguages)
        language: helpSections(File(helpAsset(HelpTopic.screen, language)).readAsStringSync()).length,
    };
    expect(screen.values.toSet(), hasLength(1), reason: '$screen');
  });

  test('a help page is cut at its second-level headings', () {
    final sections = helpSections('# Title\n\nIntro.\n\n## One\n\nText.\n### Inner\nMore.\n## Two\nEnd.\n');
    expect([for (final s in sections) s.title], ['', 'One', 'Two']);
    expect(sections[1].text, '## One\n\nText.\n### Inner\nMore.');
  });

  test('other languages get the English help', () {
    expect(helpAsset(HelpTopic.exchange, 'ja'), 'assets/help/exchange.en.md');
    expect(helpAsset(HelpTopic.exchange, 'ru'), 'assets/help/exchange.ru.md');
  });

  testWidgets('the help window shows the page with its contents', (tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) =>
                TextButton(onPressed: () => showHelp(context, HelpTopic.exchange), child: const Text('open')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Справка'), findsOneWidget);
    // In the contents on the side and as a heading of the page.
    expect(find.text('«Открыть прошлую выгрузку…»', findRichText: true), findsWidgets);
    expect(find.text('Открыть в другой программе'), findsOneWidget);

    // The last part, far below: the contents scroll to it.
    final heading = find.descendant(of: find.byType(MarkdownBody), matching: find.text('Советы', findRichText: true));
    expect(tester.getTopLeft(heading).dy, greaterThan(1000));
    // The contents are long too: their last line may be below the window.
    await tester.ensureVisible(find.widgetWithText(ListTile, 'Советы'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'Советы'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(heading).dy, lessThan(500));
  });

  // The owner, 2026-12-09: on a phone held upright "Save as" ran off the
  // window's right edge.
  testWidgets('a phone held upright: the buttons of the help stay inside the window', (tester) async {
    tester.view.physicalSize = const Size(384, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          locale: const Locale('ru'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Builder(
            builder: (context) =>
                TextButton(onPressed: () => showHelp(context, HelpTopic.exchange), child: const Text('open')),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    // The buttons are laid out while the page is still being read.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Открыть в другой программе'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final dialog = tester.getRect(find.byType(Dialog));
    for (final label in ['Открыть в другой программе', 'Сохранить как…']) {
      final button = find.text(label);
      if (button.evaluate().isEmpty) continue;
      expect(tester.getRect(button).right, lessThanOrEqualTo(dialog.right), reason: label);
    }
  });
}

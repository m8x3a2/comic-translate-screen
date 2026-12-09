// "Chats" of the exchange window (the owner's "chat profiles", 2026-12-09):
// the user adds, changes and deletes them; the ready ones come back.

import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/ui/shell_full/chat_profiles_dialog.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a chat added, one changed, one deleted; the ready ones come back', (tester) async {
    tester.view
      ..physicalSize = const Size(1200, 1600)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    List<ChatProfile>? result;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async => result = await showChatProfilesDialog(context, result ?? defaultChatProfiles),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    // Claude takes 5 now; Gemini goes; a chat of one's own comes.
    await tester.enterText(find.byKey(const ValueKey('chat-profile-pictures-1')), '5');
    await tester.tap(find.byKey(const ValueKey('chat-profile-delete-2')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('chat-profile-add')));
    await tester.pump();
    await tester.enterText(find.byKey(const ValueKey('chat-profile-name-3')), 'Мой чат');
    await tester.enterText(find.byKey(const ValueKey('chat-profile-pictures-3')), '3');
    await tester.tap(find.byKey(const ValueKey('chat-profiles-save')));
    await tester.pumpAndSettle();
    expect(result, const [
      ChatProfile('ChatGPT', pictures: 10, zip: true),
      ChatProfile('Claude', pictures: 5),
      ChatProfile('DeepSeek', pictures: 50),
      ChatProfile('Мой чат', pictures: 3),
    ]);

    // "Bring back the ready ones": the deleted one is back, one's own stays.
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('chat-profile-delete-2')));
    await tester.pump();
    await tester.tap(find.text('Вернуть готовые'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('chat-profiles-save')));
    await tester.pumpAndSettle();
    expect([for (final c in result!) c.name], ['ChatGPT', 'Claude', 'Мой чат', 'Gemini', 'DeepSeek']);
  });
}

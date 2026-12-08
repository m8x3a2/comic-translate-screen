// The owner, 2026-12-08: the key's details over the whole screen, all of
// them, to copy; the key itself never shown.

import 'package:comic_translate/l10n/app_localizations.dart';
import 'package:comic_translate/ui/settings/usage_section.dart';
import 'package:ct_providers/ct_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the whole reply about a key: indented, the key masked', () {
    const key = 'sk-test-0123456789abcdef';
    final raw = keyStatusRaw({
      'is_available': true,
      'echo': 'key $key',
      'balance_infos': [
        {'currency': 'CNY', 'total_balance': '99.79'},
      ],
    }, key);
    expect(raw, contains('"total_balance": "99.79"'));
    expect(raw, isNot(contains(key)));
    expect(deepSeekKeyStatus({'is_available': true}).withRaw(raw).raw, raw);
    expect(deepSeekKeyStatus({'is_available': true}).withRaw(raw).fields, {'Can be used': 'yes', 'Balance': '0'});
  });

  testWidgets('over the whole screen: every line, the server’s reply, all copied', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ru'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showKeyStatusFull(
                context,
                host: 'api.deepseek.com',
                lines: const ['Can be used · yes', 'Balance · 99.79 CNY'],
                raw: '{\n  "is_available": true\n}',
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Сведения о ключе · api.deepseek.com'), findsOneWidget);
    expect(find.text('Balance · 99.79 CNY'), findsOneWidget);
    expect(find.text('Ответ сервера целиком (ключ скрыт)'), findsOneWidget);
    expect(find.textContaining('"is_available": true'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('key-status-copy')));
    await tester.pumpAndSettle();
    expect(copied, contains('Balance · 99.79 CNY'));
    expect(copied, contains('"is_available": true'));
    expect(find.text('Сведения о ключе скопированы (без ключа).'), findsWidgets);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(find.text('open'), findsOneWidget);
  });
}

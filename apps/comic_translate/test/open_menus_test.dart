import 'package:comic_translate/ui/common/open_menus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Back closes an open menu, not the program', (tester) async {
    late BuildContext root;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            root = c;
            return Scaffold(
              body: MenuAnchor(
                menuChildren: [
                  SubmenuButton(
                    menuChildren: [MenuItemButton(onPressed: () {}, child: const Text('Deep'))],
                    child: const Text('Sub'),
                  ),
                ],
                builder: (c, controller, _) => TextButton(onPressed: controller.open, child: const Text('Open')),
              ),
            );
          },
        ),
      ),
    );
    expect(closeOpenMenus(root), isFalse, reason: 'nothing open');
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sub'));
    await tester.pumpAndSettle();
    expect(find.text('Deep'), findsOneWidget);
    expect(closeOpenMenus(root), isTrue);
    await tester.pumpAndSettle();
    expect(find.text('Sub'), findsNothing);
  });
}

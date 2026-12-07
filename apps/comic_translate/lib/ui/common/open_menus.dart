/// The system's Back closes an open menu first (the owner's wish of
/// 2026-12-06): Flutter's menus ([MenuAnchor]) are no routes, so Back went
/// past them and closed the program.
library;

import 'package:flutter/widgets.dart';

/// Closes the menus open under [context]; whether there was one.
bool closeOpenMenus(BuildContext context) {
  var closed = false;
  void visit(Element e) {
    if (e.widget is RawMenuAnchor) {
      // The anchor's controller is found from below it.
      Element? child;
      e.visitChildElements((c) => child ??= c);
      final controller = child == null ? null : MenuController.maybeOf(child!);
      if (controller != null && controller.isOpen) {
        controller.close();
        closed = true;
        return;
      }
    }
    e.visitChildElements(visit);
  }

  context.visitChildElements(visit);
  return closed;
}

/// Why nothing is shown over a frame, and errors in a few words.
library;

import '../l10n/app_localizations.dart';
import 'screen_session.dart';

/// Why nothing is shown over a frame, in words (over the frame).
String emptyReasonText(AppLocalizations l, EmptyReason reason) => switch (reason) {
  EmptyReason.blank => l.screenEmptyBlank,
  EmptyReason.noText => l.screenEmptyNoText,
  EmptyReason.unreadable => l.screenEmptyUnreadable,
  EmptyReason.modelNoText => l.screenEmptyModelNoText,
  EmptyReason.modelNoTranslation => l.screenEmptyModelNoTranslation,
  EmptyReason.untranslated => l.screenEmptyUntranslated,
  EmptyReason.sameText => l.screenEmptySameText,
};

/// The same, short (the menu's line; "Details" tells the rest).
String emptyReasonShort(AppLocalizations l, EmptyReason reason) => switch (reason) {
  EmptyReason.blank => l.screenEmptyShortBlank,
  EmptyReason.noText => l.screenEmptyShortNoText,
  EmptyReason.unreadable => l.screenEmptyShortUnreadable,
  EmptyReason.modelNoText => l.screenEmptyShortModelNoText,
  EmptyReason.modelNoTranslation => l.screenEmptyShortModelNoTranslation,
  EmptyReason.untranslated => l.screenEmptyShortUntranslated,
  EmptyReason.sameText => l.screenEmptyShortSameText,
};

/// The first sentence of [error] without the names of exceptions
/// (`TranslationException: …`), at most about two lines.
String shortError(String error) {
  var e = error.trim().replaceFirst(RegExp(r'^[A-Za-z]+(Exception|Error)(\([^)]*\))?:\s*'), '');
  final nl = e.indexOf('\n');
  if (nl > 0) e = e.substring(0, nl);
  return e.length > 120 ? '${e.substring(0, 119)}…' : e;
}

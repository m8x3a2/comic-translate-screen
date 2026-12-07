/// The program's strings as shown: a built-in language, or one of the
/// user's own over its base; on a phone in the phone's wording
/// (`state/ui_strings.dart`).
library;

import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../l10n/app_localizations.dart';
import '../l10n/app_localizations_mapped.dart';
import '../state/app_state.dart';
import '../state/ui_strings.dart';
import 'common/phone_layout.dart';

/// The base language ('en' or 'ru') and the strings shown over it.
class AppStrings {
  const AppStrings(this.base, this.overrides);

  final String base;
  final Map<String, String> overrides;
}

final appStringsProvider = FutureProvider<AppStrings>((ref) async {
  final setting = ref.watch(settingsProvider.select((s) => s.uiLanguage));
  final own = ownLanguageCode(setting);
  if (own != null) {
    final dir = ref.read(servicesProvider).paths.languages;
    final file = File(p.join(dir.path, '$own.json'));
    final language = ownLanguagesIn(dir).where((l) => p.equals(p.join(dir.path, '${l.code}.json'), file.path));
    if (language.isNotEmpty) return AppStrings(language.first.base, language.first.strings);
    return const AppStrings('en', {});
  }
  final base = builtInLanguages.contains(setting) ? setting : 'en';
  // A phone: "tap" and "device", no keyboard hints.
  if (!touchFirst) return AppStrings(base, const {});
  try {
    return AppStrings(base, touchWording(await builtInStrings(base), base));
  } on Object catch (e) {
    debugPrint('touch wording: $e');
    return AppStrings(base, const {});
  }
});

/// The program's strings over [overrides] (none: the built-in language).
class AppStringsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const AppStringsDelegate(this.overrides);

  final Map<String, String> overrides;

  @override
  bool isSupported(Locale locale) => AppLocalizations.delegate.isSupported(locale);

  @override
  Future<AppLocalizations> load(Locale locale) {
    final base = lookupAppLocalizations(locale);
    return SynchronousFuture(overrides.isEmpty ? base : MappedLocalizations(base, overrides));
  }

  @override
  bool shouldReload(AppStringsDelegate old) => !identical(old.overrides, overrides);
}

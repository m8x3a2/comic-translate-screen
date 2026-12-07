/// Which settings a part of the settings window shows and changes: the
/// program's (everywhere by default), or others laid over them under a
/// [SettingsTarget] — the Screen Translator's own recognition and
/// translator shown with the very tabs of the comics (the owner's wish of
/// 2026-12-05: "the same as in Comic Translator").
///
/// Widgets of those tabs read and change the settings through
/// [watchAppSettings], [selectAppSettings], [readAppSettings] and
/// [settingsChanger] instead of `settingsProvider` itself.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';

/// The settings shown below it and where their changes go.
class SettingsTarget extends InheritedWidget {
  const SettingsTarget({super.key, required this.settings, required this.change, required super.child});

  final AppSettings settings;
  final Future<void> Function(void Function(AppSettings s) change) change;

  @override
  bool updateShouldNotify(SettingsTarget old) => !identical(old.settings, settings);
}

/// Changes the settings a widget shows ([SettingsChanger.change], as
/// `settingsProvider.notifier`).
class SettingsChanger {
  const SettingsChanger(this._change);

  final Future<void> Function(void Function(AppSettings s) change) _change;

  Future<void> change(void Function(AppSettings s) change) => _change(change);
}

SettingsTarget? _target(WidgetRef ref, {required bool listen}) {
  if (ref is! BuildContext) return null;
  final context = ref as BuildContext;
  if (!context.mounted) return null;
  return listen
      ? context.dependOnInheritedWidgetOfExactType<SettingsTarget>()
      : context.getInheritedWidgetOfExactType<SettingsTarget>();
}

/// `ref.watch(settingsProvider)` of the settings shown here.
AppSettings watchAppSettings(WidgetRef ref) => _target(ref, listen: true)?.settings ?? ref.watch(settingsProvider);

/// `ref.read(settingsProvider)` of the settings shown here.
AppSettings readAppSettings(WidgetRef ref) => _target(ref, listen: false)?.settings ?? ref.read(settingsProvider);

/// `ref.watch(settingsProvider.select(of))` of the settings shown here.
T Function<T>(T Function(AppSettings s) of) selectAppSettings(WidgetRef ref) => <T>(T Function(AppSettings s) of) {
  final target = _target(ref, listen: true);
  return target == null ? ref.watch(settingsProvider.select(of)) : of(target.settings);
};

/// `ref.read(settingsProvider.notifier)` of the settings shown here.
SettingsChanger settingsChanger(WidgetRef ref) {
  final target = _target(ref, listen: false);
  return SettingsChanger(target?.change ?? ref.read(settingsProvider.notifier).change);
}

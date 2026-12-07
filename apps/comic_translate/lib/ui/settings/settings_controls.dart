/// The building blocks every section of the settings is made of: a
/// group, a switch, a dropdown, a number, a slider, the choice of a plugin,
/// and the one way a change is saved.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/app_state.dart';
import '../common/info_hint.dart';
import '../common/labels.dart';
import '../common/plugin_form.dart';
import '../common/phone_layout.dart';
import '../common/plugin_strings.dart';
import 'settings_section.dart';
import '../common/settings_target.dart';

void changeSettings(WidgetRef ref, void Function(AppSettings s) change) => settingsChanger(ref).change(change);

/// Goes to a setting of another section (opens it, scrolls to the setting
/// called [label] and lights it for a moment).
class SettingsJump extends InheritedWidget {
  const SettingsJump({super.key, required this.go, required super.child});

  final void Function(SettingsSection section, String label) go;

  static void to(BuildContext context, SettingsSection section, String label) =>
      context.getInheritedWidgetOfExactType<SettingsJump>()?.go(section, label);

  @override
  bool updateShouldNotify(SettingsJump oldWidget) => false;
}

class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, this.title, required this.children});

  final String? title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title != null) ...[Text(title!, style: Theme.of(context).textTheme.titleMedium), const SizedBox(height: 8)],
        ...children,
      ],
    ),
  );
}

class SettingsDropdown<T> extends StatelessWidget {
  const SettingsDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.help,
    this.info,
  });

  final String label;
  final String? help;
  final String? info;
  final T value;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 12), child: withInfo(_field(), info));

  Widget _field() => DropdownButtonFormField<T>(
    initialValue: options.containsKey(value) ? value : null,
    isExpanded: true,
    decoration: InputDecoration(labelText: label, helperText: help, helperMaxLines: 3),
    items: [
      for (final e in options.entries)
        DropdownMenuItem(
          value: e.key,
          child: Text(e.value, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (v) {
      if (v != null) onChanged(v);
    },
  );
}

Widget settingsSwitch(String title, bool value, ValueChanged<bool> onChanged, {String? help, String? info}) =>
    SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: titleWithInfo(title, info),
      subtitle: help == null ? null : Text(help),
      value: value,
      onChanged: onChanged,
    );

Widget settingsNumber(String key, String label, num value, ValueChanged<num> onChanged, {String? info}) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: withInfo(
    DebouncedTextField(
      key: ValueKey(key),
      value: '$value',
      label: label,
      numeric: true,
      onChanged: (v) {
        final n = num.tryParse(v.replaceAll(',', '.'));
        if (n != null) onChanged(n);
      },
    ),
    info,
  ),
);

/// A slider with its label above (the value in the label).
Widget settingsSlider(
  BuildContext context,
  String label,
  double value,
  double min,
  double max,
  int divisions,
  ValueChanged<double> onChanged,
) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(label),
    Slider(value: value.clamp(min, max), min: min, max: max, divisions: divisions, onChanged: onChanged),
  ],
);

/// Plugin picker with privacy badges and descriptions.
class PluginPicker extends ConsumerWidget {
  const PluginPicker({
    super.key,
    required this.label,
    required this.kind,
    required this.value,
    required this.onChanged,
    this.settingsOf,
    this.exclude = const {},
  });

  final String label;
  final PluginKind kind;
  final String value;
  final ValueChanged<String> onChanged;

  /// The settings the plugins work with, when not the program's (the
  /// screen's): where each sends data comes from them.
  final AppSettings Function(AppSettings s)? settingsOf;

  /// Plugins not offered.
  final Set<String> exclude;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final services = ref.watch(servicesProvider);
    final raw = watchAppSettings(ref);
    final settings = settingsOf?.call(raw) ?? raw;
    final plugins = [
      for (final p in services.registry.available(
        kind,
        platform: PlatformId.fromOperatingSystem(Platform.operatingSystem),
      ))
        if (!exclude.contains(p.id)) p,
    ];
    PluginInfo? selected;
    for (final p in plugins) {
      if (p.id == value) selected = p;
    }
    final endpoint = selected?.endpointFor(PluginConfig.resolve(selected.settings, settings.pluginValues(selected.id)));
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DropdownButtonFormField<String>(
            initialValue: selected?.id,
            isExpanded: true,
            decoration: InputDecoration(labelText: label),
            items: [
              for (final p in plugins)
                DropdownMenuItem(
                  value: p.id,
                  child: Row(
                    children: [
                      Expanded(child: Text(pluginName(context, p), overflow: TextOverflow.ellipsis)),
                      // Where this plugin's own settings send data: a
                      // server on this computer is not the internet.
                      // A phone held upright: the icon alone, the name gets the room.
                      PrivacyBadge(
                        p.endpointFor(PluginConfig.resolve(p.settings, settings.pluginValues(p.id)))?.privacy ??
                            Privacy.local,
                        iconOnly: isPhoneLayout(context),
                      ),
                    ],
                  ),
                ),
            ],
            onChanged: (v) {
              if (v != null) onChanged(v);
            },
          ),
          if (selected != null) ...[
            const SizedBox(height: 6),
            Text(pluginDescription(context, selected), style: Theme.of(context).textTheme.bodySmall),
            if (endpoint != null) ...[
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(Icons.warning_amber, size: 16, color: Theme.of(context).colorScheme.tertiary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      endpoint.host.isEmpty
                          ? context.l10n.sendsDataNoAddress
                          : selected.kind == PluginKind.ocr
                          ? context.l10n.sendsImagesWarning(endpoint.host)
                          : context.l10n.sendsDataWarning(endpoint.host),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ],
      ),
    );
  }
}

// Sections.

/// "The hyphen sign" (the owner's wish of 2026-12-06): what ends a part of a
/// word broken by syllables; empty: '-'. Shown only while words are broken.
class HyphenMarkField extends StatelessWidget {
  const HyphenMarkField({super.key, required this.value, required this.onChanged, required this.label, this.help});

  final String value;
  final ValueChanged<String> onChanged;
  final String label;
  final String? help;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Align(
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: 220,
        child: TextFormField(
          initialValue: value,
          maxLength: 3,
          decoration: InputDecoration(labelText: label, helperText: help, helperMaxLines: 3, counterText: ''),
          onChanged: onChanged,
        ),
      ),
    ),
  );
}

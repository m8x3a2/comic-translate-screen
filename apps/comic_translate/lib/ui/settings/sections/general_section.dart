/// Settings → General.
library;

import 'dart:async';
import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../state/app_state.dart';
import '../../common/info_hint.dart';
import '../../common/labels.dart';
import '../../common/onboarding_guide.dart';
import '../../shell_full/main_screen.dart' show saveCopyOf, showInExplorer;
import '../app_icon_section.dart';
import '../data_cleanup.dart';
import '../settings_controls.dart';
import '../../common/help_dialog.dart';
import '../../common/phone_layout.dart';
import '../language_section.dart';

Future<bool> _confirmAutoBugReportOff(BuildContext context) async {
  final l = context.l10n;
  final off = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(l.autoBugReportOffTitle),
      content: Text(l.autoBugReportOffText),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, true), child: Text(l.autoBugReportTurnOff)),
        FilledButton(onPressed: () => Navigator.pop(context, false), child: Text(l.autoBugReportKeepOn)),
      ],
    ),
  );
  return off ?? false;
}

class GeneralSection extends ConsumerWidget {
  const GeneralSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final s = ref.watch(settingsProvider);
    final services = ref.watch(servicesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: l.settingsInterface,
          children: [
            // English, Russian or a language of the user's own (2026-12-06).
            const LanguageChoice(),
            SettingsDropdown(
              label: l.theme,
              value: s.theme,
              options: {'system': l.themeSystem, 'light': l.themeLight, 'dark': l.themeDark},
              onChanged: (v) => changeSettings(ref, (s) => s.theme = v),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => showOnboardingGuide(context, ref),
                icon: const Icon(Icons.school_outlined),
                label: Text(l.guideShow),
              ),
            ),
            // A phone held upright opens the settings over the whole screen
            // anyway: the choice would change nothing there.
            if (!isPhoneLayout(context))
              SettingsDropdown(
                label: l.settingsView,
                value: s.settingsView,
                options: {'full': l.settingsViewFull, 'panel': l.settingsViewPanel, 'last': l.settingsViewLast},
                help: l.settingsViewHelp,
                onChanged: (v) => changeSettings(ref, (s) => s.settingsView = v),
              ),
            SettingsDropdown<double>(
              label: l.uiScale,
              value: s.uiScale,
              options: {for (final v in AppSettings.uiScales) v: '${(v * 100).round()} %'},
              help: l.uiScaleHelp,
              onChanged: (v) => changeSettings(ref, (s) => s.uiScale = v),
            ),
            if (Platform.isAndroid)
              settingsSwitch(
                l.immersive,
                s.immersive,
                (v) => changeSettings(ref, (s) => s.immersive = v),
                help: l.immersiveHelp,
              ),
            if (Platform.isAndroid)
              SettingsDropdown(
                label: l.orientation,
                value: s.orientation,
                options: {
                  'auto': l.orientationAuto,
                  'portrait': l.orientationPortrait,
                  'landscape': l.orientationLandscape,
                },
                help: l.orientationHelp,
                onChanged: (v) => changeSettings(ref, (s) => s.orientation = v),
              ),
            if (Platform.isAndroid)
              SettingsDropdown(
                label: l.phoneUi,
                value: s.phoneUi,
                options: {'phone': l.phoneUiPhone, 'desktop': l.phoneUiDesktop},
                help: l.phoneUiHelp,
                onChanged: (v) => changeSettings(ref, (s) => s.phoneUi = v),
              ),
            // Not a test setting (it was under "Test mode" before 2026-12-09).
            settingsSwitch(
              l.allowAccessibility,
              s.allowAccessibility,
              (v) => changeSettings(ref, (s) => s.allowAccessibility = v),
              help: l.allowAccessibilityHelp,
            ),
          ],
        ),
        SettingsGroup(
          title: l.settingsProjects,
          children: [
            settingsSwitch(
              l.projectAutosave,
              s.projectAutosave,
              (v) => changeSettings(ref, (s) => s.projectAutosave = v),
              help: l.projectAutosaveHelp,
            ),
            SettingsDropdown<int>(
              label: l.recoveryEvery,
              value: s.recoverySeconds,
              options: {
                for (final v in AppSettings.recoveryChoices)
                  v: v < 60 ? l.everySeconds('$v') : l.everyMinutes('${v ~/ 60}'),
              },
              help: l.recoveryEveryHelp,
              onChanged: (v) => changeSettings(ref, (s) => s.recoverySeconds = v),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => showHelp(context, HelpTopic.work),
                icon: const Icon(Icons.help_outline),
                label: Text(l.workHelp),
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: l.settingsDiagnostics,
          children: [
            settingsSwitch(
              l.testMode,
              s.testMode,
              (v) => changeSettings(ref, (s) => s.testMode = v),
              help: l.testModeHelp,
              info: l.testModeInfo,
            ),
            settingsSwitch(l.autoBugReport, s.autoBugReport, (v) async {
              // An important safety net: switching it off asks first.
              if (!v && !await _confirmAutoBugReportOff(context)) return;
              changeSettings(ref, (s) => s.autoBugReport = v);
            }, help: l.autoBugReportHelp),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                // The logs in a report saved where the user chooses (to send
                // it); Windows can open the folder too (Android has none).
                OutlinedButton.icon(
                  onPressed: () async => saveCopyOf((await services.buildBugReport(note: 'logs')).path),
                  icon: const Icon(Icons.save_alt),
                  label: Text(l.saveLogs),
                ),
                if (Platform.isWindows)
                  OutlinedButton.icon(
                    onPressed: () => showInExplorer(services.paths.logs.path),
                    icon: const Icon(Icons.folder_outlined),
                    label: Text(l.openLogs),
                  ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final zip = await services.buildBugReport();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(l.bugReportDone(zip.path)),
                          action: SnackBarAction(
                            label: Platform.isAndroid ? l.saveCopy : l.showInFolder,
                            onPressed: () => showInExplorer(zip.path),
                          ),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.bug_report_outlined),
                  label: Text(l.bugReport),
                ),
              ],
            ),
            const SizedBox(height: 4),
            titleWithInfo(l.bugReportHelp, l.bugReportInfo, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.lock_outline, size: 18, color: Theme.of(context).colorScheme.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(child: Text(l.reportsPrivacyNote, style: Theme.of(context).textTheme.bodySmall)),
              ],
            ),
          ],
        ),
        if (Platform.isWindows) SettingsGroup(title: l.appIcon, children: const [AppIconChoice()]),
        SettingsGroup(
          title: l.cleanupTitle,
          children: [
            Text(l.cleanupHelp2, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => showDataCleanup(context, ref),
                  icon: const Icon(Icons.cleaning_services_outlined),
                  label: Text(l.cleanupOpen),
                ),
                OutlinedButton.icon(
                  onPressed: () => showModelsCleanup(context, ref),
                  icon: const Icon(Icons.layers_clear_outlined),
                  label: Text(l.modelsCleanupOpen),
                ),
                if (Platform.isWindows || Platform.isAndroid)
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
                    onPressed: () => showUninstall(context, ref),
                    icon: const Icon(Icons.delete_forever_outlined),
                    label: Text(l.uninstallOpen),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

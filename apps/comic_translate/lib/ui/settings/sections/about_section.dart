/// Settings → About.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_info.dart';
import '../../common/labels.dart';
import '../data_folder_tile.dart';
import '../settings_controls.dart';

class AboutSection extends ConsumerWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final sha = AppInfo.gitSha.isEmpty ? '' : ' (${AppInfo.gitSha})';
    return SettingsGroup(
      children: [
        Text(AppInfo.name, style: theme.textTheme.titleLarge),
        Text(l.version('${AppInfo.version}$sha')),
        Text(l.aboutAuthor(AppInfo.author)),
        SelectableText(AppInfo.repository),
        const SizedBox(height: 12),
        Text(l.aboutIndependent),
        const SizedBox(height: 8),
        Text(l.aboutPrivacy),
        const SizedBox(height: 8),
        Text(l.license),
        const SizedBox(height: 16),
        const DataFolderTile(),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: () =>
                showLicensePage(context: context, applicationName: AppInfo.name, applicationVersion: AppInfo.version),
            child: Text(l.thirdPartyLicenses),
          ),
        ),
      ],
    );
  }
}

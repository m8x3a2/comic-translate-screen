/// Settings → About.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app_info.dart';
import '../../common/labels.dart';
import '../settings_controls.dart';
import '../settings_section.dart';

class AboutSection extends ConsumerWidget {
  const AboutSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final sha = AppInfo.gitSha.split('-').first;
    final shortSha = sha.length > 7 ? sha.substring(0, 7) : sha;
    return SettingsGroup(
      children: [
        Text(AppInfo.name, style: theme.textTheme.titleLarge),
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(l.version(AppInfo.version)),
            if (sha.isNotEmpty)
              InkWell(
                onTap: () =>
                    launchUrl(Uri.parse('${AppInfo.repository}/commit/$sha'), mode: LaunchMode.externalApplication),
                child: Text(
                  shortSha,
                  style: TextStyle(color: theme.colorScheme.primary, decoration: TextDecoration.underline),
                ),
              ),
            if (AppInfo.gitSha.endsWith('-dirty')) Text(l.aboutLocalChanges),
          ],
        ),
        Text(l.aboutAuthor(AppInfo.author)),
        SelectableText(AppInfo.repository),
        const SizedBox(height: 12),
        Text(l.aboutIndependent),
        const SizedBox(height: 8),
        Text(l.aboutPrivacy),
        const SizedBox(height: 8),
        Text(l.license),
        const SizedBox(height: 16),
        // Where the data are kept: Settings → Storage.
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('about-storage'),
            icon: const Icon(Icons.storage_outlined),
            label: Text(l.storageLink),
            onPressed: () => SettingsJump.to(context, SettingsSection.storage, l.settingsStorage),
          ),
        ),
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

/// Start screen, shown while no pages are open (original `startup_home.py`),
/// with the recent projects.
library;

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app_info.dart';
import '../../state/app_state.dart';
import '../common/phone_layout.dart';
import '../common/labels.dart';
import '../../services/project_files.dart';
import '../projects/project_card.dart';
import '../projects/projects_page.dart';

/// How many recent projects the start screen shows (all: the projects page).
const homeProjects = 4;

class HomeView extends ConsumerWidget {
  const HomeView({
    super.key,
    required this.onOpenFiles,
    required this.onOpenFolder,
    required this.onOpenProject,
    this.busy = false,
  });

  final VoidCallback onOpenFiles;
  final VoidCallback onOpenFolder;
  final void Function([String? path]) onOpenProject;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final settings = ref.watch(settingsProvider);
    final services = ref.watch(servicesProvider);
    PluginEndpoint? endpoint;
    if (services.registry.contains(settings.translator)) {
      final info = services.registry.info(settings.translator);
      endpoint = info.endpointFor(PluginConfig.resolve(info.settings, settings.pluginValues(info.id)));
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.auto_stories_outlined, size: 56, color: theme.colorScheme.primary),
              const SizedBox(height: 12),
              Text(AppInfo.name, style: theme.textTheme.headlineMedium),
              // The build at a glance (testers' screenshots, the owner's wish of 2026-12-08).
              Text(
                l.version('${AppInfo.version}${AppInfo.gitSha.isEmpty ? '' : ' (${AppInfo.gitSha})'}'),
                key: const ValueKey('home-version'),
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 4),
              Text(
                touchFirst ? l.homeTaglinePhone : l.homeTagline,
                style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 32),
              if (busy)
                Column(children: [const CircularProgressIndicator(), const SizedBox(height: 12), Text(l.importing)])
              else
                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  alignment: WrapAlignment.center,
                  children: [
                    _BigButton(icon: Icons.insert_drive_file_outlined, label: l.openFiles, onTap: onOpenFiles),
                    _BigButton(icon: Icons.folder_open_outlined, label: l.openFolder, onTap: onOpenFolder),
                    _BigButton(icon: Icons.auto_stories_outlined, label: l.openProject, onTap: () => onOpenProject()),
                  ],
                ),
              const SizedBox(height: 16),
              if (!touchFirst) Text(l.dropHint, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 4),
              Text(l.supportedFormats, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
              if (!busy && settings.recentProjects.isNotEmpty) ...[
                const SizedBox(height: 32),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(l.recentProjects, style: theme.textTheme.titleMedium),
                ),
                const SizedBox(height: 8),
                // The first page of each, as in the projects window.
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final entry in listProjectsNow(
                      recent: settings.recentProjects.take(homeProjects).toList(),
                    ).projects)
                      SizedBox(
                        width: 150,
                        height: 250,
                        child: ProjectCard(entry, width: 150, onOpen: () => onOpenProject(entry.path)),
                      ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    key: const ValueKey('home-all-projects'),
                    icon: const Icon(Icons.grid_view),
                    onPressed: () => openProjectsPage(context, onOpenProject),
                    label: Text(l.projectsShowAll),
                  ),
                ),
              ],
              const SizedBox(height: 32),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    privacyIcon(endpoint?.privacy ?? Privacy.local),
                    size: 18,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      endpoint == null ? l.privacyLocal : l.privacySends(endpoint.host),
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 220,
      height: 120,
      child: Card.outlined(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 36, color: theme.colorScheme.primary),
              const SizedBox(height: 8),
              Text(label, style: theme.textTheme.titleMedium),
            ],
          ),
        ),
      ),
    );
  }
}

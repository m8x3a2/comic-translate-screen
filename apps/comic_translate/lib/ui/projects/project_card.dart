/// One project as a card (its first page, so the user remembers which one
/// it is) or as a row of the list, with the project's menu.
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import '../../services/project_files.dart';
import '../../state/project.dart';
import '../common/labels.dart';
import 'project_actions.dart';

/// What a card shows of a project file, read in the background.
class ProjectPreview {
  const ProjectPreview({this.cover, this.pages});

  /// The first page's original picture; null when it could not be read.
  final Uint8List? cover;
  final int? pages;
}

/// Previews by path, kept while the file is unchanged: reading the first
/// page of a big project takes a moment, and the page opens often.
final _previews = <String, (DateTime, Future<ProjectPreview>)>{};

/// The preview of the project [path] (in another isolate: a page picture of
/// several megabytes is read out of SQLite without stopping the window).
Future<ProjectPreview> projectPreview(String path) {
  final DateTime modified;
  try {
    modified = File(path).statSync().modified;
  } on FileSystemException {
    return Future.value(const ProjectPreview());
  }
  final known = _previews[path];
  if (known != null && known.$1 == modified) return known.$2;
  final future = Isolate.run(() {
    try {
      return ProjectPreview(cover: ProjectFile.cover(path), pages: ProjectFile.info(path).pages);
    } catch (_) {
      return const ProjectPreview();
    }
  });
  _previews[path] = (modified, future);
  return future;
}

/// The project's first page (or an icon while there is none).
class ProjectCover extends StatelessWidget {
  const ProjectCover(this.entry, {super.key, required this.width});

  final ProjectEntry entry;

  /// The width it is shown at, for decoding the picture small.
  final double width;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget icon(IconData data) => Icon(data, size: width / 5 + 8, color: scheme.onSurfaceVariant);
    return ColoredBox(
      color: scheme.surfaceContainerHighest,
      child: !entry.exists
          ? icon(Icons.broken_image_outlined)
          : FutureBuilder<ProjectPreview>(
              future: projectPreview(entry.path),
              builder: (context, snap) {
                final cover = snap.data?.cover;
                if (cover == null) {
                  return icon(
                    snap.connectionState == ConnectionState.done ? Icons.auto_stories_outlined : Icons.hourglass_empty,
                  );
                }
                // Decoded small: a page is thousands of pixels high.
                return Image.memory(
                  cover,
                  cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).round(),
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => icon(Icons.auto_stories_outlined),
                );
              },
            ),
    );
  }
}

/// "12 pages · 1.2 MB · 09.12.2026 21:40", or why there is nothing.
class ProjectFacts extends StatelessWidget {
  const ProjectFacts(this.entry, {super.key, this.size = true});

  final ProjectEntry entry;
  final bool size;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final theme = Theme.of(context);
    if (!entry.exists) {
      return Text(l.fileNotFound, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error));
    }
    final when = DateFormat.yMd(Localizations.localeOf(context).toString()).add_Hm().format(entry.modified!);
    return FutureBuilder<ProjectPreview>(
      future: projectPreview(entry.path),
      builder: (context, snap) {
        final pages = snap.data?.pages;
        return Text(
          [if (pages != null) l.projectPages(pages), if (size) formatBytes(entry.bytes), when].join(' · '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall,
        );
      },
    );
  }
}

/// "Open now" on the project the window has open.
class _OpenNowBadge extends StatelessWidget {
  const _OpenNowBadge();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(6)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          context.l10n.projectOpenNow,
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: scheme.onPrimary),
        ),
      ),
    );
  }
}

bool _isOpen(WidgetRef ref, ProjectEntry entry) {
  final open = ref.watch(projectProvider.select((s) => s.path));
  return open != null && p.equals(open, entry.path);
}

/// One project as a card: its first page, name, facts and folder. A click
/// opens it; the menu (the dots, a right click or a long press) does the rest.
class ProjectCard extends ConsumerWidget {
  const ProjectCard(this.entry, {super.key, required this.onOpen, this.onChanged, this.width = 200});

  final ProjectEntry entry;
  final VoidCallback onOpen;

  /// After the menu changed the file (renamed, copied, deleted).
  final VoidCallback? onChanged;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final base = p.basename(entry.path);
    return ProjectMenu(
      entry: entry,
      onOpen: onOpen,
      onChanged: onChanged,
      builder: (context, menu) => Card.outlined(
        key: ValueKey('project-card-$base'),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: entry.exists ? onOpen : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ProjectCover(entry, width: width),
                    if (_isOpen(ref, entry)) const Positioned(left: 6, top: 6, child: _OpenNowBadge()),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: IconButton.filledTonal(
                        key: ValueKey('project-menu-$base'),
                        visualDensity: VisualDensity.compact,
                        tooltip: context.l10n.projectMenu,
                        icon: const Icon(Icons.more_vert, size: 18),
                        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: theme.textTheme.titleSmall),
                    ProjectFacts(entry, size: false),
                    Tooltip(
                      message: entry.path,
                      child: Text(
                        p.dirname(entry.path),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One project as a row of the list: a small first page, name, facts, folder.
class ProjectRow extends ConsumerWidget {
  const ProjectRow(this.entry, {super.key, required this.onOpen, this.onChanged});

  final ProjectEntry entry;
  final VoidCallback onOpen;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final base = p.basename(entry.path);
    return ProjectMenu(
      entry: entry,
      onOpen: onOpen,
      onChanged: onChanged,
      builder: (context, menu) => ListTile(
        key: ValueKey('project-row-$base'),
        enabled: entry.exists,
        onTap: onOpen,
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(width: 44, height: 60, child: ProjectCover(entry, width: 44)),
        ),
        title: Row(
          children: [
            Flexible(child: Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
            if (_isOpen(ref, entry)) ...[const SizedBox(width: 8), const _OpenNowBadge()],
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProjectFacts(entry),
            Text(
              entry.path,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
        trailing: IconButton(
          key: ValueKey('project-menu-$base'),
          tooltip: context.l10n.projectMenu,
          icon: const Icon(Icons.more_vert),
          onPressed: () => menu.isOpen ? menu.close() : menu.open(),
        ),
      ),
    );
  }
}

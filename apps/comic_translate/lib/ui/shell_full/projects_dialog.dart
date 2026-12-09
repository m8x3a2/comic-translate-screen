/// The recent projects as cards with the first page of each (the owner's
/// wish of 2026-12-09: "a list is no good when there are many projects; show
/// the first page so the user remembers which one it is"). The window opens
/// from the file menu; the start screen shows the first few cards.
library;

import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;

import '../../state/app_state.dart';
import '../../state/project.dart';
import '../common/labels.dart';

/// What the window chose: a project file, or [browse] for the file picker.
typedef ProjectChoice = ({String? path, bool browse});

/// Opens the window; null when it was closed without a choice.
Future<ProjectChoice?> showProjectsDialog(BuildContext context) =>
    showDialog<ProjectChoice>(context: context, builder: (_) => const _ProjectsDialog());

/// Opens the window and then the chosen project with [open] (no path: the
/// file picker).
Future<void> openRecentProjects(BuildContext context, void Function([String? path]) open) async {
  final choice = await showProjectsDialog(context);
  if (choice == null) return;
  choice.browse ? open() : open(choice.path);
}

/// What a card shows of a project file, read in the background.
class ProjectPreview {
  const ProjectPreview({this.cover, this.pages});

  /// The first page's original picture; null when it could not be read.
  final Uint8List? cover;
  final int? pages;
}

/// Previews by path, kept while the file is unchanged: reading the first
/// page of a big project takes a moment, and the window opens often.
final _previews = <String, (DateTime, Future<ProjectPreview>)>{};

/// The preview of the project [path] (in another isolate: a page picture of
/// several megabytes is read out of SQLite without stopping the window).
Future<ProjectPreview> projectPreview(String path) {
  final file = File(path);
  final DateTime modified;
  try {
    modified = file.statSync().modified;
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

class _ProjectsDialog extends ConsumerStatefulWidget {
  const _ProjectsDialog();

  @override
  ConsumerState<_ProjectsDialog> createState() => _ProjectsDialogState();
}

class _ProjectsDialogState extends ConsumerState<_ProjectsDialog> {
  final _find = TextEditingController();

  @override
  void dispose() {
    _find.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final recent = ref.watch(settingsProvider.select((s) => s.recentProjects));
    final query = _find.text.trim().toLowerCase();
    final shown = [
      for (final path in recent)
        if (query.isEmpty || path.toLowerCase().contains(query)) path,
    ];
    final size = MediaQuery.sizeOf(context);
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 980, maxHeight: size.height * 0.9),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(child: Text(l.projectsWindowTitle, style: Theme.of(context).textTheme.titleLarge)),
                  IconButton(
                    tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              if (recent.length > 4) ...[
                const SizedBox(height: 8),
                TextField(
                  key: const ValueKey('projects-find'),
                  controller: _find,
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search),
                    hintText: l.projectsFind,
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) => setState(() {}),
                ),
              ],
              const SizedBox(height: 12),
              Flexible(
                child: shown.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(l.projectsNothingFound, textAlign: TextAlign.center),
                      )
                    : GridView.extent(
                        shrinkWrap: true,
                        maxCrossAxisExtent: 200,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.58,
                        children: [
                          for (final path in shown)
                            ProjectCard(path, onOpen: () => Navigator.pop(context, (path: path, browse: false))),
                        ],
                      ),
              ),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  key: const ValueKey('projects-open-other'),
                  icon: const Icon(Icons.auto_stories_outlined),
                  label: Text(l.projectsOpenOther),
                  onPressed: () => Navigator.pop(context, (path: null, browse: true)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One project: its first page, name, pages and when it was saved; the
/// cross takes it off the list (the file stays).
class ProjectCard extends ConsumerWidget {
  const ProjectCard(this.path, {super.key, required this.onOpen});

  final String path;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final file = File(path);
    final exists = file.existsSync();
    final when = exists
        ? DateFormat.yMd(Localizations.localeOf(context).toString()).add_Hm().format(file.statSync().modified)
        : l.fileNotFound;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    return Card.outlined(
      key: ValueKey('project-card-${p.basename(path)}'),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: exists ? onOpen : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ColoredBox(
                    color: theme.colorScheme.surfaceContainerHighest,
                    child: !exists
                        ? Icon(Icons.broken_image_outlined, size: 40, color: theme.colorScheme.onSurfaceVariant)
                        : FutureBuilder<ProjectPreview>(
                            future: projectPreview(path),
                            builder: (context, snap) {
                              final cover = snap.data?.cover;
                              if (cover == null) {
                                return Icon(
                                  snap.connectionState == ConnectionState.done
                                      ? Icons.auto_stories_outlined
                                      : Icons.hourglass_empty,
                                  size: 40,
                                  color: theme.colorScheme.onSurfaceVariant,
                                );
                              }
                              // Decoded small: a page is thousands of pixels high.
                              return Image.memory(
                                cover,
                                cacheWidth: (200 * dpr).round(),
                                fit: BoxFit.cover,
                                alignment: Alignment.topCenter,
                                gaplessPlayback: true,
                                errorBuilder: (_, _, _) => Icon(
                                  Icons.auto_stories_outlined,
                                  size: 40,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              );
                            },
                          ),
                  ),
                  Positioned(
                    top: 2,
                    right: 2,
                    child: IconButton.filledTonal(
                      key: ValueKey('project-forget-${p.basename(path)}'),
                      visualDensity: VisualDensity.compact,
                      tooltip: l.removeFromList,
                      icon: const Icon(Icons.close, size: 16),
                      onPressed: () => ref.read(projectProvider.notifier).forget(path),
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
                  Text(
                    p.basenameWithoutExtension(path),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                  if (exists)
                    FutureBuilder<ProjectPreview>(
                      future: projectPreview(path),
                      builder: (context, snap) {
                        final pages = snap.data?.pages;
                        return Text(
                          pages == null ? when : '${l.projectPages(pages)} · $when',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        );
                      },
                    )
                  else
                    Text(when, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error)),
                  Tooltip(
                    message: path,
                    child: Text(
                      p.dirname(path),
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
    );
  }
}

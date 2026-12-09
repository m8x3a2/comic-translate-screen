/// All the projects on a page of the whole window (the owner's wish of
/// 2026-12-09: "a list is no good when there are many projects: show the
/// first page so the user remembers, on the whole screen, and a handy way to
/// manage them, find, open"). The recent projects and every other project of
/// the program's projects folder, as cards or a list, found by name or
/// folder, ordered four ways; each one's menu renames, copies, shows,
/// forgets or deletes it.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../services/project_files.dart';
import '../../state/app_state.dart';
import '../../state/project.dart';
import '../common/labels.dart';
import '../shell_full/main_screen.dart' show showInExplorer;
import 'project_card.dart';

/// What the page chose: a project file, or [browse] for the file picker.
typedef ProjectChoice = ({String? path, bool browse});

/// Opens the page; null when it was left without a choice.
Future<ProjectChoice?> showProjectsPage(BuildContext context) =>
    Navigator.of(context).push<ProjectChoice>(MaterialPageRoute(builder: (_) => const ProjectsPage()));

/// Opens the page and then the chosen project with [open] (no path: the
/// file picker).
Future<void> openProjectsPage(BuildContext context, void Function([String? path]) open) async {
  final choice = await showProjectsPage(context);
  if (choice == null) return;
  choice.browse ? open() : open(choice.path);
}

/// How the page was left last time in this run: it opens the same way.
ProjectOrder _lastOrder = ProjectOrder.recent;
bool _lastList = false;

class ProjectsPage extends ConsumerStatefulWidget {
  const ProjectsPage({super.key});

  @override
  ConsumerState<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends ConsumerState<ProjectsPage> {
  final _find = TextEditingController();
  final _findFocus = FocusNode();
  late Future<List<ProjectEntry>> _entries;
  var _order = _lastOrder;
  var _list = _lastList;

  @override
  void initState() {
    super.initState();
    _entries = _read();
  }

  @override
  void dispose() {
    _find.dispose();
    _findFocus.dispose();
    super.dispose();
  }

  Future<List<ProjectEntry>> _read() => listProjects(
    recent: [...ref.read(settingsProvider).recentProjects],
    projectsDir: ref.read(servicesProvider).paths.projects.path,
  );

  void _reload() {
    if (!mounted) return;
    // The old list stays on screen until the new one is read.
    setState(() {
      _entries = _read();
    });
  }

  void _choose(ProjectChoice choice) => Navigator.pop(context, choice);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // The recent list changes from here (forget, rename) and from the menu.
    ref.listen(settingsProvider.select((s) => s.recentProjects.join('\n')), (_, _) => _reload());
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true): _findFocus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.maybePop(context),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: Text(l.projectsWindowTitle),
            actions: [
              if (Platform.isWindows)
                IconButton(
                  key: const ValueKey('projects-folder'),
                  tooltip: l.projectsFolder,
                  icon: const Icon(Icons.folder_open_outlined),
                  onPressed: () {
                    final dir = ref.read(servicesProvider).paths.projects..createSync(recursive: true);
                    unawaited(showInExplorer(dir.path));
                  },
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: TextButton.icon(
                  key: const ValueKey('projects-open-other'),
                  icon: const Icon(Icons.file_open_outlined),
                  label: Text(l.projectsOpenOther),
                  onPressed: () => _choose((path: null, browse: true)),
                ),
              ),
            ],
          ),
          body: FutureBuilder<List<ProjectEntry>>(
            future: _entries,
            builder: (context, snap) {
              final all = snap.data;
              if (all == null) return const Center(child: CircularProgressIndicator());
              return _body(all);
            },
          ),
        ),
      ),
    );
  }

  Widget _body(List<ProjectEntry> all) {
    final l = context.l10n;
    final theme = Theme.of(context);
    if (all.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(l.projectsEmpty, textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
        ),
      );
    }
    final shown = sortProjects(findProjects(all, _find.text), _order);
    final missing = [
      for (final e in all)
        if (!e.exists && e.recent != null) e.path,
    ];
    void open(ProjectEntry e) => _choose((path: e.path, browse: false));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Wrap(
            spacing: 12,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: TextField(
                  key: const ValueKey('projects-find'),
                  controller: _find,
                  focusNode: _findFocus,
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(Icons.search),
                    hintText: l.projectsFind,
                    border: const OutlineInputBorder(),
                    suffixIcon: _find.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.clear),
                            tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
                            onPressed: () => setState(_find.clear),
                          ),
                  ),
                  onChanged: (_) => setState(() {}),
                  // Enter opens the first project found.
                  onSubmitted: (_) {
                    final first = shown.where((e) => e.exists).firstOrNull;
                    if (first != null) open(first);
                  },
                ),
              ),
              DropdownMenu<ProjectOrder>(
                key: const ValueKey('projects-order'),
                label: Text(l.projectsOrder),
                initialSelection: _order,
                requestFocusOnTap: false,
                leadingIcon: const Icon(Icons.sort),
                dropdownMenuEntries: [
                  DropdownMenuEntry(value: ProjectOrder.recent, label: l.projectsOrderRecent),
                  DropdownMenuEntry(value: ProjectOrder.modified, label: l.projectsOrderModified),
                  DropdownMenuEntry(value: ProjectOrder.name, label: l.projectsOrderName),
                  DropdownMenuEntry(value: ProjectOrder.size, label: l.projectsOrderSize),
                ],
                onSelected: (v) => setState(() => _order = _lastOrder = v ?? _order),
              ),
              SegmentedButton<bool>(
                key: const ValueKey('projects-view'),
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(value: false, icon: const Icon(Icons.grid_view), tooltip: l.projectsViewGrid),
                  ButtonSegment(value: true, icon: const Icon(Icons.view_list), tooltip: l.projectsViewList),
                ],
                selected: {_list},
                onSelectionChanged: (v) => setState(() => _list = _lastList = v.first),
              ),
              if (missing.isNotEmpty)
                ActionChip(
                  key: const ValueKey('projects-forget-missing'),
                  avatar: const Icon(Icons.playlist_remove, size: 18),
                  label: Text(l.projectsForgetMissing(missing.length)),
                  onPressed: () {
                    final notifier = ref.read(projectProvider.notifier);
                    missing.forEach(notifier.forget);
                  },
                ),
              if (_find.text.trim().isNotEmpty)
                Text(l.projectsShown(shown.length, all.length), style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        Expanded(
          child: shown.isEmpty
              ? Center(child: Text(l.projectsNothingFound))
              : _list
              ? ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: shown.length,
                  itemBuilder: (_, i) => ProjectRow(shown[i], onOpen: () => open(shown[i]), onChanged: _reload),
                )
              : GridView.builder(
                  padding: const EdgeInsets.all(16),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 210,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 0.58,
                  ),
                  itemCount: shown.length,
                  itemBuilder: (_, i) =>
                      ProjectCard(shown[i], onOpen: () => open(shown[i]), onChanged: _reload, width: 210),
                ),
        ),
      ],
    );
  }
}

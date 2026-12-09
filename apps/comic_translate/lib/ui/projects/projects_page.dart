/// All the projects on a page of the whole window (the owner's wishes of
/// 2026-12-09: "a list is no good when there are many projects: show the
/// first page so the user remembers, on the whole screen, and a handy way to
/// manage them, find, open"; folders of projects, a tab of the recently
/// opened ones, pinned ones on top). Three tabs: the pinned and the ten
/// recently opened, the folders of the projects folder, all of them. As
/// cards with the first page or as a list; found by name or folder from any
/// tab; each project's and folder's menu does the rest.
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../services/project_files.dart';
import '../../state/app_state.dart';
import '../../state/project.dart';
import '../common/labels.dart';
import '../shell_full/main_screen.dart' show showInExplorer;
import 'folder_card.dart';
import 'project_card.dart';
import 'project_dialogs.dart';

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

enum ProjectsTab { recent, folders, all }

/// How many recently opened projects the first tab shows.
const recentTabCount = 10;

/// How the page was left last time in this run: it opens the same way.
var _lastTab = ProjectsTab.recent;
var _lastOrder = ProjectOrder.recent;
var _lastReverse = false;
var _lastList = false;
var _lastFolder = '';

class ProjectsPage extends ConsumerStatefulWidget {
  const ProjectsPage({super.key});

  @override
  ConsumerState<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends ConsumerState<ProjectsPage> with SingleTickerProviderStateMixin {
  final _find = TextEditingController();
  final _findFocus = FocusNode();
  late final _tabs = TabController(length: ProjectsTab.values.length, vsync: this, initialIndex: _lastTab.index)
    ..addListener(() => setState(() => _lastTab = _tab));
  late Future<ProjectLibrary> _library;
  var _order = _lastOrder;
  var _reverse = _lastReverse;
  var _list = _lastList;
  var _folder = _lastFolder;

  ProjectsTab get _tab => ProjectsTab.values[_tabs.index];

  @override
  void initState() {
    super.initState();
    _library = _read();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _find.dispose();
    _findFocus.dispose();
    super.dispose();
  }

  Future<ProjectLibrary> _read() {
    final settings = ref.read(settingsProvider);
    return listProjects(
      recent: [...settings.recentProjects],
      also: [...settings.pinnedProjects],
      projectsDir: ref.read(servicesProvider).paths.projects.path,
    );
  }

  void _reload() {
    if (!mounted) return;
    // The old list stays on screen until the new one is read.
    setState(() {
      _library = _read();
    });
  }

  void _choose(ProjectChoice choice) => Navigator.pop(context, choice);

  /// Whether [_order] goes down now, as Windows says it: the dates and
  /// sizes go down at first (newest, biggest first), the names up (A first).
  bool get _descending => (_order == ProjectOrder.name) == _reverse;

  /// Sorted by [order], each the way it goes at first (as in Explorer).
  void _sortBy(ProjectOrder order) => setState(() {
    _order = _lastOrder = order;
    _reverse = _lastReverse = false;
  });

  /// Up or down for the order as it is.
  void _sortDown(bool down) => setState(() => _reverse = _lastReverse = (_order == ProjectOrder.name) == down);

  /// A phone held upright: buttons without words, the order as a menu.
  static bool _narrow(BuildContext context) => MediaQuery.sizeOf(context).width < 600;

  void _goTo(String folder) => setState(() => _folder = _lastFolder = folder);

  Future<void> _newFolder(ProjectLibrary library) async {
    final l = context.l10n;
    final parent = library.pathOf(_folder);
    final path = await askName(context, title: l.folderNewTitle, check: (n) => folderPath(parent, n, inside: true));
    if (path == null) return;
    await Directory(path).create(recursive: true);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    // The lists change from here (forget, rename, pin) and from the menus.
    ref.listen(
      settingsProvider.select((s) => '${s.recentProjects.join('\n')}\n\n${s.pinnedProjects.join('\n')}'),
      (_, _) => _reload(),
    );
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
              // A phone: a button without words, the title stays whole.
              if (_narrow(context))
                IconButton(
                  key: const ValueKey('projects-open-other'),
                  tooltip: l.projectsOpenOther,
                  icon: const Icon(Icons.file_open_outlined),
                  onPressed: () => _choose((path: null, browse: true)),
                )
              else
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
            bottom: TabBar(
              controller: _tabs,
              tabs: [
                Tab(key: const ValueKey('projects-tab-recent'), text: l.projectsTabRecent),
                Tab(key: const ValueKey('projects-tab-folders'), text: l.projectsTabFolders),
                Tab(key: const ValueKey('projects-tab-all'), text: l.projectsTabAll),
              ],
            ),
          ),
          body: FutureBuilder<ProjectLibrary>(
            future: _library,
            builder: (context, snap) {
              final library = snap.data;
              if (library == null) return const Center(child: CircularProgressIndicator());
              return _body(library);
            },
          ),
        ),
      ),
    );
  }

  Widget _body(ProjectLibrary library) {
    final l = context.l10n;
    final theme = Theme.of(context);
    final pinned = ref.watch(settingsProvider.select((s) => s.pinnedProjects));
    final query = _find.text.trim();
    final all = library.projects;
    final missing = [
      for (final e in all)
        if (!e.exists && e.recent != null) e.path,
    ];
    // The folder shown may be gone (renamed, deleted).
    if (_folder.isNotEmpty && !library.folders.contains(_folder)) _folder = _lastFolder = '';
    final folders = _tab == ProjectsTab.folders && query.isEmpty && library.root != null;
    final narrow = _narrow(context);
    final orderNames = {
      ProjectOrder.recent: l.projectsOrderRecent,
      ProjectOrder.modified: l.projectsOrderModified,
      ProjectOrder.name: l.projectsOrderName,
      ProjectOrder.size: l.projectsOrderSize,
    };
    final Widget content;
    if (query.isNotEmpty) {
      content = _items(
        library,
        projects: sortProjects(findProjects(all, query), _order, pinned: pinned, reverse: _reverse),
      );
    } else {
      content = switch (_tab) {
        ProjectsTab.recent => _recentTab(library, pinned),
        ProjectsTab.folders when library.root != null => _folderTab(library, pinned),
        _ => _items(
          library,
          projects: sortProjects(all, _order, pinned: pinned, reverse: _reverse),
        ),
      };
    }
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
                    final found = sortProjects(
                      findProjects(all, _find.text),
                      _order,
                      pinned: pinned,
                      reverse: _reverse,
                    );
                    final first = found.where((e) => e.exists).firstOrNull;
                    if (first != null) _choose((path: first.path, browse: false));
                  },
                ),
              ),
              // One menu as Explorer's: what by, then up or down.
              if (_tab != ProjectsTab.recent || query.isNotEmpty)
                MenuAnchor(
                  menuChildren: [
                    for (final o in const [
                      ProjectOrder.name,
                      ProjectOrder.modified,
                      ProjectOrder.recent,
                      ProjectOrder.size,
                    ])
                      MenuItemButton(
                        key: ValueKey('projects-sort-${o.name}'),
                        leadingIcon: Icon(o == _order ? Icons.check : null),
                        onPressed: () => _sortBy(o),
                        child: Text(orderNames[o]!),
                      ),
                    const Divider(height: 8),
                    MenuItemButton(
                      key: const ValueKey('projects-sort-up'),
                      leadingIcon: Icon(_descending ? null : Icons.check),
                      onPressed: () => _sortDown(false),
                      child: Text(l.projectsAscending),
                    ),
                    MenuItemButton(
                      key: const ValueKey('projects-sort-down'),
                      leadingIcon: Icon(_descending ? Icons.check : null),
                      onPressed: () => _sortDown(true),
                      child: Text(l.projectsDescending),
                    ),
                  ],
                  builder: (context, menu, _) => OutlinedButton.icon(
                    key: const ValueKey('projects-order'),
                    icon: Icon(_descending ? Icons.arrow_downward : Icons.arrow_upward, size: 18),
                    label: Text(narrow ? orderNames[_order]! : '${l.projectsOrder}: ${orderNames[_order]}'),
                    onPressed: () => menu.isOpen ? menu.close() : menu.open(),
                  ),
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
              if (folders && narrow)
                IconButton.outlined(
                  key: const ValueKey('projects-new-folder'),
                  tooltip: l.folderNew,
                  icon: const Icon(Icons.create_new_folder_outlined),
                  onPressed: () => _newFolder(library),
                )
              else if (folders)
                OutlinedButton.icon(
                  key: const ValueKey('projects-new-folder'),
                  icon: const Icon(Icons.create_new_folder_outlined),
                  label: Text(l.folderNew),
                  onPressed: () => _newFolder(library),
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
              if (query.isNotEmpty)
                Text(l.projectsShown(findProjects(all, query).length, all.length), style: theme.textTheme.bodySmall),
            ],
          ),
        ),
        if (folders) _breadcrumbs(library),
        if (folders)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              library.pathOf(_folder),
              key: const ValueKey('projects-folder-path'),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        Expanded(child: content),
      ],
    );
  }

  /// The pinned projects, then the ten opened last.
  Widget _recentTab(ProjectLibrary library, List<String> pinned) {
    final l = context.l10n;
    final pins = [for (final path in pinned) ?library.projects.where((e) => p.equals(e.path, path)).firstOrNull];
    final recent = [
      for (final e in sortProjects(library.projects, ProjectOrder.recent))
        if (e.recent != null && !pins.contains(e)) e,
    ].take(recentTabCount).toList();
    if (pins.isEmpty && recent.isEmpty) return _empty(l.projectsEmpty);
    return CustomScrollView(
      slivers: [
        if (pins.isNotEmpty) ...[_header(l.projectsPinned, Icons.push_pin), _sliver(library, projects: pins)],
        if (recent.isNotEmpty) ...[_header(l.projectsRecentOpened, Icons.history), _sliver(library, projects: recent)],
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
      ],
    );
  }

  /// The folders and projects of the folder shown.
  Widget _folderTab(ProjectLibrary library, List<String> pinned) {
    final folders = library.foldersIn(_folder);
    final projects = sortProjects(library.projectsIn(_folder), _order, pinned: pinned, reverse: _reverse);
    if (folders.isEmpty && projects.isEmpty) {
      return _empty(
        _folder.isEmpty && library.projects.isEmpty ? context.l10n.projectsEmpty : context.l10n.folderEmpty,
      );
    }
    return _items(library, folders: folders, projects: projects);
  }

  /// "Projects › a › b": each a way back, and a place to drop a project.
  Widget _breadcrumbs(ProjectLibrary library) {
    final l = context.l10n;
    final parts = _folder.isEmpty ? <String>[] : _folder.split('/');
    Widget crumb(String folder, String label, {required bool last}) => FolderDropTarget(
      library: library,
      folder: folder,
      onChanged: _reload,
      child: TextButton(
        key: ValueKey('crumb-${folder.isEmpty ? '/' : folder}'),
        onPressed: last ? null : () => _goTo(folder),
        child: Text(label),
      ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            IconButton(
              key: const ValueKey('folder-up'),
              tooltip: l.folderUp,
              icon: const Icon(Icons.arrow_upward),
              onPressed: _folder.isEmpty ? null : () => _goTo(parentOf(_folder)),
            ),
            Tooltip(
              // Where the projects folder is (the data folder may be the user's own).
              message: library.pathOf(_folder),
              child: crumb('', l.projectsWindowTitle, last: parts.isEmpty),
            ),
            for (final (i, name) in parts.indexed) ...[
              const Icon(Icons.chevron_right, size: 18),
              crumb(parts.take(i + 1).join('/'), name, last: i == parts.length - 1),
            ],
          ],
        ),
      ),
    );
  }

  Widget _empty(String text) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(text, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyLarge),
    ),
  );

  Widget _header(String text, IconData icon) => SliverPadding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    sliver: SliverToBoxAdapter(
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 8),
          Text(text, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    ),
  );

  /// Folders and projects as one scrolling grid or list.
  Widget _items(ProjectLibrary library, {List<String> folders = const [], required List<ProjectEntry> projects}) {
    if (folders.isEmpty && projects.isEmpty) return _empty(context.l10n.projectsNothingFound);
    return CustomScrollView(
      slivers: [_sliver(library, folders: folders, projects: projects)],
    );
  }

  Widget _sliver(ProjectLibrary library, {List<String> folders = const [], required List<ProjectEntry> projects}) {
    const width = 210.0;
    void open(ProjectEntry e) => _choose((path: e.path, browse: false));
    final count = folders.length + projects.length;
    Widget item(int i) {
      if (i < folders.length) {
        final f = folders[i];
        return FolderCard(
          library: library,
          folder: f,
          list: _list,
          width: width,
          onOpen: () => setState(() {
            _tabs.index = ProjectsTab.folders.index;
            _folder = _lastFolder = f;
          }),
          onChanged: _reload,
        );
      }
      final e = projects[i - folders.length];
      return _list
          ? ProjectRow(e, onOpen: () => open(e), onChanged: _reload, library: library)
          : ProjectCard(e, onOpen: () => open(e), onChanged: _reload, library: library, width: width);
    }

    return SliverPadding(
      padding: EdgeInsets.all(_list ? 0 : 16).copyWith(top: 8),
      sliver: _list
          ? SliverList.builder(itemCount: count, itemBuilder: (_, i) => item(i))
          : SliverGrid.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: width,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.58,
              ),
              itemCount: count,
              itemBuilder: (_, i) => item(i),
            ),
    );
  }
}

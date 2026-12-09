import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// What of the program's data the user may keep in a folder of their own
/// (Settings → About; the owner's wish of 2026-12-09: "choose what to move;
/// what is not chosen keeps working in the program's folder and goes with
/// the program"). Each group is entries of the data folder.
enum DataGroup {
  projects(['projects']),
  models(['models']),

  /// Fonts, languages, settings templates and the icon the user added.
  userFiles(['fonts', 'languages', 'settings_templates', 'icon']),

  /// What was translated and sent: the history, the chats, the exchange.
  history(['translator_history.json', 'screen_history.jsonl', 'sent_pictures', 'chats', 'exchange', 'usage.json']),
  settings(['settings.json*']),

  /// Logs, runs, reports, the cache and the copies kept for after a crash.
  service(['logs', 'runs', 'reports', 'cache', 'autosave', 'help', 'incognito', 'assets']);

  const DataGroup(this.entries);

  /// Names in the data folder; `*` at the end: any name starting so.
  final List<String> entries;

  bool holds(String name) => entries.any(
    (e) => e.endsWith('*') ? name.toLowerCase().startsWith(e.substring(0, e.length - 1)) : name.toLowerCase() == e,
  );

  /// The group of the entry [name]; null: one of no group (`crashes`, which
  /// the Windows runner writes in the standard folder, and the note).
  static DataGroup? of(String name) {
    for (final g in values) {
      if (g.holds(name)) return g;
    }
    return null;
  }

  static DataGroup? byName(String name) => values.asNameMap()[name];
}

/// Locations of everything the app writes. GUI and CLI share one data dir.
///
/// [root] is the program's own data folder; a group of [places] is in the
/// folder the user chose for it instead (each group its own, the owner's
/// wish of 2026-12-10: "a folder of my own for each group").
class AppPaths {
  AppPaths(
    String root, {
    String? standard,
    Map<DataGroup, String> places = const {},
    Map<DataGroup, String> unreachable = const {},
  }) : root = Directory(p.normalize(p.absolute(root))),
       places = Map.unmodifiable({for (final e in places.entries) e.key: p.normalize(p.absolute(e.value))}),
       unreachable = Map.unmodifiable(unreachable),
       // ignore: prefer_initializing_formals, a named parameter is not private
       _standard = standard;

  /// A Windows path as it is (tests on another system: not made absolute
  /// against this one's working folder).
  AppPaths._windows(String root, {this.places = const {}, this.unreachable = const {}})
    : root = Directory(Platform.isWindows ? p.normalize(p.absolute(root)) : root),
      _standard = root;

  static const dataDirEnv = 'CTS_DATA_DIR';
  static const windowsFolderName = 'ComicTranslateScreen';

  /// The note in the standard folder of the folders the user chose for the
  /// groups of the program's data ([DataGroup]).
  static const locationFileName = 'location.json';

  final Directory root;

  /// The folder the user chose for each group kept apart from [root].
  final Map<DataGroup, String> places;

  /// The groups kept apart.
  Set<DataGroup> get moved => places.keys.toSet();

  /// Whether some data are in a folder the user chose.
  bool get chosen => places.isNotEmpty;

  /// The folders the user chose, each once.
  Set<String> get folders => places.values.toSet();

  final String? _standard;

  /// The program's standard folder, which keeps the note of the chosen ones:
  /// `%LOCALAPPDATA%\ComicTranslateScreen` on Windows, the app's private
  /// folder on Android ([resolve]'s `standard`).
  String get standard => _standard ?? standardRoot();

  /// The groups whose chosen folder could not be used (a drive taken out;
  /// Android: no "All files access" any more, after the app was installed
  /// again), with that folder: they are in [root] meanwhile.
  final Map<DataGroup, String> unreachable;

  /// The folder the entry [name] is in: its group's chosen one, or [root].
  String folderOf(String name) {
    final group = DataGroup.of(name);
    return group == null ? root.path : folderOfGroup(group);
  }

  /// The folder the [group] is in.
  String folderOfGroup(DataGroup group) => places[group] ?? root.path;

  /// The entry [name] of the data, wherever it is.
  String entry(String name) => p.join(folderOf(name), name);

  Directory get logs => _dir('logs');
  Directory get runs => _dir('runs');
  Directory get models => _dir('models');
  Directory get reports => _dir('reports');
  Directory get cache => _dir('cache');

  /// Why the program closed last time: written by the Windows runner
  /// (`crash_guard.cpp`), read by [CrashRecords]. Always in [root].
  Directory get crashes => _dir('crashes');

  /// Font files the user added (Settings → Text).
  Directory get fonts => _dir('fonts');

  /// Projects saved on Android, where a file picker cannot give a path to
  /// keep saving into, and by default on Windows: the projects page shows
  /// this folder and its subfolders.
  Directory get projects => _dir('projects');

  /// The user's own languages of the program (`<code>.json`).
  Directory get languages => _dir('languages');

  /// Settings templates saved by the user (`*.ctssettings`).
  Directory get settingsTemplates => _dir('settings_templates');
  Directory get chats => _dir('chats');
  Directory get exchange => _dir('exchange');
  Directory get autosave => _dir('autosave');
  Directory get help => _dir('help');
  Directory get incognito => _dir('incognito');

  /// Files unpacked out of the program (the word list on Android).
  Directory get assets => _dir('assets');
  File get settingsFile => File(entry('settings.json'));

  /// The user's own program icon (Settings → General): the .ico Windows
  /// loads, and a PNG of it for the settings to show.
  File get customIcon => File(p.join(entry('icon'), 'custom.ico'));
  File get customIconPreview => File(p.join(entry('icon'), 'custom.png'));
  File get appLog => File(p.join(logs.path, 'app.jsonl'));

  /// The local usage counter of paid services ([UsageLog]).
  File get usageFile => File(entry('usage.json'));
  File get historyFile => File(entry('translator_history.json'));

  /// What the Screen Translator read and translated (one JSON line each).
  File get screenHistoryFile => File(entry('screen_history.jsonl'));

  Directory _dir(String name) => Directory(entry(name));

  /// Resolution order: explicit [override] (CLI `--data-dir`), the
  /// `CTS_DATA_DIR` environment variable, then the standard folder with the
  /// groups the note moved to the folder the user chose (when [usable]).
  ///
  /// The standard folder is [standard] when given (Android: the app's private
  /// folder from path_provider), else [standardRoot]: on Windows
  /// `%LOCALAPPDATA%\ComicTranslateScreen`, local, not roaming, because
  /// models are hundreds of megabytes.
  static AppPaths resolve({
    String? override,
    Map<String, String>? environment,
    bool? windows,
    String? standard,
    bool Function(String root)? usable,
  }) {
    final env = environment ?? Platform.environment;
    if (override != null && override.isNotEmpty) return AppPaths(override, standard: override);
    final fromEnv = env[dataDirEnv];
    if (fromEnv != null && fromEnv.isNotEmpty) return AppPaths(fromEnv, standard: fromEnv);
    final home = standard ?? standardRoot(environment: env, windows: windows);
    final note = readLocation(home);
    final ok = <DataGroup, String>{}, missing = <DataGroup, String>{};
    final canUse = usable ?? (String f) => Directory(f).existsSync();
    final checked = <String, bool>{};
    for (final e in note.places.entries) {
      (checked.putIfAbsent(e.value, () => canUse(e.value)) ? ok : missing)[e.key] = e.value;
    }
    if (standard == null && (windows ?? Platform.isWindows)) {
      return AppPaths._windows(
        home,
        places: {for (final e in ok.entries) e.key: p.normalize(e.value)},
        unreachable: missing,
      );
    }
    return AppPaths(home, standard: home, places: ok, unreachable: missing);
  }

  /// Whether files can be written in [root] (a probe file made and removed).
  static bool canWrite(String root) {
    try {
      final probe = File(p.join(root, '.cts_write_probe'))..writeAsStringSync('ok', flush: true);
      probe.deleteSync();
      return true;
    } on FileSystemException {
      return false;
    }
  }

  /// The platform's own data folder: `%LOCALAPPDATA%\ComicTranslateScreen`
  /// on Windows, `~/.comic_translate_screen` elsewhere (mobile platforms
  /// pass their folder as an override).
  static String standardRoot({Map<String, String>? environment, bool? windows}) {
    final env = environment ?? Platform.environment;
    if (windows ?? Platform.isWindows) {
      final local = env['LOCALAPPDATA'] ?? p.windows.join(env['USERPROFILE'] ?? '.', 'AppData', 'Local');
      return p.windows.join(local, windowsFolderName);
    }
    return p.join(env['HOME'] ?? '.', '.comic_translate_screen');
  }

  /// The note of the standard folder [standard]: the folder the user chose
  /// for each group kept apart, what is left to delete of a move
  /// ([DataLocation.cleanup]) and the copies of a move cut off
  /// ([DataLocation.pending]). Notes of before: one folder for all the
  /// groups listed (`root` + `groups`), or for all of them (`root` +
  /// `previous`, the folder still to be emptied).
  static DataLocation readLocation(String standard) {
    try {
      final file = File(p.join(standard, locationFileName));
      if (!file.existsSync()) return const DataLocation();
      final j = jsonDecode(file.readAsStringSync());
      if (j is! Map) return const DataLocation();
      final root = j['root'], groups = j['groups'], cleanup = j['cleanup'], previous = j['previous'];
      bool good(Object? f) => f is String && f.isNotEmpty && p.isAbsolute(f);
      final places = <DataGroup, String>{};
      if (groups is Map) {
        for (final e in groups.entries) {
          final g = DataGroup.byName('${e.key}');
          if (g != null && good(e.value)) places[g] = e.value as String;
        }
      } else if (good(root)) {
        final listed = groups is List ? {for (final g in groups.whereType<String>()) ?DataGroup.byName(g)} : null;
        for (final g in listed ?? DataGroup.values.toSet()) {
          places[g] = root as String;
        }
      }
      List<String> strings(Object? v) => v is List ? [...v.whereType<String>()] : const [];
      return DataLocation(
        places: places,
        cleanup: [...strings(cleanup), if (good(previous)) previous as String],
        pending: strings(j['pending']),
      );
    } on Object {
      return const DataLocation();
    }
  }

  /// Writes the note of [standard] whole at once (a file beside it, then
  /// renamed over it: a program stopped while writing leaves the old note or
  /// the new one, never half of one); with nothing to say it goes.
  static void writeLocation(
    String standard, {
    Map<DataGroup, String> places = const {},
    List<String> cleanup = const [],
    List<String> pending = const [],
  }) {
    final file = File(p.join(standard, locationFileName));
    if (places.isEmpty && cleanup.isEmpty && pending.isEmpty) {
      if (file.existsSync()) file.deleteSync();
      return;
    }
    file.parent.createSync(recursive: true);
    final part = File('${file.path}.part')
      ..writeAsStringSync(
        jsonEncode({
          if (places.isNotEmpty) 'groups': {for (final g in DataGroup.values) g.name: ?places[g]},
          if (cleanup.isNotEmpty) 'cleanup': cleanup,
          if (pending.isNotEmpty) 'pending': pending,
        }),
        flush: true,
      );
    part.renameSync(file.path);
  }

  /// Whether [root] is the default data folder of [resolve] (not one given
  /// by `CTS_DATA_DIR` or `--data-dir`) and not a link: the folder that is
  /// the program's alone.
  static bool isDefaultRoot(
    String root, {
    Map<String, String>? environment,
    bool Function(String path)? isLink,
    bool? windows,
  }) {
    final onWindows = windows ?? Platform.isWindows;
    final env = {...(environment ?? Platform.environment)}..remove(dataDirEnv);
    // The standard folder, not a chosen one: that is the user's, never deleted whole.
    final standard = standardRoot(environment: env, windows: onWindows);
    final ctx = onWindows ? p.windows : p.context;
    final link = isLink ?? FileSystemEntity.isLinkSync;
    return ctx.equals(ctx.normalize(root), ctx.normalize(standard)) && !link(root);
  }

  /// The user's home directory, masked in diagnostics.
  static String? homeDir({Map<String, String>? environment}) {
    final env = environment ?? Platform.environment;
    return env['USERPROFILE'] ?? env['HOME'];
  }
}

/// What [AppPaths.locationFileName] says.
class DataLocation {
  const DataLocation({this.places = const {}, this.cleanup = const [], this.pending = const []});

  /// The folder the user chose for each group kept apart.
  final Map<DataGroup, String> places;

  /// Entries a move copied elsewhere, still to be deleted (at the next
  /// start: the program used them until it closed).
  final List<String> cleanup;

  /// Copies a move was making when it was cut off (the program closed or
  /// the device went off): they go at the next start, the data stay where
  /// they were.
  final List<String> pending;
}

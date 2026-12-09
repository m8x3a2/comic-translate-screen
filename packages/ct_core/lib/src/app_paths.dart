import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;

/// Locations of everything the app writes. GUI and CLI share one data dir.
class AppPaths {
  AppPaths(String root, {this.chosen = false}) : root = Directory(p.normalize(p.absolute(root)));

  /// A Windows path as it is (tests on another system: not made absolute
  /// against this one's working folder).
  AppPaths._windows(String root)
    : root = Directory(Platform.isWindows ? p.normalize(p.absolute(root)) : root),
      chosen = false;

  static const dataDirEnv = 'CTS_DATA_DIR';
  static const windowsFolderName = 'ComicTranslateScreen';

  /// The note in the standard folder of the folder the user chose for the
  /// program's data (Settings → About, 2026-12-09: one folder of their own,
  /// seen in Explorer, for everything the program downloads and keeps).
  static const locationFileName = 'location.json';

  final Directory root;

  /// Whether [root] is the folder the user chose ([locationFileName]): the
  /// program's own like the standard one (its keys stay), but a folder of
  /// the user's that is never deleted whole.
  final bool chosen;

  Directory get logs => _dir('logs');
  Directory get runs => _dir('runs');
  Directory get models => _dir('models');
  Directory get reports => _dir('reports');
  Directory get cache => _dir('cache');

  /// Why the program closed last time: written by the Windows runner
  /// (`crash_guard.cpp`), read by [CrashRecords].
  Directory get crashes => _dir('crashes');

  /// Font files the user added (Settings → Text).
  Directory get fonts => _dir('fonts');

  /// Projects saved on Android, where a file picker cannot give a path to
  /// keep saving into: the program's own folder (the recent projects list
  /// them).
  Directory get projects => _dir('projects');

  /// The user's own languages of the program (`<code>.json`).
  Directory get languages => _dir('languages');

  /// Settings templates saved by the user (`*.ctssettings`).
  Directory get settingsTemplates => _dir('settings_templates');
  File get settingsFile => File(p.join(root.path, 'settings.json'));

  /// The user's own program icon (Settings → General): the .ico Windows
  /// loads, and a PNG of it for the settings to show.
  File get customIcon => File(p.join(root.path, 'icon', 'custom.ico'));
  File get customIconPreview => File(p.join(root.path, 'icon', 'custom.png'));
  File get appLog => File(p.join(logs.path, 'app.jsonl'));

  /// The local usage counter of paid services ([UsageLog]).
  File get usageFile => File(p.join(root.path, 'usage.json'));
  File get historyFile => File(p.join(root.path, 'translator_history.json'));

  /// What the Screen Translator read and translated (one JSON line each).
  File get screenHistoryFile => File(p.join(root.path, 'screen_history.jsonl'));

  Directory _dir(String name) => Directory(p.join(root.path, name));

  /// Resolution order: explicit [override] (CLI `--data-dir`), the
  /// `CTS_DATA_DIR` environment variable, then the platform default.
  ///
  /// On Windows the default is `%LOCALAPPDATA%\ComicTranslateScreen`: local,
  /// not roaming, because models are hundreds of megabytes. Mobile platforms
  /// pass an override obtained from path_provider.
  static AppPaths resolve({String? override, Map<String, String>? environment, bool? windows}) {
    final env = environment ?? Platform.environment;
    if (override != null && override.isNotEmpty) return AppPaths(override);
    final fromEnv = env[dataDirEnv];
    if (fromEnv != null && fromEnv.isNotEmpty) return AppPaths(fromEnv);
    final standard = standardRoot(environment: env, windows: windows);
    final chosen = readLocation(standard).root;
    if (chosen != null) return AppPaths(chosen, chosen: true);
    return (windows ?? Platform.isWindows) ? AppPaths._windows(standard) : AppPaths(standard);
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

  /// The note of the chosen folder in the standard folder [standard]: the
  /// chosen folder ([DataLocation.root], only when it is there: a drive
  /// taken out leaves the standard folder) and the folder the data came
  /// from, still to be emptied ([DataLocation.previous]).
  static DataLocation readLocation(String standard) {
    try {
      final file = File(p.join(standard, locationFileName));
      if (!file.existsSync()) return const DataLocation();
      final j = jsonDecode(file.readAsStringSync());
      if (j is! Map) return const DataLocation();
      final root = j['root'], previous = j['previous'];
      return DataLocation(
        root: root is String && root.isNotEmpty && p.isAbsolute(root) && Directory(root).existsSync() ? root : null,
        previous: previous is String && previous.isNotEmpty ? previous : null,
      );
    } on Object {
      return const DataLocation();
    }
  }

  /// Writes the note of [standard]: [root] null (the standard folder
  /// itself) with nothing [previous] removes it.
  static void writeLocation(String standard, {String? root, String? previous}) {
    final file = File(p.join(standard, locationFileName));
    if (root == null && previous == null) {
      if (file.existsSync()) file.deleteSync();
      return;
    }
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(jsonEncode({'root': ?root, 'previous': ?previous}));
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
  const DataLocation({this.root, this.previous});

  /// The folder the user chose; null: the standard one.
  final String? root;

  /// The folder the data were copied from, its program entries still to go.
  final String? previous;
}

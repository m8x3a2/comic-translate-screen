/// Fonts offered for the translation: the bundled lettering font, common
/// Windows fonts that are installed, fonts the user added (copied into the
/// program's `fonts` folder, original `settings_page.import_font`), and font
/// files picked for one bubble.
library;

import 'dart:io';

import 'package:ct_core/ct_core.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;

import '../../render/bundled_fonts.dart';
import '../../render/font_catalog.dart';
import '../../render/text_renderer.dart';
import '../../services/font_download.dart';
import '../../state/app_state.dart';

/// Family → font file in the Windows font folder.
const _windowsFonts = {
  'Comic Sans MS': 'comic.ttf',
  'Segoe Print': 'segoepr.ttf',
  'Segoe UI': 'segoeui.ttf',
  'Arial': 'arial.ttf',
  'Arial Black': 'ariblk.ttf',
  'Calibri': 'calibri.ttf',
  'Candara': 'candara.ttf',
  'Georgia': 'georgia.ttf',
  'Impact': 'impact.ttf',
  'Tahoma': 'tahoma.ttf',
  'Times New Roman': 'times.ttf',
  'Trebuchet MS': 'trebuc.ttf',
  'Verdana': 'verdana.ttf',
  'Courier New': 'cour.ttf',
  'Yu Gothic': 'YuGothR.ttc',
  'Microsoft YaHei': 'msyh.ttc',
  'Malgun Gothic': 'malgun.ttf',
};

List<String>? _installed;

/// Families to choose from: the bundled fonts (the default first), then
/// common Windows fonts that are installed.
List<String> availableFonts() => _installed ??= [
  bundledFonts.first.family,
  // The system's own font (the owner likes it: 2026-12-05).
  systemFontSetting,
  for (final f in bundledFonts.skip(1)) f.family,
  if (Platform.isWindows)
    for (final e in _windowsFonts.entries)
      if (File(p.join(Platform.environment['WINDIR'] ?? r'C:\Windows', 'Fonts', e.value)).existsSync()) e.key,
];

/// Every font that can be chosen, as settings ('' the default one), with
/// the fonts the user [added]: what "match the original's font" picks from
/// (through a set of fonts: [fontsToMatch]).
List<String> matchableFonts(List<String> added) => ['', ...availableFonts().skip(1), ...added];

/// The fonts the set [setId] of [s] picks from.
List<String> fontsOfSet(AppSettings s, String setId, List<String> added) =>
    fontsToMatch(s.fontSets, setId, matchableFonts(added));

/// A short name for a font setting (a file shows its name).
String fontLabel(String setting) {
  if (setting.isEmpty) return defaultFontFamily;
  if (setting == systemFontSetting) return systemFontName;
  final lower = setting.toLowerCase();
  if (lower.endsWith('.ttf') || lower.endsWith('.otf') || lower.endsWith('.ttc')) {
    return p.basenameWithoutExtension(setting);
  }
  return setting;
}

const fontExtensions = ['ttf', 'otf', 'ttc'];

/// The fonts the user added, as file paths.
final addedFontsProvider = NotifierProvider<AddedFonts, List<String>>(AddedFonts.new);

class AddedFonts extends Notifier<List<String>> {
  Directory get _dir => ref.read(servicesProvider).paths.fonts;

  @override
  List<String> build() {
    final dir = _dir;
    if (!dir.existsSync()) return const [];
    return [
      for (final f in dir.listSync().whereType<File>())
        if (isFontFile(f.path)) f.path,
    ]..sort((a, b) => p.basename(a).toLowerCase().compareTo(p.basename(b).toLowerCase()));
  }

  /// Copies [files] into the fonts folder; returns the added fonts.
  Future<List<String>> add(List<String> files) async {
    final dir = _dir..createSync(recursive: true);
    final added = <String>[];
    for (final file in files.where(isFontFile)) {
      final target = p.join(dir.path, p.basename(file));
      if (!p.equals(file, target)) await File(file).copy(target);
      added.add(target);
    }
    ref.read(servicesProvider).appLog.info('fonts_added', {'count': added.length});
    state = build();
    return added;
  }

  /// Deletes the font file [path]; false when the system keeps it (another
  /// program reading it, an antivirus): then nothing changes and the user is
  /// told. The program itself reads a font to the end at once and keeps no
  /// file open (2026-12-06: the file "in use" on Windows was a widget test's
  /// read stopped midway, not the program).
  bool remove(String path) {
    final f = File(path);
    try {
      if (f.existsSync()) deleteFontFile(f);
    } on FileSystemException catch (e) {
      ref.read(servicesProvider).appLog.warn('font_delete_failed', {'error': e.osError?.message ?? e.message});
      return false;
    }
    state = build();
    return true;
  }

  /// How a font file is deleted (tests: a file in use).
  @visibleForTesting
  static void Function(File file) deleteFontFile = _delete;

  static void _delete(File file) => file.deleteSync();

  /// The file of [font] in the fonts folder once it is downloaded.
  String? fileOf(CatalogFont font) {
    final path = p.join(_dir.path, font.fileName);
    return state.any((f) => p.equals(f, path)) ? path : null;
  }

  /// Downloads [font] (see [downloadCatalogFont]); its file.
  Future<String> download(CatalogFont font, {void Function(int received)? onBytes, bool Function()? stop}) async {
    final file = await downloadCatalogFont(font, _dir, onBytes: onBytes, stop: stop);
    ref.read(servicesProvider).appLog.info('font_downloaded', {'font': font.family, 'bytes': font.size});
    state = build();
    return file.path;
  }
}

/// The catalog fonts being downloaded: family → the part received (0..1).
final fontDownloadsProvider = NotifierProvider<FontDownloads, Map<String, double>>(FontDownloads.new);

class FontDownloads extends Notifier<Map<String, double>> {
  @override
  Map<String, double> build() => const {};

  /// Downloads [font] unless it is being downloaded; its file (null: it
  /// was already being downloaded). Throws [FontDownloadException].
  Future<String?> start(CatalogFont font) async {
    if (state.containsKey(font.family)) return null;
    state = {...state, font.family: 0};
    try {
      return await ref
          .read(addedFontsProvider.notifier)
          .download(font, onBytes: (n) => state = {...state, font.family: n / font.size});
    } finally {
      state = {...state}..remove(font.family);
    }
  }
}

/// The family Flutter draws a font setting with (a file loaded once; the
/// default font when it cannot be read).
final fontFamilyOfProvider = FutureProvider.family<String, String>((ref, setting) async {
  try {
    return await resolveFontFamily(setting);
  } on Object {
    return defaultFontFamily;
  }
});

/// What [setting] suits (a catalog font by its file, the program's and
/// Windows fonts by name; else [FontKind.own]).
/// The system font's name in the lists ("System font"; set by the app
/// for its language).
String systemFontName = 'System font';

FontKind fontKindOf(String setting) {
  if (setting.isEmpty) return FontKind.speech;
  if (setting == systemFontSetting) return FontKind.captions;
  final file = p.basename(setting);
  if (isFontFile(setting)) {
    // A catalog font downloaded before it came with the program.
    if (bundledFont(p.basenameWithoutExtension(file)) case final b?) return fontKinds[b.family] ?? FontKind.own;
    return catalogFontOfFile(file)?.kind ?? FontKind.own;
  }
  return fontKinds[setting] ?? FontKind.own;
}

/// Megabytes, one digit after the point below 10 ("0.4", "4.6", "21").
String megabytes(int bytes) {
  final mb = bytes / (1024 * 1024);
  return mb.toStringAsFixed(mb < 10 ? 1 : 0);
}

/// [fonts] with the starred ones ([favorites], in their order) first.
List<String> favoritesFirst(Iterable<String> fonts, List<String> favorites) {
  final all = fonts.toList();
  return [
    for (final f in favorites)
      if (all.contains(f)) f,
    for (final f in all)
      if (!favorites.contains(f)) f,
  ];
}

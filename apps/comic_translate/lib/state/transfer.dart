/// "Export and import" (Settings): settings, own servers, API keys and chat
/// site recipes in one file, each part chosen when it is made and when it is
/// read, to move them to another device or a new build and to share them.
/// The keys only ever go locked with a password (AES-256-GCM, the key from
/// the password by PBKDF2-HMAC-SHA256, as the chat library); a file without
/// them can be shared as it is. Reading it applies everything chosen or
/// nothing: the keys and recipes first, the settings last, and what was
/// changed is put back when a step fails. What belongs to the device itself
/// never travels: the models folder, the graphics card, recent projects,
/// the phone's layout. New in this project.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:ct_core/ct_core.dart';
import 'package:cryptography/cryptography.dart';
import 'package:path/path.dart' as p;

import '../web_chat/web_chat_host.dart' show WebChatHost;
import 'settings_reset.dart';

const transferExtension = '.ctssettings';

/// The backups of the build before (af5b37c): read too.
const legacyBackupExtension = '.ctsbackup';
const _legacyFormat = 'cts-backup';
const _format = 'cts-settings';
const _iterations = 600000;

/// What a file may carry.
enum TransferPart {
  /// The comics: reading, translating, cleaning, text, enlarging, export,
  /// the exchange with a chat, the languages and the chosen models.
  comic,

  /// The Screen Translator's own settings.
  screen,

  /// Own servers (connections), request templates and prompt presets.
  servers,

  /// The API keys (locked with a password).
  keys,

  /// The sign-ins to chat sites the user chose: cookies and local storage
  /// of the program's browser (locked with the password with the keys;
  /// never in a file "to give to someone else").
  signIns,

  /// The chat site recipes of the recipes folder and the own recipe files.
  recipes,

  /// The interface and the keyboard keys.
  interface,
}

/// The file is not one of these (or it is damaged).
class TransferFormatException implements Exception {
  const TransferFormatException();
}

/// The password does not open the keys.
class TransferPasswordException implements Exception {
  const TransferPasswordException();
}

/// A file read: what it carries.
class TransferPackage {
  const TransferPackage({
    required this.parts,
    required this.settings,
    this.recipes = const {},
    this.keys,
    this.program = '',
    this.legacy,
  });

  /// A backup of the build before (`.ctsbackup`, `cts-backup`): everything
  /// in it, settings included, is locked with the password; [settings] are
  /// the defaults until it is opened ([unlockTransfer]).
  final String? legacy;

  /// Its settings and keys can only be read with the password.
  bool get locked => legacy != null || keys != null;

  final Set<TransferPart> parts;

  /// The settings (only the [parts] mean anything).
  final AppSettings settings;

  /// Recipe files: name → text.
  final Map<String, String> recipes;

  /// The keys, locked (null: none).
  final Map<String, Object?>? keys;

  /// The program that made it.
  final String program;
}

final _cipher = AesGcm.with256bits();

Future<SecretKey> _derive(String password, List<int> salt, int iterations) => Isolate.run(
  () => Pbkdf2.hmacSha256(iterations: iterations, bits: 256).deriveKeyFromPassword(password: password, nonce: salt),
);

/// The plugins whose settings carry an own recipe file.
const _recipePlugins = {'web_chat', 'web_chat_ocr'};
const _recipeFileKey = 'recipe_file';

/// The library entry beside it (`libraryRecipeKey` of recipe_library.dart).
const _libraryRecipeKey = 'library_recipe';

/// Every own recipe file [s] names, with the part it belongs to: the chat
/// site plugins of the comics, the screen's OCR and the screen's translator.
List<(TransferPart, String)> recipeFilesOf(AppSettings s) => [
  for (final id in _recipePlugins) ?_named(TransferPart.comic, s.plugins[id]),
  for (final id in _recipePlugins) ?_named(TransferPart.screen, s.screenTool.ocr?.values[id]),
  for (final id in _recipePlugins) ?_named(TransferPart.screen, s.screenTool.translatorValues[id]),
  // The saved translation profiles' (they go with the comics' part): a file
  // only a profile names goes too, or the profile would come without it.
  for (final p in s.translationProfiles) ...[
    if (_recipePlugins.contains(p.translator)) ?_named(TransferPart.comic, p.translatorValues),
    if (_recipePlugins.contains(p.ocr)) ?_named(TransferPart.comic, p.ocrValues),
  ],
];

(TransferPart, String)? _named(TransferPart part, Map<String, Object?>? config) {
  final file = config?[_recipeFileKey];
  return file is String && file.trim().isNotEmpty ? (part, file) : null;
}

/// [s] with every own recipe file of [parts] named as [to] tells (a name
/// stays when [to] gives it back): of the comics' plugins, the screen's OCR
/// and the screen's translator.
void mapRecipeFiles(AppSettings s, Set<TransferPart> parts, String Function(String file) to) {
  String? mapped(Map<String, Object?>? config) {
    final file = config?[_recipeFileKey];
    return file is String && file.trim().isNotEmpty ? to(file) : null;
  }

  // A recipe file that does not come along: its library entry is not named
  // either (another library may have an entry of that id, another recipe).
  Map<String, Object?> withFile(Map<String, Object?> config, String file) => {
    ...config,
    _recipeFileKey: file,
    if (file.isEmpty) _libraryRecipeKey: '',
  };
  if (parts.contains(TransferPart.comic)) {
    for (final id in _recipePlugins) {
      final config = s.plugins[id];
      final next = mapped(config);
      if (config != null && next != null) s.plugins[id] = withFile(config, next);
    }
  }
  if (!parts.contains(TransferPart.screen)) return;
  final tool = s.screenTool;
  final ocr = tool.ocr;
  Map<String, Map<String, Object?>> remap(Map<String, Map<String, Object?>> all) => {
    for (final e in all.entries)
      e.key: _recipePlugins.contains(e.key) && mapped(e.value) != null ? withFile(e.value, mapped(e.value)!) : e.value,
  };
  s.screenTool = tool.copyWith(
    ocr: ocr?.copyWith(values: remap(ocr.values)),
    translatorValues: remap(tool.translatorValues),
  );
}

/// [profiles] with each own recipe file named as [to] tells (as
/// [mapRecipeFiles] does for the plugins): a file that does not come along
/// names no library entry either. Only profiles that go out or come in:
/// those that stay keep their files.
List<TranslationProfile> mapProfileRecipeFiles(List<TranslationProfile> profiles, String Function(String file) to) {
  Map<String, Object?>? mapped(String plugin, Map<String, Object?> values) {
    final file = values[_recipeFileKey];
    if (!_recipePlugins.contains(plugin) || file is! String || file.trim().isEmpty) return null;
    final next = to(file);
    return {...values, _recipeFileKey: next, if (next.isEmpty) _libraryRecipeKey: ''};
  }

  return [
    for (final p in profiles)
      p.withValues(translator: mapped(p.translator, p.translatorValues), ocr: mapped(p.ocr, p.ocrValues)),
  ];
}

/// The fields of [parts] in [s] made as in [from] (the keys and recipes are
/// not settings: they are written apart).
void copyTransferParts(AppSettings s, AppSettings from, PluginRegistry registry, Set<TransferPart> parts) {
  if (parts.contains(TransferPart.comic)) {
    // The reading part of the comics also holds the screen's own reading
    // fields: they stay as they were unless the screen is chosen too.
    final screen = (s.screenDetector, s.screenTextPrep, s.screenReadLevel);
    for (final part in const [
      SettingsPart.translator,
      SettingsPart.exchange,
      SettingsPart.ocr,
      SettingsPart.cleaning,
      SettingsPart.text,
      SettingsPart.upscale,
      SettingsPart.export,
    ]) {
      copySettingsPart(s, from, registry, part);
    }
    s
      // The translation profiles: a translator and a reader each, so with
      // the comics' translating and reading; those here of other names stay.
      ..translationProfiles = [
        for (final p in s.translationProfiles)
          if (!from.translationProfiles.any((x) => x.name == p.name)) p,
        ...from.translationProfiles,
      ]
      ..emptyFrames = from.emptyFrames
      ..rememberPages = from.rememberPages
      ..levelAuto = from.levelAuto
      ..screenDetector = screen.$1
      ..screenTextPrep = screen.$2
      ..screenReadLevel = screen.$3;
  }
  if (parts.contains(TransferPart.screen)) {
    s
      ..screenTool = from.screenTool
      ..screenDetector = from.screenDetector
      ..screenTextPrep = from.screenTextPrep
      ..screenReadLevel = from.screenReadLevel;
  }
  if (parts.contains(TransferPart.servers)) {
    s.plugins.removeWhere((id, _) => id.startsWith(AppSettings.ownServerStoragePrefix));
    for (final e in from.plugins.entries) {
      if (e.key.startsWith(AppSettings.ownServerStoragePrefix)) s.plugins[e.key] = {...e.value};
    }
    s.ownServerNames
      ..clear()
      ..addAll(from.ownServerNames);
    s.requestTemplates
      ..clear()
      ..addAll(from.requestTemplates);
    s.modelPromptPresets
      ..clear()
      ..addAll(from.modelPromptPresets);
    s.ownServerKeys
      ..clear()
      ..addAll(from.ownServerKeys);
    s
      ..ownServerProfile = from.ownServerProfile
      ..ownServersByName = from.ownServersByName
      ..ownServerOcrProfile = from.ownServerOcrProfile;
  }
  if (parts.contains(TransferPart.interface)) {
    copySettingsPart(s, from, registry, SettingsPart.general);
    copySettingsPart(s, from, registry, SettingsPart.keys);
  }
}

/// The secrets' entry of the sign-in to [site] (its text: `WebSession.toExportText`).
const signInSecretPrefix = 'signin:';

/// Whether [parts] need the password (the keys, the sign-ins).
bool transferLocked(Set<TransferPart> parts) =>
    parts.contains(TransferPart.keys) || parts.contains(TransferPart.signIns);

/// The text of a file carrying [parts] of [settings]: with [secrets] (the
/// keys, and the sign-ins under [signInSecretPrefix]) locked by [password]
/// when [TransferPart.keys] or [TransferPart.signIns] is among them, and
/// [recipes].
Future<String> encodeTransfer({
  required AppSettings settings,
  required Set<TransferPart> parts,
  required PluginRegistry registry,
  Map<String, String> secrets = const {},
  Map<String, String> recipes = const {},
  String password = '',
  String program = '',
  bool share = false,
  int iterations = _iterations,
}) async {
  final out = AppSettings();
  copyTransferParts(out, deepCopySettings(settings), registry, parts);
  // An own recipe file goes by its name only (its folder is this device's):
  // the comics' and the screen's alike.
  mapRecipeFiles(out, parts, (file) => parts.contains(TransferPart.recipes) ? p.basename(file) : '');
  // The profiles' recipe files too: never this device's path (its user's
  // name may be in it), the file's name only when the recipes go.
  out.translationProfiles = mapProfileRecipeFiles(
    out.translationProfiles,
    (file) => parts.contains(TransferPart.recipes) ? p.basename(file) : '',
  );
  Map<String, Object?>? keys;
  if (share && parts.contains(TransferPart.signIns)) throw ArgumentError('sign-ins never go to someone else');
  if (transferLocked(parts)) {
    if (password.isEmpty) throw ArgumentError('the keys go only with a password');
    secrets = {
      for (final e in secrets.entries)
        if (e.key.startsWith(signInSecretPrefix) ? parts.contains(TransferPart.signIns) : parts.contains(TransferPart.keys))
          e.key: e.value,
    };
    final salt = SecretKeyData.random(length: 16).bytes;
    final key = await _derive(password, salt, iterations);
    final box = await _cipher.encrypt(utf8.encode(jsonEncode(secrets)), secretKey: key);
    keys = {
      'kdf': 'pbkdf2-hmac-sha256',
      'iterations': iterations,
      'salt': base64Encode(salt),
      'cipher': 'aes-256-gcm',
      'nonce': base64Encode(box.nonce),
      'mac': base64Encode(box.mac.bytes),
      'data': base64Encode(box.cipherText),
    };
  }
  return const JsonEncoder.withIndent('  ').convert({
    'format': _format,
    'version': 1,
    if (program.isNotEmpty) 'program': program,
    'parts': [
      for (final part in TransferPart.values)
        if (parts.contains(part)) part.name,
    ],
    // "To share": every address in the settings and the recipes without its
    // user, fragment and query values other than numbers (a private
    // parameter of an own server stays home; udm=50 goes).
    'settings': share ? shareSafe(out.toJson()) : out.toJson(),
    if (parts.contains(TransferPart.recipes)) 'recipes': share ? shareSafeRecipes(recipes) : recipes,
    'keys': ?keys,
  });
}

/// [json] with every web address in its texts made safe to give away: no
/// user, fragment or query, but the parameters known to be public
/// ([WebChatHost.publicParameters], `udm=50` of Google). The same policy as
/// the package for an AI.
Object? shareSafe(Object? json) => WebChatHost.safeRecipe(json, keep: WebChatHost.publicParameters);

/// A recipe file that cannot be given away safely: it does not read as JSON,
/// so its addresses cannot be told apart.
class TransferShareException implements Exception {
  const TransferShareException(this.files);

  final List<String> files;

  @override
  String toString() => 'not JSON, so not made safe to give away: ${files.join(', ')}';
}

/// The recipe files ([recipes], name → text) made safe to give away: each
/// read as JSON, its addresses made safe ([shareSafe]) after decoding (an
/// escaped `https:\/\/…` too), written again. A file that does not read
/// throws [TransferShareException].
Map<String, String> shareSafeRecipes(Map<String, String> recipes) {
  final bad = <String>[];
  final out = <String, String>{};
  for (final e in recipes.entries) {
    try {
      out[e.key] = const JsonEncoder.withIndent('  ').convert(shareSafe(jsonDecode(e.value)));
    } on FormatException {
      bad.add(e.key);
    }
  }
  if (bad.isNotEmpty) throw TransferShareException(bad);
  return out;
}

/// What the file [text] carries (the keys still locked).
TransferPackage decodeTransfer(String text) {
  try {
    final file = (jsonDecode(text) as Map).cast<String, Object?>();
    if (file['format'] == _legacyFormat && file['version'] == 1 && file['data'] is String) {
      return TransferPackage(
        parts: const {
          TransferPart.comic,
          TransferPart.screen,
          TransferPart.servers,
          TransferPart.keys,
          TransferPart.interface,
        },
        settings: AppSettings(),
        program: file['program'] as String? ?? '',
        legacy: text,
      );
    }
    if (file['format'] != _format || file['version'] != 1) throw const TransferFormatException();
    final parts = {
      for (final name in (file['parts']! as List).whereType<String>())
        ?TransferPart.values.where((x) => x.name == name).firstOrNull,
    };
    final keys = file['keys'];
    if (transferLocked(parts) && keys is! Map) throw const TransferFormatException();
    return TransferPackage(
      parts: parts,
      settings: AppSettings.fromJson((file['settings']! as Map).cast<String, Object?>()),
      recipes: {
        for (final e in ((file['recipes'] as Map?) ?? const {}).entries)
          if (e.key is String && e.value is String && _safeName(e.key as String)) e.key as String: e.value as String,
      },
      keys: keys is Map ? keys.cast<String, Object?>() : null,
      program: file['program'] as String? ?? '',
    );
  } on TransferFormatException {
    rethrow;
  } on Object {
    throw const TransferFormatException();
  }
}

/// A recipe's name as a file of the recipes folder (no folders, nothing odd).
bool _safeName(String name) =>
    name.isNotEmpty && name.length <= 120 && p.basename(name) == name && RegExp(r'^[\w .()-]+$').hasMatch(name);

/// What [package] keeps under its password, opened with [password]: the
/// keys, and for a backup of the build before its settings too.
Future<({TransferPackage package, Map<String, String> secrets})> unlockTransfer(
  TransferPackage package,
  String password,
) async {
  final legacy = package.legacy;
  if (legacy != null) {
    final file = (jsonDecode(legacy) as Map).cast<String, Object?>();
    final plain = await _open(file, password);
    try {
      final content = (jsonDecode(plain) as Map).cast<String, Object?>();
      return (
        package: TransferPackage(
          parts: package.parts,
          settings: AppSettings.fromJson((content['settings']! as Map).cast<String, Object?>()),
          program: package.program,
        ),
        secrets: _strings(content['secrets']),
      );
    } on Object {
      throw const TransferFormatException();
    }
  }
  final box = package.keys;
  if (box == null) return (package: package, secrets: const <String, String>{});
  final plain = await _open(box, password);
  try {
    return (package: package, secrets: _strings(jsonDecode(plain)));
  } on Object {
    throw const TransferFormatException();
  }
}

/// The keys of [package], opened with [password].
Future<Map<String, String>> openTransferKeys(TransferPackage package, String password) async =>
    (await unlockTransfer(package, password)).secrets;

Map<String, String> _strings(Object? map) => {
  for (final e in (map! as Map).entries)
    if (e.key is String && e.value is String) e.key as String: e.value as String,
};

/// The text locked in [box] (salt, nonce, mac, data, iterations).
Future<String> _open(Map<String, Object?> box, String password) async {
  final List<int> salt, nonce, mac, data;
  final int iterations;
  try {
    if (box['cipher'] != 'aes-256-gcm') throw const TransferFormatException();
    salt = base64Decode(box['salt']! as String);
    nonce = base64Decode(box['nonce']! as String);
    mac = base64Decode(box['mac']! as String);
    data = base64Decode(box['data']! as String);
    iterations = (box['iterations']! as num).toInt();
  } on Object {
    throw const TransferFormatException();
  }
  if (iterations < 10000 || iterations > 10000000) throw const TransferFormatException();
  final key = await _derive(password, salt, iterations);
  try {
    return utf8.decode(
      await _cipher.decrypt(
        SecretBox(data, nonce: nonce, mac: Mac(mac)),
        secretKey: key,
      ),
    );
  } on SecretBoxAuthenticationError {
    throw const TransferPasswordException();
  } on FormatException {
    throw const TransferFormatException();
  }
}

/// [s] copied through JSON: nothing of it shared.
AppSettings deepCopySettings(AppSettings s) =>
    AppSettings.fromJson((jsonDecode(jsonEncode(s.toJson())) as Map).cast<String, Object?>());

/// Every secret of [store] (the API keys and the own servers' keys).
Future<Map<String, String>> readAllSecrets(SecretStore store) async => {
  for (final key in await store.keys()) key: ?await store.read(key),
};

/// The recipe files to carry: those of [recipesDir], every recipe of the
/// [library] of chat sites (`web_chat/library`: the ones not chosen now too)
/// and the own recipe files [settings] name.
Future<Map<String, String>> readRecipes(Directory recipesDir, AppSettings settings, {Directory? library}) async {
  final out = <String, String>{};
  for (final dir in [recipesDir, ?library]) {
    if (!dir.existsSync()) continue;
    for (final f in dir.listSync().whereType<File>()) {
      if (f.path.endsWith(webRecipeExtension)) out[p.basename(f.path)] = await f.readAsString();
    }
  }
  for (final (_, file) in recipeFilesOf(settings)) {
    if (File(file).existsSync()) out[p.basename(file)] = await File(file).readAsString();
  }
  // The library's sites (names and addresses), with its recipes.
  final sites = library == null ? null : File(p.join(library.path, 'my_sites.json'));
  if (sites != null && sites.existsSync()) out['my_sites.json'] = await sites.readAsString();
  return out;
}

/// The settings [current] with [parts] of [package] in them; an own recipe
/// file named in them points into [recipesDir] when it came with the file.
AppSettings settingsWithTransfer(
  AppSettings current,
  TransferPackage package,
  Set<TransferPart> parts,
  PluginRegistry registry,
  Directory recipesDir,
) {
  // A copy that shares nothing with [current] (nested maps included).
  final next = deepCopySettings(current);
  final chosen = parts.intersection(package.parts);
  String here(String name) =>
      chosen.contains(TransferPart.recipes) && package.recipes.containsKey(name) ? p.join(recipesDir.path, name) : '';
  // The profiles that come point at the recipe files here before they join
  // those of this device (which keep theirs).
  final incoming = deepCopySettings(package.settings)
    ..translationProfiles = mapProfileRecipeFiles(package.settings.translationProfiles, here);
  copyTransferParts(next, incoming, registry, chosen);
  // The own recipe files of the parts that came (the comics' chat site
  // plugins, the screen's OCR and translator) point here; no other part's is
  // touched.
  mapRecipeFiles(next, chosen, here);
  return next;
}

/// Putting back what an import changed did not work for all of it: the
/// keys and recipe files named are as the file made them, or deleted.
class TransferRollbackException implements Exception {
  const TransferRollbackException(this.cause, {required this.keys, required this.recipes});

  /// Why the import stopped.
  final Object cause;

  /// Keys and recipe files that could not be put back.
  final List<String> keys;
  final List<String> recipes;

  @override
  String toString() =>
      'the import stopped ($cause), and putting back did not work for: '
      '${[...keys.map((k) => 'key $k'), ...recipes.map((r) => 'recipe $r')].join(', ')}';
}

/// Applies an import, all of it or none: [secrets] and [recipes] (into
/// [recipesDir]) first, then [next] through [saveSettings]. When a step
/// fails, what was written is put back (the settings were not touched) and
/// the error is thrown again; when putting back fails too, a
/// [TransferRollbackException] tells what is left changed.
Future<void> applyTransfer({
  required AppSettings next,
  required Future<void> Function(AppSettings settings) saveSettings,
  required SecretStore store,
  required Directory recipesDir,
  Map<String, String> secrets = const {},
  Map<String, String> recipes = const {},
}) async {
  final oldSecrets = <String, String?>{};
  final oldRecipes = <File, String?>{};
  try {
    for (final e in secrets.entries) {
      oldSecrets[e.key] = await store.read(e.key);
      await store.write(e.key, e.value);
    }
    if (recipes.isNotEmpty) await recipesDir.create(recursive: true);
    for (final e in recipes.entries) {
      final file = File(p.join(recipesDir.path, e.key));
      oldRecipes[file] = file.existsSync() ? await file.readAsString() : null;
      await file.writeAsString(e.value, flush: true);
    }
    await saveSettings(next);
  } catch (cause) {
    final keysLeft = <String>[];
    final recipesLeft = <String>[];
    for (final e in oldSecrets.entries) {
      try {
        final old = e.value;
        old == null ? await store.delete(e.key) : await store.write(e.key, old);
        // Checked: the store holds what it held before.
        if (await store.read(e.key) != old) keysLeft.add(e.key);
      } on Object {
        keysLeft.add(e.key);
      }
    }
    for (final e in oldRecipes.entries) {
      try {
        final old = e.value;
        old == null ? await e.key.delete() : await e.key.writeAsString(old, flush: true);
      } on Object {
        recipesLeft.add(p.basename(e.key.path));
      }
    }
    if (keysLeft.isNotEmpty || recipesLeft.isNotEmpty) {
      throw TransferRollbackException(cause, keys: keysLeft, recipes: recipesLeft);
    }
    rethrow;
  }
}

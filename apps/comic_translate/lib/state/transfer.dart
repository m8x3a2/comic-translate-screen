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

import 'settings_reset.dart';

const transferExtension = '.ctssettings';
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
  });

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

/// The fields of [parts] in [s] made as in [from] (the keys and recipes are
/// not settings: they are written apart).
void copyTransferParts(AppSettings s, AppSettings from, PluginRegistry registry, Set<TransferPart> parts) {
  if (parts.contains(TransferPart.comic)) {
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
      ..emptyFrames = from.emptyFrames
      ..rememberPages = from.rememberPages
      ..levelAuto = from.levelAuto;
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

/// The text of a file carrying [parts] of [settings]: with [secrets] locked
/// by [password] when [TransferPart.keys] is among them, and [recipes].
Future<String> encodeTransfer({
  required AppSettings settings,
  required Set<TransferPart> parts,
  required PluginRegistry registry,
  Map<String, String> secrets = const {},
  Map<String, String> recipes = const {},
  String password = '',
  String program = '',
  int iterations = _iterations,
}) async {
  final out = AppSettings();
  copyTransferParts(out, settings, registry, parts);
  // An own recipe file goes by its name only (its folder is this device's).
  for (final id in _recipePlugins) {
    final config = out.plugins[id];
    final file = config?[_recipeFileKey];
    if (config != null && file is String && file.trim().isNotEmpty) {
      config[_recipeFileKey] = parts.contains(TransferPart.recipes) ? p.basename(file) : '';
    }
  }
  Map<String, Object?>? keys;
  if (parts.contains(TransferPart.keys)) {
    if (password.isEmpty) throw ArgumentError('the keys go only with a password');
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
    'settings': out.toJson(),
    if (parts.contains(TransferPart.recipes)) 'recipes': recipes,
    'keys': ?keys,
  });
}

/// What the file [text] carries (the keys still locked).
TransferPackage decodeTransfer(String text) {
  try {
    final file = (jsonDecode(text) as Map).cast<String, Object?>();
    if (file['format'] != _format || file['version'] != 1) throw const TransferFormatException();
    final parts = {
      for (final name in (file['parts']! as List).whereType<String>())
        ?TransferPart.values.where((x) => x.name == name).firstOrNull,
    };
    final keys = file['keys'];
    if (parts.contains(TransferPart.keys) && keys is! Map) throw const TransferFormatException();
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

/// The keys of [package], opened with [password].
Future<Map<String, String>> openTransferKeys(TransferPackage package, String password) async {
  final box = package.keys;
  if (box == null) return const {};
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
  final List<int> plain;
  try {
    plain = await _cipher.decrypt(
      SecretBox(data, nonce: nonce, mac: Mac(mac)),
      secretKey: key,
    );
  } on SecretBoxAuthenticationError {
    throw const TransferPasswordException();
  }
  try {
    return {
      for (final e in (jsonDecode(utf8.decode(plain)) as Map).entries)
        if (e.key is String && e.value is String) e.key as String: e.value as String,
    };
  } on Object {
    throw const TransferFormatException();
  }
}

/// Every secret of [store] (the API keys and the own servers' keys).
Future<Map<String, String>> readAllSecrets(SecretStore store) async => {
  for (final key in await store.keys()) key: ?await store.read(key),
};

/// The recipe files to carry: those of [recipesDir] and the own recipe
/// files [settings] name.
Future<Map<String, String>> readRecipes(Directory recipesDir, AppSettings settings) async {
  final out = <String, String>{};
  if (recipesDir.existsSync()) {
    for (final f in recipesDir.listSync().whereType<File>()) {
      if (f.path.endsWith(webRecipeExtension)) out[p.basename(f.path)] = await f.readAsString();
    }
  }
  for (final id in _recipePlugins) {
    final file = settings.plugins[id]?[_recipeFileKey];
    if (file is String && file.trim().isNotEmpty && File(file).existsSync()) {
      out[p.basename(file)] = await File(file).readAsString();
    }
  }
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
  final next = AppSettings.fromJson(current.toJson());
  final chosen = parts.intersection(package.parts);
  copyTransferParts(next, package.settings, registry, chosen);
  if (chosen.contains(TransferPart.comic) || chosen.contains(TransferPart.screen)) {
    for (final id in _recipePlugins) {
      final config = next.plugins[id];
      final name = config?[_recipeFileKey];
      if (config == null || name is! String || name.isEmpty) continue;
      config[_recipeFileKey] = chosen.contains(TransferPart.recipes) && package.recipes.containsKey(name)
          ? p.join(recipesDir.path, name)
          : '';
    }
  }
  return next;
}

/// Applies an import, all of it or none: [secrets] and [recipes] (into
/// [recipesDir]) first, then [next] through [saveSettings]. When a step
/// fails, what was written is put back (the settings were not touched) and
/// the error is thrown again.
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
  } catch (_) {
    for (final e in oldSecrets.entries) {
      try {
        final old = e.value;
        old == null ? await store.delete(e.key) : await store.write(e.key, old);
      } on Object {
        // Put back what can be.
      }
    }
    for (final e in oldRecipes.entries) {
      try {
        final old = e.value;
        old == null ? await e.key.delete() : await e.key.writeAsString(old, flush: true);
      } on Object {
        // Put back what can be.
      }
    }
    rethrow;
  }
}

/// "Everything to a file": the settings, own servers and API keys of this
/// device in one file locked with a password, to bring them to another
/// device or a new build (a template carries no keys). AES-256-GCM with a
/// key from the password (PBKDF2-HMAC-SHA256, as the chat library). What
/// belongs to the device itself stays: the models folder, the graphics
/// card, recent projects, the phone's layout and size. New in this project.
library;

import 'dart:convert';
import 'dart:isolate';

import 'package:ct_core/ct_core.dart';
import 'package:cryptography/cryptography.dart';

const backupExtension = '.ctsbackup';
const _format = 'cts-backup';
const _iterations = 600000;

/// The file is not a backup of this program (or it is damaged).
class BackupFormatException implements Exception {
  const BackupFormatException();
}

/// The password does not open the file.
class BackupPasswordException implements Exception {
  const BackupPasswordException();
}

/// What a backup holds.
typedef BackupContent = ({Map<String, Object?> settings, Map<String, String> secrets});

final _cipher = AesGcm.with256bits();

Future<SecretKey> _derive(String password, List<int> salt, int iterations) => Isolate.run(
  () => Pbkdf2.hmacSha256(iterations: iterations, bits: 256).deriveKeyFromPassword(password: password, nonce: salt),
);

/// [settings] and [secrets] locked with [password], as the text of a file.
Future<String> encodeBackup({
  required AppSettings settings,
  required Map<String, String> secrets,
  required String password,
  String program = '',
  int iterations = _iterations,
}) async {
  final salt = SecretKeyData.random(length: 16).bytes;
  final key = await _derive(password, salt, iterations);
  final plain = utf8.encode(jsonEncode({'settings': settings.toJson(), 'secrets': secrets}));
  final box = await _cipher.encrypt(plain, secretKey: key);
  return const JsonEncoder.withIndent('  ').convert({
    'format': _format,
    'version': 1,
    if (program.isNotEmpty) 'program': program,
    'kdf': 'pbkdf2-hmac-sha256',
    'iterations': iterations,
    'salt': base64Encode(salt),
    'cipher': 'aes-256-gcm',
    'nonce': base64Encode(box.nonce),
    'mac': base64Encode(box.mac.bytes),
    'data': base64Encode(box.cipherText),
  });
}

/// What the backup [text] holds, opened with [password].
Future<BackupContent> decodeBackup(String text, String password) async {
  final Map<String, Object?> file;
  try {
    file = (jsonDecode(text) as Map).cast<String, Object?>();
  } on Object {
    throw const BackupFormatException();
  }
  if (file['format'] != _format || file['version'] != 1 || file['cipher'] != 'aes-256-gcm') {
    throw const BackupFormatException();
  }
  final List<int> salt, nonce, mac, data;
  final int iterations;
  try {
    salt = base64Decode(file['salt']! as String);
    nonce = base64Decode(file['nonce']! as String);
    mac = base64Decode(file['mac']! as String);
    data = base64Decode(file['data']! as String);
    iterations = (file['iterations']! as num).toInt();
  } on Object {
    throw const BackupFormatException();
  }
  if (iterations < 10000 || iterations > 10000000) throw const BackupFormatException();
  final key = await _derive(password, salt, iterations);
  final List<int> plain;
  try {
    plain = await _cipher.decrypt(
      SecretBox(data, nonce: nonce, mac: Mac(mac)),
      secretKey: key,
    );
  } on SecretBoxAuthenticationError {
    throw const BackupPasswordException();
  }
  try {
    final content = (jsonDecode(utf8.decode(plain)) as Map).cast<String, Object?>();
    return (
      settings: (content['settings']! as Map).cast<String, Object?>(),
      secrets: {
        for (final e in (content['secrets']! as Map).entries)
          if (e.key is String && e.value is String) e.key as String: e.value as String,
      },
    );
  } on Object {
    throw const BackupFormatException();
  }
}

/// Every secret of [store] (the API keys and the own servers' keys).
Future<Map<String, String>> readAllSecrets(SecretStore store) async => {
  for (final key in await store.keys()) key: ?await store.read(key),
};

/// The settings of a backup ([json]) for this device: everything from the
/// file but what belongs to the device itself (from [current]).
AppSettings settingsFromBackup(Map<String, Object?> json, AppSettings current) {
  final next = AppSettings.fromJson(json)
    ..modelsDir = current.modelsDir
    ..useGpu = current.useGpu
    ..phoneUi = current.phoneUi
    ..uiScale = current.uiScale
    ..immersive = current.immersive
    ..textPanelWidth = current.textPanelWidth;
  next.gpuCpuModels
    ..clear()
    ..addAll(current.gpuCpuModels);
  next.recentProjects
    ..clear()
    ..addAll(current.recentProjects);
  return next;
}

import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:ct_core/ct_core.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// [SecretStore] backed by the OS secure storage: DPAPI-protected storage on
/// Windows, Android Keystore on Android.
///
/// The store is one per Windows user for every copy of the program (it is
/// chosen by the program's name). Each data folder keeps its own keys: the
/// default folder under `cts.` (as always), any other one (`CTS_DATA_DIR`,
/// `--data-dir`) under `cts@<its hash>.`, so a test copy never reads, nor
/// deletes, the keys of the main one.
class SecureSecretStore implements SecretStore {
  SecureSecretStore({String scope = ''}) : _storage = const FlutterSecureStorage(), _prefix = prefixFor(scope);

  /// The prefix of the keys of [scope] ([scopeOf]; '' for the default folder).
  static String prefixFor(String scope) => scope.isEmpty ? 'cts.' : 'cts@$scope.';

  /// The scope of the data folder [root]: '' for the default one, else a
  /// short hash of its path (letter case aside).
  static String scopeOf(String root, {required bool defaultFolder}) {
    if (defaultFolder) return '';
    return sha256.convert(utf8.encode(root.toLowerCase())).toString().substring(0, 12);
  }

  /// Prefix keeps our entries separate from anything else in the store.
  final String _prefix;

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: '$_prefix$key');

  @override
  Future<void> write(String key, String value) => _storage.write(key: '$_prefix$key', value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: '$_prefix$key');

  @override
  Future<List<String>> keys() async {
    final all = await _storage.readAll();
    return [
      for (final k in all.keys)
        if (k.startsWith(_prefix)) k.substring(_prefix.length),
    ]..sort();
  }
}

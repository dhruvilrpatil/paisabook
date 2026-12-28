import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'account_namespace.dart';
import 'local_store_exception.dart';

/// Holds each account's database key in Keychain or Keystore-backed storage.
abstract interface class SecretStore {
  Future<String?> read(String name);
  Future<void> write(String name, String value);
  Future<void> delete(String name);
}

class PlatformSecretStore implements SecretStore {
  const PlatformSecretStore();

  static const _storage = FlutterSecureStorage(
    // The plugin's default erases stored values after an error, which would
    // make the ledger permanently unreadable. Report the error instead.
    aOptions: AndroidOptions(
      resetOnError: false,
      storageNamespace: 'paisabook_keys',
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  @override
  Future<String?> read(String name) => _storage.read(key: name);

  @override
  Future<void> write(String name, String value) =>
      _storage.write(key: name, value: value);

  @override
  Future<void> delete(String name) => _storage.delete(key: name);
}

class DatabaseKeyStore {
  DatabaseKeyStore(this._secrets, {Random? random})
    : _random = random ?? Random.secure();

  final SecretStore _secrets;
  final Random _random;

  static final _keyPattern = RegExp(r'^[0-9a-f]{64}$');

  static String _nameOf(AccountNamespace namespace) => 'db_key_${namespace.id}';

  Future<void> forget(AccountNamespace namespace) =>
      _secrets.delete(_nameOf(namespace));

  /// Returns the 256-bit key as hexadecimal text.
  ///
  /// A new key is made only when no database exists yet. Otherwise a missing key
  /// is an error, because a new one could never open the existing file.
  Future<String> keyFor(
    AccountNamespace namespace, {
    required bool databaseExists,
  }) async {
    final name = _nameOf(namespace);
    final String? existing;
    try {
      existing = await _secrets.read(name);
    } on Object {
      throw const LocalStoreException(LocalStoreProblem.keyUnavailable);
    }
    if (existing != null) {
      if (!_keyPattern.hasMatch(existing)) {
        throw const LocalStoreException(LocalStoreProblem.keyUnavailable);
      }
      return existing;
    }
    if (databaseExists) {
      throw const LocalStoreException(LocalStoreProblem.keyMissing);
    }

    final key = List.generate(
      32,
      (_) => _random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ).join();
    final String? stored;
    try {
      await _secrets.write(name, key);
      stored = await _secrets.read(name);
    } on Object {
      throw const LocalStoreException(LocalStoreProblem.keyUnavailable);
    }
    // Nothing is encrypted until the key is known to be saved.
    if (stored != key) {
      throw const LocalStoreException(LocalStoreProblem.keyUnavailable);
    }
    return key;
  }
}

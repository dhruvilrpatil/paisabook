import 'package:drift/wasm.dart';
import 'package:sqlite3/wasm.dart';

import 'account_database_opener.dart';
import 'account_namespace.dart';
import 'app_database.dart';
import 'local_store_exception.dart';

AccountDatabaseOpener platformDatabaseOpener() => MemoryDatabaseOpener();

/// The web preview keeps ledger data in memory only. A browser has nothing like
/// Keystore or Keychain to protect a key, so nothing is written to its storage.
class MemoryDatabaseOpener implements AccountDatabaseOpener {
  @override
  bool get keepsData => false;

  // web/sqlite3.wasm must come from the same release as the sqlite3 package.
  Future<WasmSqlite3>? _sqlite;

  static Future<WasmSqlite3> _load() async {
    final sqlite = await WasmSqlite3.loadFromUrl(Uri.parse('sqlite3.wasm'));
    sqlite.registerVirtualFileSystem(InMemoryFileSystem(), makeDefault: true);
    return sqlite;
  }

  /// Its memory goes with the database.
  @override
  Future<void> erase(AccountNamespace namespace) async {}

  @override
  Future<AppDatabase> open(AccountNamespace namespace) async {
    try {
      final database = AppDatabase(
        WasmDatabase.inMemory(await (_sqlite ??= _load())),
      );
      await database.customSelect('SELECT 1').get();
      return database;
    } on Object {
      // Let a retry load the file again.
      _sqlite = null;
      throw const LocalStoreException(LocalStoreProblem.openFailed);
    }
  }
}

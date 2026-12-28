import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/isolate.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart';

import 'account_database_opener.dart';
import 'account_namespace.dart';
import 'app_database.dart';
import 'database_key_store.dart';
import 'local_store_exception.dart';
import 'store_protection.dart';

/// Opens the encrypted database that belongs to one account.
class DatabaseOpener implements AccountDatabaseOpener {
  const DatabaseOpener({
    required this.root,
    required this.keys,
    this.protection = const PlatformStoreProtection(),
    this.create = AppDatabase.new,
  });

  /// The app's private support folder.
  final Future<Directory> Function() root;
  final DatabaseKeyStore keys;
  final StoreProtection protection;
  final AppDatabase Function(QueryExecutor executor) create;

  @override
  bool get keepsData => true;

  Future<File> fileFor(AccountNamespace namespace) async => File(
    p.join((await root()).path, 'accounts', namespace.id, 'paisabook.sqlite'),
  );

  @override
  Future<AppDatabase> open(AccountNamespace namespace) async {
    AppDatabase? database;
    try {
      final file = await fileFor(namespace);
      await file.parent.create(recursive: true);
      // On iOS this folder also holds the Firebase library's own cache.
      await protection.protect(await root());
      await protection.protect(file.parent);
      final key = await keys.keyFor(
        namespace,
        databaseExists: await file.exists(),
      );
      database = create(encryptedExecutor(file, key));
      // Drift opens lazily. Force it so failures surface here.
      await database.customSelect('SELECT 1').get();
      return database;
    } on Object catch (error) {
      try {
        await database?.close();
      } on Object {
        // The original failure is the useful one.
      }
      throw LocalStoreException(
        database?.migrationProblem ?? _problemFrom(error),
      );
    }
  }

  @override
  Future<void> erase(AccountNamespace namespace) async {
    // Without its key nobody can ever read the file again, whatever happens to it.
    await keys.forget(namespace);
    final folder = (await fileFor(namespace)).parent;
    for (var tries = 1; ; tries++) {
      try {
        if (await folder.exists()) await folder.delete(recursive: true);
        return;
      } on FileSystemException {
        // Some systems keep a file as long as it is still being closed.
        if (tries == 20) rethrow;
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
    }
  }

  static LocalStoreProblem _problemFrom(Object error) {
    final cause = error is DriftRemoteException ? error.remoteCause : error;
    if (cause is LocalStoreException) return cause.problem;
    if (cause is SqliteException &&
        cause.resultCode == SqlError.SQLITE_NOTADB) {
      return LocalStoreProblem.wrongKeyOrCorrupt;
    }
    return LocalStoreProblem.openFailed;
  }
}

/// Runs on a background isolate. [hexKey] is 64 hexadecimal characters.
QueryExecutor encryptedExecutor(File file, String hexKey) {
  if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(hexKey)) {
    throw const LocalStoreException(LocalStoreProblem.keyUnavailable);
  }
  return NativeDatabase.createInBackground(file, setup: _configure(hexKey));
}

// A top-level function, so the closure sent to the isolate captures only text.
void Function(Database) _configure(String hexKey) => (database) {
  // Plain SQLite would ignore the key and store everything readable.
  if (database.select('PRAGMA cipher').isEmpty) {
    throw const LocalStoreException(LocalStoreProblem.cipherUnavailable);
  }
  database
    ..execute("PRAGMA cipher = 'chacha20'")
    ..execute("PRAGMA key = 'raw:$hexKey'")
    // The first real read is what proves the key is right.
    ..select('SELECT count(*) FROM sqlite_master')
    ..execute('PRAGMA journal_mode = WAL')
    // A save is reported only once it is on disk.
    ..execute('PRAGMA synchronous = FULL')
    ..execute('PRAGMA temp_store = MEMORY')
    ..execute('PRAGMA secure_delete = ON')
    ..execute('PRAGMA foreign_keys = ON');
};

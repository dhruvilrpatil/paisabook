enum LocalStoreProblem {
  /// The bundled SQLite has no encryption support.
  cipherUnavailable,

  /// A database exists but its key is gone. The file is left untouched.
  keyMissing,

  /// Secure storage failed. This does not prove the key is gone.
  keyUnavailable,

  /// The key does not open this file, or the file is damaged.
  wrongKeyOrCorrupt,

  /// The file was written by a newer version of the app.
  newerSchema,

  /// An upgrade failed and was rolled back.
  migrationFailed,

  /// The folder could not be excluded from device backups.
  protectionFailed,

  openFailed,
}

/// A local storage failure. Never carries SQL, paths, keys or user data.
class LocalStoreException implements Exception {
  const LocalStoreException(this.problem);

  final LocalStoreProblem problem;

  @override
  String toString() => 'LocalStoreException(${problem.name})';
}

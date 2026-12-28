import 'account_namespace.dart';
import 'app_database.dart';

/// Opens the local database that belongs to one account.
abstract interface class AccountDatabaseOpener {
  Future<AppDatabase> open(AccountNamespace namespace);

  /// Deletes what this device keeps for an account that no longer exists. Its database has to
  /// be closed, or about to be.
  Future<void> erase(AccountNamespace namespace);

  /// Whether books and unsent changes survive signing out or closing the app.
  /// The web preview only has memory, so there they do not.
  bool get keepsData;
}

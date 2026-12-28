import 'package:path_provider/path_provider.dart';

import 'account_database_opener.dart';
import 'database_key_store.dart';
import 'database_opener.dart';

AccountDatabaseOpener platformDatabaseOpener() => DatabaseOpener(
  root: getApplicationSupportDirectory,
  keys: DatabaseKeyStore(const PlatformSecretStore()),
);

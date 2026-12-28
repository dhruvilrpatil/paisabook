import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:paisabook/app/app.dart';
import 'package:paisabook/data/local/account_namespace.dart';
import 'package:paisabook/data/local/database_key_store.dart';
import 'package:paisabook/data/local/database_opener.dart';
import 'package:paisabook/data/local/local_store_exception.dart';
import 'package:paisabook/main.dart';
import 'package:path_provider/path_provider.dart';

/// Needs a device and both local emulators. See docs/DEVELOPMENT.md.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('starts against the emulators and is denied when signed out', (
    tester,
  ) async {
    await tester.pumpWidget(const StartupGate(start: startPaisaBook));
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('Sign in to PaisaBook').evaluate().isNotEmpty) break;
    }
    expect(find.text('Sign in to PaisaBook'), findsOneWidget);
    expect(FirebaseAuth.instance.currentUser, isNull);
    await expectLater(
      FirebaseFirestore.instance
          .doc('ledgers/any')
          .get(const GetOptions(source: Source.server)),
      throwsA(
        isA<FirebaseException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      ),
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('opens an encrypted store with real platform key storage', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final root = await Directory(
        '${(await getApplicationSupportDirectory()).path}/smoke_test',
      ).create();
      final account = AccountNamespace(
        projectId: 'demo-paisabook',
        uid: 'smoke-${DateTime.now().microsecondsSinceEpoch}',
      );
      DatabaseOpener opener(SecretStore secrets) => DatabaseOpener(
        root: () async => root,
        keys: DatabaseKeyStore(secrets),
      );
      try {
        for (var i = 0; i < 2; i++) {
          final db = await opener(const PlatformSecretStore()).open(account);
          expect(await db.select(db.books).get(), isEmpty);
          await db.close();
        }
        await expectLater(
          opener(const _WrongKey()).open(account),
          throwsA(
            isA<LocalStoreException>().having(
              (e) => e.problem,
              'problem',
              LocalStoreProblem.wrongKeyOrCorrupt,
            ),
          ),
        );
      } finally {
        await root.delete(recursive: true);
      }
    });
  });
}

class _WrongKey implements SecretStore {
  const _WrongKey();

  @override
  Future<String?> read(String name) async => 'f' * 64;

  @override
  Future<void> write(String name, String value) async {}

  @override
  Future<void> delete(String name) async {}
}

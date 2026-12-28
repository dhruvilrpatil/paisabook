import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/failures.dart';
import '../remote/firestore_support.dart';

/// What one user arranged for themselves in their books, for all their own devices. Nobody
/// else can read it. See `BookSettings` for what is in the text.
abstract interface class SettingsRepository {
  /// The text of one book, each time the server says what it is. Empty when there is none.
  Stream<String> watch(String ledgerId);

  /// Replaces [known]. Fails with [RemoteProblem.conflict] when another device was faster.
  Future<void> save(String ledgerId, String text, {required String known});
}

class FirestoreSettingsRepository implements SettingsRepository {
  FirestoreSettingsRepository(FirebaseFirestore db, this.uid)
    : _paths = FirestorePaths(db);

  final FirestorePaths _paths;
  final String uid;

  static String _textOf(DocumentSnapshot<Map<String, dynamic>> snapshot) =>
      switch (snapshot.data()?['settings']) {
        final String text => text,
        _ => '',
      };

  @override
  Stream<String> watch(String ledgerId) => _paths
      .ownBooks(uid)
      .doc(ledgerId)
      .snapshots(includeMetadataChanges: true)
      // The copy on this device proves nothing about what the other ones did.
      .where((s) => !s.metadata.isFromCache && !s.metadata.hasPendingWrites)
      .map(_textOf)
      .handleError((Object error) => throw remoteFailure(error));

  @override
  Future<void> save(String ledgerId, String text, {required String known}) {
    final where = _paths.ownBooks(uid).doc(ledgerId);
    return runOnline(_paths.db, (tx) async {
      final there = _textOf(await tx.get(where));
      // It arrived the first time, and only the answer got lost.
      if (there == text) return;
      if (there != known) throw const RemoteFailure(RemoteProblem.conflict);
      tx.set(where, {'settings': text, ...auditBy(uid)});
    });
  }
}

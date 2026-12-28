import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/book.dart';
import '../../domain/book_picture.dart';
import '../../domain/failures.dart';
import '../remote/firestore_support.dart';

/// Books and members on the server, for one signed-in user. Every change waits
/// for the server's answer.
abstract interface class LedgerRepository {
  Future<void> create(BookDraft draft);
  Future<void> rename(String ledgerId, String name);

  /// Every member sees it. Null goes back to the rosette.
  Future<void> setPicture(String ledgerId, BookPicture? picture);
  Future<void> setArchived(String ledgerId, {required bool archived});
  Stream<List<Member>> watchMembers(String ledgerId);
  Future<void> updateMember(
    String ledgerId,
    String memberUid, {
    required MemberRole role,
    required bool active,
  });
}

class FirestoreLedgerRepository implements LedgerRepository {
  FirestoreLedgerRepository(FirebaseFirestore db, this.uid)
    : _paths = FirestorePaths(db);

  final FirestorePaths _paths;
  final String uid;

  @override
  Future<void> create(BookDraft draft) async {
    final name = normalizeBookName(draft.name);
    if (name == null || !isLedgerId(draft.id)) {
      throw const RemoteFailure(RemoteProblem.unknown);
    }
    final now = FieldValue.serverTimestamp();
    try {
      await runOnline(_paths.db, (tx) async {
        tx
          ..set(_paths.ledger(draft.id), {
            'owner_uid': uid,
            'kind': draft.kind.name,
            'name': name,
            'currency': 'INR',
            'archived': false,
            'created_at': now,
            ...auditBy(uid),
          })
          ..set(_paths.membership(draft.id, uid), {
            'ledger_id': draft.id,
            'uid': uid,
            'role': MemberRole.admin.name,
            'active': true,
            'joined_at': now,
            ...auditBy(uid),
          });
      });
    } on RemoteFailure {
      // An earlier attempt may have succeeded with its answer lost. The book
      // and the membership are only ever created together, so either proves it.
      if (await _alreadyCreated(draft.id)) return;
      rethrow;
    }
  }

  Future<bool> _alreadyCreated(String ledgerId) async {
    try {
      final membership = await _paths
          .membership(ledgerId, uid)
          .get(serverRead)
          .timeout(onlineTimeout);
      return membership.data()?['role'] == MemberRole.admin.name;
    } on Object {
      return false;
    }
  }

  @override
  Future<void> rename(String ledgerId, String name) {
    final clean = normalizeBookName(name);
    if (clean == null) throw const RemoteFailure(RemoteProblem.unknown);
    return runOnline(_paths.db, (tx) async {
      tx.update(_paths.ledger(ledgerId), {'name': clean, ...auditBy(uid)});
    });
  }

  @override
  Future<void> setPicture(String ledgerId, BookPicture? picture) =>
      runOnline(_paths.db, (tx) async {
        tx.update(_paths.ledger(ledgerId), {
          'photo': switch (picture) {
            null => FieldValue.delete(),
            ScenePicture(:final scene) => scene.name,
            PhotoPicture(:final jpeg) => Blob(jpeg),
          },
          ...auditBy(uid),
        });
      });

  @override
  Future<void> setArchived(String ledgerId, {required bool archived}) =>
      runOnline(_paths.db, (tx) async {
        final ledger = await tx.get(_paths.ledger(ledgerId));
        if (ledger.data()?['archived'] == archived) return;
        if (archived && ledger.data()?['kind'] == BookKind.group.name) {
          final head = await tx.get(_paths.inviteHead(ledgerId));
          // The Rules refuse to archive a book whose invitation still works.
          if (head.exists && head.data()?['code'] != '') {
            tx.set(_paths.inviteHead(ledgerId), {
              'code': '',
              'ttl_hours': 0,
              ...auditBy(uid),
            });
          }
        }
        tx.update(_paths.ledger(ledgerId), {
          'archived': archived,
          ...auditBy(uid),
        });
      });

  @override
  Stream<List<Member>> watchMembers(String ledgerId) => _paths
      .rosterOf(ledgerId)
      .snapshots(includeMetadataChanges: true)
      // Roles from the device cache may be out of date.
      .where((snapshot) => !snapshot.metadata.isFromCache)
      .map((snapshot) {
        final members = <Member>[
          for (final doc in snapshot.docs)
            if ((doc.data()['uid'], memberRoleFrom(doc.data()['role'])) case (
              final String memberUid,
              final MemberRole role,
            ))
              Member(
                uid: memberUid,
                role: role,
                active: doc.data()['active'] == true,
              ),
        ];
        return members..sort((a, b) {
          final byRole = a.role.index.compareTo(b.role.index);
          return byRole != 0 ? byRole : a.uid.compareTo(b.uid);
        });
      })
      .handleError((Object error) => throw remoteFailure(error));

  @override
  Future<void> updateMember(
    String ledgerId,
    String memberUid, {
    required MemberRole role,
    required bool active,
  }) {
    if (memberUid == uid || role == MemberRole.admin) {
      throw const RemoteFailure(RemoteProblem.denied);
    }
    return runOnline(_paths.db, (tx) async {
      tx.update(_paths.membership(ledgerId, memberUid), {
        'role': role.name,
        'active': active,
        ...auditBy(uid),
      });
    });
  }
}

import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/book.dart';
import '../../domain/failures.dart';
import '../../domain/invite.dart';
import '../remote/firestore_support.dart';

abstract interface class InviteRepository {
  /// The owner's current invitation, confirmed by the server.
  Stream<InviteStatus> watch(String ledgerId);

  /// Creates a code, replacing [current]. Fails if another device replaced it
  /// first.
  Future<void> issue(
    String ledgerId, {
    required int hours,
    required InviteStatus current,
  });

  Future<void> revoke(String ledgerId);

  Future<JoinResult> join(String input);
}

class FirestoreInviteRepository implements InviteRepository {
  FirestoreInviteRepository(
    FirebaseFirestore db,
    this.uid, {
    Random? random,
    DateTime Function()? now,
  }) : _paths = FirestorePaths(db),
       _random = random ?? Random.secure(),
       _now = now ?? DateTime.now;

  final FirestorePaths _paths;
  final String uid;
  final Random _random;
  final DateTime Function() _now;

  @override
  Stream<InviteStatus> watch(String ledgerId) => _paths
      .inviteHead(ledgerId)
      .snapshots(includeMetadataChanges: true)
      .where((s) => !s.metadata.isFromCache && !s.metadata.hasPendingWrites)
      .map((snapshot) => _status(snapshot.data()))
      .handleError((Object error) => throw remoteFailure(error));

  static InviteStatus _status(Map<String, dynamic>? data) =>
      switch ((data?['code'], data?['ttl_hours'], data?['updated_at'])) {
        (final String code, final int hours, final Timestamp issued)
            when code.isNotEmpty =>
          InviteStatus(
            code: code,
            // The code was reserved in the same write, so the times are equal.
            expiresAt: issued.toDate().add(Duration(hours: hours)),
          ),
        _ => const InviteStatus.none(),
      };

  /// Commits [code] as this user's one candidate before anything looks it up.
  /// The server then allows a different candidate only after 60 seconds.
  Future<void> _bindCandidate(String code) async {
    final attempt = _paths.inviteAttempt(uid);
    try {
      await runOnline(_paths.db, (tx) async {
        tx.set(attempt, {'code': code, 'at': FieldValue.serverTimestamp()});
      });
    } on RemoteFailure catch (failure) {
      if (failure.problem != RemoteProblem.denied) rethrow;
      final Map<String, dynamic>? last;
      try {
        last = (await attempt.get(serverRead).timeout(onlineTimeout)).data();
      } on Object catch (error) {
        throw remoteFailure(error);
      }
      // Refused only because it is under 60 seconds old, so it is still good.
      if (last?['code'] == code) return;
      final at = last?['at'];
      if (at is! Timestamp) rethrow;
      final left = 60 - _now().difference(at.toDate()).inSeconds;
      throw RemoteFailure(
        RemoteProblem.coolingDown,
        // A wrong phone clock must not produce a silly wait.
        retryAfter: Duration(seconds: left.clamp(1, 60)),
      );
    }
  }

  @override
  Future<void> issue(
    String ledgerId, {
    required int hours,
    required InviteStatus current,
  }) async {
    if (!inviteLifetimes.contains(hours)) {
      throw const RemoteFailure(RemoteProblem.unknown);
    }
    final code = newInviteCode(_random);
    await _bindCandidate(code);
    final head = _paths.inviteHead(ledgerId);
    try {
      await runOnline(_paths.db, (tx) async {
        final before = await tx.get(head);
        if (_status(before.data()).code != current.code) {
          throw const RemoteFailure(RemoteProblem.conflict);
        }
        tx
          ..set(_paths.inviteCode(code), {
            'ledger_id': ledgerId,
            'created_by': uid,
            'created_at': FieldValue.serverTimestamp(),
            'ttl_hours': hours,
          })
          ..set(head, {'code': code, 'ttl_hours': hours, ...auditBy(uid)});
      });
    } on RemoteFailure {
      // The answer may have been lost after the server accepted it.
      try {
        final now = await head.get(serverRead).timeout(onlineTimeout);
        if (_status(now.data()).code == code) return;
      } on Object {
        // Report the original failure.
      }
      rethrow;
    }
  }

  @override
  Future<void> revoke(String ledgerId) => runOnline(_paths.db, (tx) async {
    tx.set(_paths.inviteHead(ledgerId), {
      'code': '',
      'ttl_hours': 0,
      ...auditBy(uid),
    });
  });

  @override
  Future<JoinResult> join(String input) async {
    final code = normalizeInviteCode(input);
    if (code == null) throw const RemoteFailure(RemoteProblem.invalidCode);
    await _bindCandidate(code);

    final invite = _paths.inviteCode(code);
    final String ledgerId;
    try {
      // Not a plain read: on a long-lived connection the server can check those
      // against an old time and still show an expired code.
      ledgerId = await runOnline(
        _paths.db,
        (tx) async => _ledgerOf(await tx.get(invite)),
      );
    } on Object catch (error) {
      throw _joinFailure(error);
    }

    if (await _existing(ledgerId) case final result?) return result;
    try {
      await runOnline(_paths.db, (tx) async {
        // Read again inside the change: the code may have just been replaced.
        if (_ledgerOf(await tx.get(invite)) != ledgerId) {
          throw const RemoteFailure(RemoteProblem.invalidCode);
        }
        tx.set(_paths.membership(ledgerId, uid), {
          'ledger_id': ledgerId,
          'uid': uid,
          'role': MemberRole.viewer.name,
          'active': true,
          'joined_at': FieldValue.serverTimestamp(),
          ...auditBy(uid),
        });
      });
    } on RemoteFailure catch (failure) {
      if (await _existing(ledgerId) case final result?) return result;
      throw _joinFailure(failure);
    }
    return JoinResult(ledgerId: ledgerId, alreadyMember: false);
  }

  static String _ledgerOf(DocumentSnapshot<Map<String, dynamic>> snapshot) {
    final id = snapshot.data()?['ledger_id'];
    if (id is! String || !isLedgerId(id)) {
      throw const RemoteFailure(RemoteProblem.invalidCode);
    }
    return id;
  }

  /// One message for wrong, expired, replaced and turned-off codes.
  static RemoteFailure _joinFailure(Object error) {
    final failure = remoteFailure(error);
    return failure.problem == RemoteProblem.denied
        ? const RemoteFailure(RemoteProblem.invalidCode)
        : failure;
  }

  /// This user's own membership of [ledgerId], from the list they may read.
  Future<JoinResult?> _existing(String ledgerId) async {
    final QuerySnapshot<Map<String, dynamic>> mine;
    try {
      mine = await _paths
          .membershipsOf(uid)
          .get(serverRead)
          .timeout(onlineTimeout);
    } on Object catch (error) {
      throw remoteFailure(error);
    }
    for (final doc in mine.docs) {
      if (doc.data()['ledger_id'] != ledgerId) continue;
      if (doc.data()['active'] != true) {
        throw const RemoteFailure(RemoteProblem.suspended);
      }
      return JoinResult(ledgerId: ledgerId, alreadyMember: true);
    }
    return null;
  }
}

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../../domain/book.dart';
import '../../domain/failures.dart';

/// Every document path the app may touch.
class FirestorePaths {
  const FirestorePaths(this.db);

  final FirebaseFirestore db;

  DocumentReference<Map<String, dynamic>> ledger(String ledgerId) =>
      db.collection('ledgers').doc(ledgerId);

  CollectionReference<Map<String, dynamic>> get memberships =>
      db.collection('memberships');

  DocumentReference<Map<String, dynamic>> membership(
    String ledgerId,
    String uid,
  ) => memberships.doc('${ledgerId}_$uid');

  CollectionReference<Map<String, dynamic>> events(String ledgerId) =>
      ledger(ledgerId).collection('events');

  /// Private. The copies that others see are in [people].
  DocumentReference<Map<String, dynamic>> profile(String uid) =>
      db.collection('profiles').doc(uid);

  CollectionReference<Map<String, dynamic>> people(String ledgerId) =>
      ledger(ledgerId).collection('people');

  /// What somebody arranged for themselves in each book. Private, like the profile.
  CollectionReference<Map<String, dynamic>> ownBooks(String uid) =>
      profile(uid).collection('books');

  DocumentReference<Map<String, dynamic>> inviteHead(String ledgerId) =>
      db.collection('inviteHeads').doc(ledgerId);

  DocumentReference<Map<String, dynamic>> inviteCode(String code) =>
      db.collection('inviteCodes').doc(code);

  DocumentReference<Map<String, dynamic>> inviteAttempt(String uid) =>
      db.collection('inviteAttempts').doc(uid);

  // The only two membership queries the Rules allow.
  Query<Map<String, dynamic>> membershipsOf(String uid) =>
      memberships.where('uid', isEqualTo: uid);

  Query<Map<String, dynamic>> rosterOf(String ledgerId) =>
      memberships.where('ledger_id', isEqualTo: ledgerId);

  /// Every code there ever was for a book. Only for a book that is being erased.
  Query<Map<String, dynamic>> inviteCodesOf(String ledgerId) =>
      db.collection('inviteCodes').where('ledger_id', isEqualTo: ledgerId);
}

const serverRead = GetOptions(source: Source.server);
const onlineTimeout = Duration(seconds: 15);

Map<String, dynamic> auditBy(String uid) => {
  'updated_by': uid,
  'updated_at': FieldValue.serverTimestamp(),
};

RemoteFailure remoteFailure(Object error) => switch (error) {
  RemoteFailure() => error,
  TimeoutException() => const RemoteFailure(RemoteProblem.offline),
  FirebaseException(code: 'permission-denied' || 'unauthenticated') =>
    const RemoteFailure(RemoteProblem.denied),
  FirebaseException(
    code: 'unavailable' || 'deadline-exceeded' || 'network-request-failed',
  ) =>
    const RemoteFailure(RemoteProblem.offline),
  FirebaseException(code: 'resource-exhausted') => const RemoteFailure(
    RemoteProblem.quota,
  ),
  FirebaseException(code: 'aborted' || 'failed-precondition') =>
    const RemoteFailure(RemoteProblem.conflict),
  _ => const RemoteFailure(RemoteProblem.unknown),
};

/// Runs a change that needs the server. A transaction is used even for plain
/// writes, because it fails offline where an ordinary write would be queued and
/// look successful. [action] may run more than once.
Future<T> runOnline<T>(
  FirebaseFirestore db,
  Future<T> Function(Transaction transaction) action,
) async {
  // An error thrown inside a transaction can lose its type on the way out, so
  // the last attempt's own error is kept here.
  Object? inside;
  try {
    return await db
        .runTransaction((transaction) async {
          inside = null;
          try {
            return await action(transaction);
          } on Object catch (error) {
            inside = error;
            rethrow;
          }
        }, timeout: onlineTimeout)
        .timeout(onlineTimeout + const Duration(seconds: 5));
  } on Object catch (error) {
    throw remoteFailure(inside ?? error);
  }
}

/// Throws away what the library itself keeps on a phone. Everything has to be closed before,
/// and the next use starts afresh. In a browser it keeps nothing.
Future<void> clearServerCache(FirebaseFirestore db) async {
  if (kIsWeb) return;
  await db.terminate();
  await db.clearPersistence();
}

BookKind? bookKindFrom(Object? value) =>
    BookKind.values.where((kind) => kind.name == value).firstOrNull;

MemberRole? memberRoleFrom(Object? value) =>
    MemberRole.values.where((role) => role.name == value).firstOrNull;

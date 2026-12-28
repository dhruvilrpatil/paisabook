import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/book.dart';
import '../../domain/failures.dart';
import '../remote/firestore_support.dart';

/// Where [ErasureRepository.erase] is. [book] is the name of the book that goes at the moment.
typedef ErasureStep = ({String? book, int done, int total});

/// Takes one signed-in user off the server, with everything that is theirs.
abstract interface class ErasureRepository {
  /// Deletes, one after the other,
  /// - every book this user created, with its entries, for all its members,
  /// - this user and their name from the books of others, whose entries stay,
  /// - their profile and settings.
  ///
  /// It is not one single change, so it can stop in the middle. What is gone stays gone, and
  /// starting again goes on with the rest. A book that was begun is shown to nobody any more.
  Stream<ErasureStep> erase();
}

class FirestoreErasureRepository implements ErasureRepository {
  FirestoreErasureRepository(
    FirebaseFirestore db,
    this.uid, {
    this.wait = Future<void>.delayed,
    DateTime Function()? now,
  }) : _paths = FirestorePaths(db),
       _now = now ?? DateTime.now;

  final FirestorePaths _paths;
  final String uid;
  final Future<void> Function(Duration time) wait;
  final DateTime Function() _now;

  /// For each deletion the Rules look at one more document. They may look at 20 for each
  /// transaction.
  static const _together = 20;
  static const _page = 200;

  /// How many transactions are on their way at the same time.
  static const _lanes = 4;

  @override
  Stream<ErasureStep> erase() async* {
    final own = <String>[];
    final joined = <(String id, {bool isActive})>[];
    for (final doc in await _read(_paths.membershipsOf(uid))) {
      final data = doc.data();
      final id = data['ledger_id'];
      if (id is! String || !isLedgerId(id)) continue;
      data['role'] == MemberRole.admin.name
          ? own.add(id)
          : joined.add((id, isActive: data['active'] == true));
    }
    final total = own.length + joined.length + 1;
    var done = 0;
    for (final id in own) {
      yield (book: await _close(id), done: done, total: total);
      await _eraseBook(id);
      done++;
    }
    for (final (id, :isActive) in joined) {
      yield (book: null, done: done, total: total);
      await _leave(id, isActive: isActive);
      done++;
    }
    yield (book: null, done: done, total: total);
    await _deleteAll(_paths.ownBooks(uid));
    await _delete([_paths.profile(uid)]);
    await _forgetLastCode();
  }

  /// From here on nobody can write in the book or join it, and nobody gets it back. Only then
  /// do the Rules let anything in it be deleted. Returns its name.
  Future<String?> _close(String ledgerId) {
    final ledger = _paths.ledger(ledgerId);
    final head = _paths.inviteHead(ledgerId);
    return runOnline(_paths.db, (tx) async {
      final book = (await tx.get(ledger)).data();
      final name = switch (book?['name']) {
        final String name => name,
        _ => null,
      };
      if (book == null || book['erasing'] == true) return name;
      final code = (await tx.get(head)).data()?['code'];
      if (code is String && code.isNotEmpty) {
        tx.set(head, {'code': '', 'ttl_hours': 0, ...auditBy(uid)});
      }
      tx.update(ledger, {'archived': true, 'erasing': true, ...auditBy(uid)});
      return name;
    });
  }

  Future<void> _eraseBook(String ledgerId) async {
    // The others first, so that none of them ever sees a part of it.
    await _deleteAll(_paths.rosterOf(ledgerId), except: '${ledgerId}_$uid');
    await _deleteAll(_paths.inviteCodesOf(ledgerId));
    await _deleteAll(_paths.people(ledgerId), except: uid);
    await _deleteAll(_paths.events(ledgerId));
    // Without the membership nothing in it could be read or deleted any more.
    await _delete([
      _paths.people(ledgerId).doc(uid),
      _paths.inviteHead(ledgerId),
      _paths.membership(ledgerId, uid),
      _paths.ledger(ledgerId),
    ]);
  }

  /// Whoever is suspended stays in the list of the owner, without a name. The Rules want that,
  /// because a code would let them back in otherwise.
  Future<void> _leave(String ledgerId, {required bool isActive}) async {
    final name = _paths.people(ledgerId).doc(uid);
    if (isActive) {
      try {
        return await _delete([name, _paths.membership(ledgerId, uid)]);
      } on RemoteFailure catch (failure) {
        // Suspended a moment ago, perhaps.
        if (failure.problem != RemoteProblem.denied) rethrow;
      }
    }
    await _delete([name]);
  }

  /// The last invitation code that was tried. The Rules keep it for a minute, because deleting
  /// it earlier would let somebody guess faster.
  Future<void> _forgetLastCode() async {
    final attempt = _paths.inviteAttempt(uid);
    for (var tries = 1; ; tries++) {
      final Map<String, dynamic>? last;
      try {
        last = (await attempt.get(serverRead).timeout(onlineTimeout)).data();
      } on Object catch (error) {
        throw remoteFailure(error);
      }
      if (last == null) return;
      try {
        return await _delete([attempt]);
      } on RemoteFailure catch (failure) {
        if (failure.problem != RemoteProblem.denied || tries == 3) rethrow;
      }
      final age = switch (last['at']) {
        final Timestamp at => _now().difference(at.toDate()).inSeconds,
        _ => 0,
      };
      // A wrong clock must not produce a silly wait.
      await wait(Duration(seconds: (61 - age).clamp(5, 61)));
    }
  }

  Future<List<QueryDocumentSnapshot<Map<String, dynamic>>>> _read(
    Query<Map<String, dynamic>> query,
  ) async {
    try {
      return (await query.get(serverRead).timeout(onlineTimeout)).docs;
    } on Object catch (error) {
      throw remoteFailure(error);
    }
  }

  /// Until the server finds nothing more, apart from [except].
  Future<void> _deleteAll(
    Query<Map<String, dynamic>> query, {
    String? except,
  }) async {
    while (true) {
      final found = [
        for (final doc in await _read(query.limit(_page)))
          if (doc.id != except) doc.reference,
      ];
      if (found.isEmpty) return;
      final parts = [
        for (var i = 0; i < found.length; i += _together)
          found.skip(i).take(_together).toList(),
      ];
      for (var i = 0; i < parts.length; i += _lanes) {
        await Future.wait(parts.skip(i).take(_lanes).map(_delete));
      }
    }
  }

  Future<void> _delete(List<DocumentReference<Map<String, dynamic>>> some) =>
      runOnline(_paths.db, (tx) async {
        some.forEach(tx.delete);
      });
}

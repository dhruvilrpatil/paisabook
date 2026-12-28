import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:drift/drift.dart';

import '../../domain/book.dart';
import '../../domain/book_picture.dart';
import '../../domain/failures.dart';
import '../local/app_database.dart';
import '../local/ledger_store.dart';
import '../remote/firestore_support.dart';

/// One of the user's memberships, as confirmed by the server.
class RemoteMembership {
  const RemoteMembership({
    required this.ledgerId,
    required this.role,
    required this.active,
  });

  final String ledgerId;
  final MemberRole role;
  final bool active;
}

/// A ledger document, as confirmed by the server.
class RemoteLedger {
  const RemoteLedger({
    required this.id,
    required this.name,
    required this.kind,
    required this.ownerUid,
    required this.archived,
    this.picture,
    this.isErasing = false,
  });

  final String id;
  final String name;
  final BookKind kind;
  final String ownerUid;
  final bool archived;
  final BookPicture? picture;

  /// Its owner is deleting it. Parts of it may be gone, so nobody is shown the rest.
  final bool isErasing;
}

/// Server-confirmed books. Never reports cached or unconfirmed data.
abstract interface class BookSource {
  Stream<List<RemoteMembership>> memberships();
  Stream<RemoteLedger> ledger(String ledgerId);
}

class FirestoreBookSource implements BookSource {
  FirestoreBookSource(FirebaseFirestore db, this.uid)
    : _paths = FirestorePaths(db);

  final FirestorePaths _paths;
  final String uid;

  // Metadata changes are needed: without them the server confirming an
  // unchanged cached result would never be reported.
  @override
  Stream<List<RemoteMembership>> memberships() => _paths
      .membershipsOf(uid)
      .snapshots(includeMetadataChanges: true)
      .where((s) => !s.metadata.isFromCache && !s.metadata.hasPendingWrites)
      .map(
        (snapshot) => [
          for (final doc in snapshot.docs)
            if ((doc.data()['ledger_id'], memberRoleFrom(doc.data()['role']))
                case (final String ledgerId, final MemberRole role)
                when isLedgerId(ledgerId))
              RemoteMembership(
                ledgerId: ledgerId,
                role: role,
                active: doc.data()['active'] == true,
              ),
        ],
      )
      .handleError((Object error) => throw remoteFailure(error));

  @override
  Stream<RemoteLedger> ledger(String ledgerId) => _paths
      .ledger(ledgerId)
      .snapshots(includeMetadataChanges: true)
      .where((s) => !s.metadata.isFromCache && !s.metadata.hasPendingWrites)
      .map((snapshot) => _decode(ledgerId, snapshot.data()))
      .where((ledger) => ledger != null)
      .cast<RemoteLedger>()
      .handleError((Object error) => throw remoteFailure(error));

  static RemoteLedger? _decode(String id, Map<String, dynamic>? data) =>
      switch ((
        data?['name'],
        bookKindFrom(data?['kind']),
        data?['owner_uid'],
      )) {
        (final String name, final BookKind kind, final String owner) =>
          RemoteLedger(
            id: id,
            name: name,
            kind: kind,
            ownerUid: owner,
            archived: data?['archived'] == true,
            isErasing: data?['erasing'] == true,
            picture: pictureFrom(switch (data?['photo']) {
              Blob(:final bytes) => bytes,
              final other => other,
            }),
          ),
        _ => null,
      };
}

/// Copies the user's books from the server into their encrypted local store.
/// Screens only ever read the local store.
class BookDirectory {
  BookDirectory(this._db, this._source);

  final AppDatabase _db;
  final BookSource _source;

  /// Emits after each confirmed membership list has been stored. Ends with an
  /// error if the server refuses or cannot be read.
  Stream<void> sync() {
    final ledgers = <String, StreamSubscription<RemoteLedger>>{};
    StreamSubscription<List<RemoteMembership>>? memberships;
    late final StreamController<void> out;
    // Applies updates one at a time and in order.
    var queue = Future<void>.value();
    var stopped = false;

    Future<void> stop() async {
      stopped = true;
      await memberships?.cancel();
      await Future.wait([for (final s in ledgers.values) s.cancel()]);
      ledgers.clear();
    }

    void fail(Object error) {
      if (stopped) return;
      out.addError(error);
      unawaited(stop().then((_) => out.close()));
    }

    void enqueue(Future<void> Function() action) {
      queue = queue.then((_) async {
        if (stopped) return;
        try {
          await action();
        } on Object catch (error) {
          fail(error);
        }
      });
    }

    void apply(List<RemoteMembership> current) {
      final active = {
        for (final m in current)
          if (m.active) m.ledgerId: m,
      };
      for (final id in ledgers.keys.toList()) {
        if (!active.containsKey(id)) unawaited(ledgers.remove(id)!.cancel());
      }
      enqueue(() async {
        await _storeMemberships(current);
        for (final id in active.keys) {
          if (stopped) return;
          ledgers.putIfAbsent(
            id,
            () => _source
                .ledger(id)
                .listen(
                  (ledger) => enqueue(() => _storeLedger(ledger)),
                  onError: (Object error) {
                    unawaited(ledgers.remove(id)?.cancel());
                    // Losing one book is reported by the membership list. Any
                    // other failure means nothing here is up to date.
                    if (error case RemoteFailure(
                      problem: RemoteProblem.denied,
                    )) {
                      return;
                    }
                    fail(error);
                  },
                ),
          );
        }
        if (!stopped) out.add(null);
      });
    }

    out = StreamController<void>(
      onListen: () =>
          memberships = _source.memberships().listen(apply, onError: fail),
      onCancel: stop,
    );
    return out.stream;
  }

  Future<void> _storeMemberships(List<RemoteMembership> current) =>
      _db.transaction(() async {
        final known = await _db.select(_db.books).get();
        final byId = {for (final m in current) m.ledgerId: m};
        for (final row in known) {
          final membership = byId[row.ledgerId];
          if (membership == null) {
            await LedgerStore(_db).forget(row.ledgerId);
            continue;
          }
          final active = membership.active;
          if (row.active && !active) {
            await LedgerStore(_db).seal(row.ledgerId);
          }
          await (_db.update(
            _db.books,
          )..where((b) => b.ledgerId.equals(row.ledgerId))).write(
            BooksCompanion(
              active: Value(active),
              role: Value(membership.role.name),
            ),
          );
        }
        _roles
          ..clear()
          ..addAll({
            for (final m in current)
              if (m.active) m.ledgerId: m.role,
          });
      });

  final Map<String, MemberRole> _roles = {};

  Future<void> _storeLedger(RemoteLedger ledger) async {
    // Access may have ended while this update was waiting.
    final role = _roles[ledger.id];
    if (role == null) return;
    if (ledger.isErasing) return LedgerStore(_db).forget(ledger.id);
    await _db
        .into(_db.books)
        .insertOnConflictUpdate(
          BooksCompanion.insert(
            ledgerId: ledger.id,
            kind: ledger.kind.name,
            name: ledger.name,
            ownerUid: ledger.ownerUid,
            role: role.name,
            active: true,
            archived: Value(ledger.archived),
            // Named even when there is none, so that an old one goes away.
            scene: Value(switch (ledger.picture) {
              ScenePicture(:final scene) => scene.name,
              _ => null,
            }),
            photo: Value(switch (ledger.picture) {
              PhotoPicture(:final jpeg) => jpeg,
              _ => null,
            }),
          ),
        );
  }

  /// Books this user can currently open, by name.
  Stream<List<Book>> watchBooks() =>
      (_db.select(_db.books)
            ..where((b) => b.active.equals(true))
            ..orderBy([
              (b) => OrderingTerm(expression: b.name.lower()),
              (b) => OrderingTerm(expression: b.ledgerId),
            ]))
          .watch()
          .map((rows) => [for (final row in rows) _toBook(row)]);

  static Book _toBook(BookRow row) => Book(
    id: row.ledgerId,
    name: row.name,
    kind: BookKind.values.byName(row.kind),
    ownerUid: row.ownerUid,
    role: MemberRole.values.byName(row.role),
    archived: row.archived,
    picture: pictureFrom(row.photo ?? row.scene),
    withPlace: row.withPlace,
  );

  /// Only for entries that are made on this device.
  Future<void> setWithPlace(String ledgerId, {required bool value}) =>
      (_db.update(_db.books)..where((b) => b.ledgerId.equals(ledgerId))).write(
        BooksCompanion(withPlace: Value(value)),
      );
}

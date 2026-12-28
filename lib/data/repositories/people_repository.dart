import 'package:cloud_firestore/cloud_firestore.dart';

import '../../domain/failures.dart';
import '../../domain/person.dart';
import '../remote/firestore_support.dart';

/// The names in one book. [isConfirmed] once the server has said so, and not only the copy
/// on this device.
typedef BookPeople = ({Map<String, Person> people, bool isConfirmed});

/// Names and pictures of people, for one signed-in user.
///
/// Everybody has one private profile. A copy of it lies in every shared book they are in,
/// because only the members of that book may see it.
abstract interface class PeopleRepository {
  /// The profile of this user. Null when they never chose one.
  Stream<Person?> watchMine();

  Future<void> saveMine(Person me);

  Stream<BookPeople> watchBook(String ledgerId);

  /// Puts the name of this user into a book they are a member of.
  Future<void> introduce(String ledgerId, Person me);
}

class FirestorePeopleRepository implements PeopleRepository {
  FirestorePeopleRepository(FirebaseFirestore db, this.uid)
    : _paths = FirestorePaths(db);

  final FirestorePaths _paths;
  final String uid;

  @override
  Stream<Person?> watchMine() => _paths
      .profile(uid)
      .snapshots(includeMetadataChanges: true)
      // Without a connection “not there” only means that this device does not know.
      .where((s) => s.exists || !s.metadata.isFromCache)
      .map((snapshot) => _decode(snapshot.data()))
      .distinct()
      .handleError((Object error) => throw remoteFailure(error));

  @override
  Future<void> saveMine(Person me) => _write(_paths.profile(uid), me);

  @override
  Stream<BookPeople> watchBook(String ledgerId) => _paths
      .people(ledgerId)
      .snapshots(includeMetadataChanges: true)
      .map(
        (snapshot) => (
          people: {
            for (final doc in snapshot.docs) doc.id: ?_decode(doc.data()),
          },
          isConfirmed: !snapshot.metadata.isFromCache,
        ),
      )
      .handleError((Object error) => throw remoteFailure(error));

  @override
  Future<void> introduce(String ledgerId, Person me) =>
      _write(_paths.people(ledgerId).doc(uid), me);

  Future<void> _write(
    DocumentReference<Map<String, dynamic>> where,
    Person me,
  ) {
    final name = normalizePersonName(me.name);
    if (name == null) throw const RemoteFailure(RemoteProblem.unknown);
    return runOnline(_paths.db, (tx) async {
      tx.set(where, {
        'name': name,
        'avatar': me.avatar?.name ?? '',
        ...auditBy(uid),
      });
    });
  }

  static Person? _decode(Map<String, dynamic>? data) {
    final name = data?['name'];
    // Another app may have stored something else.
    final clean = name is String ? normalizePersonName(name) : null;
    return clean == null
        ? null
        : Person(name: clean, avatar: Avatar.from(data?['avatar']));
  }
}

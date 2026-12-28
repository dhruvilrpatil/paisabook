import 'dart:async';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:paisabook/data/local/account_database_opener.dart';
import 'package:paisabook/data/local/account_namespace.dart';
import 'package:paisabook/data/local/app_database.dart';
import 'package:paisabook/data/local/database_key_store.dart';
import 'package:paisabook/data/local/local_store_exception.dart';
import 'package:paisabook/data/local/store_protection.dart';
import 'package:paisabook/data/place/place_device.dart';
import 'package:paisabook/data/repositories/book_directory.dart';
import 'package:paisabook/data/repositories/erasure_repository.dart';
import 'package:paisabook/data/repositories/invite_repository.dart';
import 'package:paisabook/data/repositories/ledger_repository.dart';
import 'package:paisabook/data/repositories/people_repository.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/data/repositories/settings_repository.dart';
import 'package:paisabook/domain/book.dart';
import 'package:paisabook/domain/book_picture.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/domain/invite.dart';
import 'package:paisabook/domain/person.dart';
import 'package:paisabook/domain/place.dart';

class MemorySecretStore implements SecretStore {
  final values = <String, String>{};
  bool failReads = false;
  bool dropWrites = false;

  @override
  Future<String?> read(String name) async {
    if (failReads) throw Exception('locked');
    return values[name];
  }

  @override
  Future<void> write(String name, String value) async {
    if (!dropWrites) values[name] = value;
  }

  @override
  Future<void> delete(String name) async => values.remove(name);
}

class NoProtection implements StoreProtection {
  const NoProtection();

  @override
  Future<void> protect(Directory directory) async {}
}

class RecordingProtection implements StoreProtection {
  RecordingProtection({this.fails = false});

  final bool fails;
  final folders = <String>[];

  @override
  Future<void> protect(Directory directory) async {
    if (fails) {
      throw const LocalStoreException(LocalStoreProblem.protectionFailed);
    }
    folders.add(directory.path);
  }
}

class FakeSessions implements SessionRepository {
  final controller = StreamController<Session>.broadcast();
  final calls = <String>[];
  Object? failure;
  Object? renewalFailure;

  Future<void> _record(String call) async {
    calls.add(call);
    if (failure case final error?) throw error;
  }

  @override
  Stream<Session> watch() => controller.stream;

  @override
  AccountProfile? profile;

  /// Whether somebody chooses an account on the page of Google.
  bool choosesGoogle = true;

  @override
  Future<bool> signInWithGoogle() async {
    await _record('google');
    return choosesGoogle;
  }

  /// Whether the email to verify an address can be sent.
  bool sendsMail = true;

  @override
  Future<bool> register(String email, String password) async {
    await _record('register');
    return sendsMail;
  }

  @override
  Future<void> signIn(String email, String password) => _record('signIn');

  @override
  Future<void> sendVerificationEmail() => _record('sendVerificationEmail');

  @override
  Future<bool> refreshVerification() async {
    await _record('refreshVerification');
    return false;
  }

  @override
  Future<void> sendPasswordReset(String email) => _record('reset');

  @override
  Future<void> renewToken() async {
    await _record('renewToken');
    if (renewalFailure case final error?) throw error;
  }

  /// Whether somebody goes on when Google asks once more who they are.
  bool confirms = true;

  /// Why the account itself cannot be deleted.
  Object? deletionFailure;

  @override
  Future<bool> confirmIdentity({String? password}) async {
    await _record(password == null ? 'confirm by Google' : 'confirm $password');
    return confirms;
  }

  @override
  Future<void> deleteAccount() async {
    await _record('delete account');
    if (deletionFailure case final error?) throw error;
    controller.add(const SignedOut());
  }

  /// How often somebody looked whether the account is still there.
  int checks = 0;

  @override
  Future<void> checkAccount() async => checks++;

  @override
  Future<void> signOut() => _record('signOut');
}

/// Opens a separate in-memory database per account and records what happened.
class FakeOpener implements AccountDatabaseOpener {
  final opened = <String>[];
  final closed = <String>[];

  /// Those that were deleted, and whether they were closed by then.
  final erased = <(String, {bool wasClosed})>[];

  @override
  Future<void> erase(AccountNamespace namespace) async => erased.add((
    namespace.uid,
    wasClosed:
        closed.where((uid) => uid == namespace.uid).length ==
        opened.where((uid) => uid == namespace.uid).length,
  ));
  LocalStoreProblem? problem;
  int unsent = 0;

  @override
  bool keepsData = true;

  @override
  Future<AppDatabase> open(AccountNamespace namespace) async {
    if (problem case final value?) throw LocalStoreException(value);
    opened.add(namespace.uid);
    final db = _TrackedDatabase(() => closed.add(namespace.uid));
    if (namespace.uid != 'empty') {
      await db
          .into(db.books)
          .insert(
            BooksCompanion.insert(
              ledgerId: namespace.uid,
              kind: 'personal',
              name: 'Book of ${namespace.uid}',
              ownerUid: namespace.uid,
              role: 'admin',
              active: true,
            ),
          );
    }
    for (var i = 0; i < unsent; i++) {
      await db.into(db.outbox).insert(queuedChange('op-$i'));
    }
    return db;
  }
}

OutboxCompanion queuedChange(String opId, {String state = 'queued'}) =>
    OutboxCompanion.insert(
      ledgerId: 'ledger',
      opId: opId,
      entryId: opId,
      originalUid: 'alice',
      baseId: '',
      kind: 'create',
      payload: '{}',
      state: state,
    );

class _TrackedDatabase extends AppDatabase {
  _TrackedDatabase(this.onClose) : super(NativeDatabase.memory());

  final void Function() onClose;

  @override
  Future<void> close() {
    onClose();
    return super.close();
  }
}

class FakeBookSource implements BookSource {
  final membershipUpdates =
      StreamController<List<RemoteMembership>>.broadcast();
  final ledgerUpdates = StreamController<RemoteLedger>.broadcast();
  final watched = <String>[];

  @override
  Stream<List<RemoteMembership>> memberships() => membershipUpdates.stream;

  @override
  Stream<RemoteLedger> ledger(String ledgerId) {
    watched.add(ledgerId);
    return ledgerUpdates.stream.where((ledger) => ledger.id == ledgerId);
  }
}

class FakeLedgers implements LedgerRepository {
  final drafts = <BookDraft>[];
  final pictures = <BookPicture?>[];
  final calls = <String>[];
  final members = StreamController<List<Member>>.broadcast();
  Object? failure;

  void _failIfAsked() {
    if (failure case final error?) throw error;
  }

  @override
  Future<void> create(BookDraft draft) async {
    drafts.add(draft);
    _failIfAsked();
  }

  @override
  Future<void> rename(String ledgerId, String name) async {
    calls.add('rename $name');
    _failIfAsked();
  }

  @override
  Future<void> setPicture(String ledgerId, BookPicture? picture) async {
    calls.add('picture');
    pictures.add(picture);
    _failIfAsked();
  }

  @override
  Future<void> setArchived(String ledgerId, {required bool archived}) async {
    calls.add('archived $archived');
    _failIfAsked();
  }

  @override
  Stream<List<Member>> watchMembers(String ledgerId) => members.stream;

  @override
  Future<void> updateMember(
    String ledgerId,
    String memberUid, {
    required MemberRole role,
    required bool active,
  }) async {
    calls.add('member $memberUid ${role.name} $active');
    _failIfAsked();
  }
}

/// Names on a server that answers at once, also with changes.
class FakePeople implements PeopleRepository {
  Person? mine;
  final books = <String, Map<String, Person>>{};
  final calls = <String>[];
  Object? failure;

  /// Why nothing can be read, as with Rules that do not know profiles yet.
  Object? refusal;

  /// Without a connection the server never says what it has.
  bool isConnected = true;
  final _changes = StreamController<void>.broadcast();
  final String uid = 'alice';

  void connect() {
    isConnected = true;
    _changes.add(null);
  }

  void put(String ledgerId, String who, Person person) {
    (books[ledgerId] ??= {})[who] = person;
    _changes.add(null);
  }

  @override
  Stream<Person?> watchMine() async* {
    if (refusal case final error?) throw error;
    if (isConnected) yield mine;
    yield* _changes.stream.where((_) => isConnected).map((_) => mine);
  }

  @override
  Future<void> saveMine(Person me) async {
    calls.add('mine ${me.name} ${me.avatar?.name}');
    if (failure case final error?) throw error;
    mine = me;
    _changes.add(null);
  }

  @override
  Stream<BookPeople> watchBook(String ledgerId) async* {
    BookPeople now() => (people: {...?books[ledgerId]}, isConfirmed: true);
    yield now();
    yield* _changes.stream.map((_) => now());
  }

  @override
  Future<void> introduce(String ledgerId, Person me) async {
    calls.add('book ${ledgerId.substring(0, 1)} ${me.name}');
    if (failure case final error?) throw error;
    put(ledgerId, uid, me);
  }
}

/// The settings of one account on a server that answers at once. More than one device may use
/// it.
class FakeSettings implements SettingsRepository {
  final books = <String, String>{};
  int writes = 0;
  Object? failure;

  /// Without one the server never says what it has.
  bool isConnected = true;
  final _changes = StreamController<void>.broadcast();

  void connect({required bool value}) {
    isConnected = value;
    _changes.add(null);
  }

  void put(String ledgerId, String text) {
    books[ledgerId] = text;
    _changes.add(null);
  }

  @override
  Stream<String> watch(String ledgerId) async* {
    if (isConnected) yield books[ledgerId] ?? '';
    yield* _changes.stream
        .where((_) => isConnected)
        .map((_) => books[ledgerId] ?? '');
  }

  @override
  Future<void> save(
    String ledgerId,
    String text, {
    required String known,
  }) async {
    if (failure case final error?) throw error;
    if (!isConnected) throw const RemoteFailure(RemoteProblem.offline);
    if ((books[ledgerId] ?? '') != known) {
      throw const RemoteFailure(RemoteProblem.conflict);
    }
    writes++;
    put(ledgerId, text);
  }
}

/// Deletes nothing, and goes on only when the test says so.
class FakeErasure implements ErasureRepository {
  int started = 0;
  StreamController<ErasureStep>? _steps;

  @override
  Stream<ErasureStep> erase() {
    started++;
    return (_steps = StreamController<ErasureStep>()).stream;
  }

  void step(String? book, int done, int total) =>
      _steps!.add((book: book, done: done, total: total));

  void fail(Object error) => _steps!.addError(error);

  Future<void> finish() => _steps!.close();
}

/// A device that says where it is when the test tells it to.
class FakePlaceDevice implements PlaceDevice {
  StreamController<Fix>? _found;
  int asked = 0;
  bool explained = true;
  PlacePermission state = PlacePermission.granted;

  /// What its owner answers.
  PlacePermission answer = PlacePermission.granted;
  final questions = <String>[];

  bool get isLooking => _found?.hasListener ?? false;

  @override
  Stream<Fix> watch() {
    asked++;
    return (_found = StreamController<Fix>()).stream;
  }

  /// [north] in metres from the beach.
  void find(double accuracy, {double north = 0}) => _found!.add((
    place: Place.measured(15.299326 + north / 111195, 74.123996, accuracy)!,
    at: DateTime.now(),
  ));

  void fail(PlaceProblem problem) => _found!.addError(PlaceFailure(problem));

  @override
  Future<PlacePermission> permission() async => state;

  @override
  Future<PlacePermission> ask() async {
    questions.add('asked');
    return state = answer;
  }

  @override
  Future<bool> wasExplained() async => explained;

  @override
  Future<void> rememberExplained() async => explained = true;
}

class FakeInvites implements InviteRepository {
  final calls = <String>[];
  final status = StreamController<InviteStatus>.broadcast();
  Object? failure;

  @override
  Stream<InviteStatus> watch(String ledgerId) => status.stream;

  @override
  Future<void> issue(
    String ledgerId, {
    required int hours,
    required InviteStatus current,
  }) async {
    calls.add('issue $hours ${current.code}');
    if (failure case final error?) throw error;
  }

  @override
  Future<void> revoke(String ledgerId) async => calls.add('revoke');

  @override
  Future<JoinResult> join(String input) async {
    calls.add('join');
    if (failure case final error?) throw error;
    return JoinResult(ledgerId: 'a' * 32, alreadyMember: false);
  }
}

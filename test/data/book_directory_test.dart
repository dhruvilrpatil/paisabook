import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:paisabook/data/local/app_database.dart';
import 'package:paisabook/data/local/ledger_store.dart';
import 'package:paisabook/data/repositories/book_directory.dart';
import 'package:paisabook/domain/book.dart';
import 'package:paisabook/domain/book_picture.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/domain/pending_change.dart';

import '../support/entry_fixtures.dart';
import '../support/fakes.dart';

final a = 'a' * 32;
final b = 'b' * 32;

RemoteMembership membership(
  String id, {
  MemberRole role = MemberRole.editor,
  bool active = true,
}) => RemoteMembership(ledgerId: id, role: role, active: active);

RemoteLedger ledger(
  String id,
  String name, {
  bool archived = false,
  bool isErasing = false,
  BookPicture? picture,
}) => RemoteLedger(
  id: id,
  name: name,
  kind: BookKind.group,
  ownerUid: 'owner',
  archived: archived,
  isErasing: isErasing,
  picture: picture,
);

void main() {
  late AppDatabase db;
  late FakeBookSource source;
  late BookDirectory directory;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    source = FakeBookSource();
    directory = BookDirectory(db, source);
  });
  tearDown(() => db.close());

  Future<void> settle() => pumpEventQueue(times: 50);
  Future<List<Book>> books() => directory.watchBooks().first;

  test('stores confirmed books and follows changes to them', () async {
    var confirmations = 0;
    final sync = directory.sync().listen((_) => confirmations++);
    await settle();
    source.membershipUpdates.add([
      membership(a),
      membership(b, role: MemberRole.viewer),
    ]);
    await settle();
    expect(confirmations, 1);
    source.ledgerUpdates
      ..add(ledger(a, 'Trip'))
      ..add(ledger(b, 'Home'));
    await settle();
    expect((await books()).map((x) => (x.name, x.role)), [
      ('Home', MemberRole.viewer),
      ('Trip', MemberRole.editor),
    ]);

    source.ledgerUpdates.add(ledger(a, 'Goa', archived: true));
    source.membershipUpdates.add([
      membership(a, role: MemberRole.viewer),
      membership(b, role: MemberRole.viewer),
    ]);
    await settle();
    final goa = (await books()).firstWhere((x) => x.id == a);
    expect(
      (goa.name, goa.archived, goa.role),
      ('Goa', true, MemberRole.viewer),
    );
    expect(source.watched, [a, b], reason: 'one listener per book');
    await sync.cancel();
  });

  test('the picture of a book is kept, follows the server and goes', () async {
    final photo = PhotoPicture(
      img.encodeJpg(img.Image(width: 256, height: 256)),
    );
    final sync = directory.sync().listen((_) {});
    await settle();
    source.membershipUpdates.add([membership(a)]);
    await settle();
    for (final picture in [
      const ScenePicture(Scene.beach),
      photo,
      const ScenePicture(Scene.city),
      null,
      photo,
    ]) {
      source.ledgerUpdates.add(ledger(a, 'Trip', picture: picture));
      await settle();
      expect((await books()).single.picture, picture);
    }
    // Without a connection it is still there.
    final offline = BookDirectory(db, FakeBookSource());
    expect((await offline.watchBooks().first).single.picture, photo);

    // Whoever loses access loses the photo as well.
    source.membershipUpdates.add([membership(a, active: false)]);
    await settle();
    final row = await db.select(db.books).getSingle();
    expect((row.photo, row.scene), (null, null));
    await sync.cancel();
  });

  test('a photo this device could not open is left out', () async {
    // As if a newer or a changed app had written it.
    await db
        .into(db.books)
        .insert(
          BooksCompanion.insert(
            ledgerId: a,
            kind: 'group',
            name: 'Trip',
            ownerUid: 'owner',
            role: 'viewer',
            active: true,
            photo: Value(Uint8List.fromList([1, 2, 3])),
          ),
        );
    expect((await books()).single.picture, isNull);
  });

  test('a suspended or missing membership hides the book at once', () async {
    final sync = directory.sync().listen((_) {});
    await settle();
    source.membershipUpdates.add([membership(a), membership(b)]);
    await settle();
    source.ledgerUpdates
      ..add(ledger(a, 'Trip'))
      ..add(ledger(b, 'Home'));
    await settle();

    source.membershipUpdates.add([membership(a, active: false)]);
    // A late update for a book the user has just lost must not bring it back.
    source.ledgerUpdates.add(ledger(a, 'Trip'));
    await settle();
    expect(await books(), isEmpty);

    source.membershipUpdates.add([membership(a, role: MemberRole.viewer)]);
    await settle();
    expect((await books()).single.role, MemberRole.viewer);
    await sync.cancel();
  });

  test('a book that its owner erased leaves nothing of itself', () async {
    final store = LedgerStore(db);
    final sync = directory.sync().listen((_) {});
    await settle();
    source.membershipUpdates.add([membership(a), membership(b)]);
    await settle();
    source.ledgerUpdates
      ..add(ledger(a, 'Trip'))
      ..add(ledger(b, 'Home'));
    await settle();
    await store.applySnapshot(a, [created(1, credit(500), at: 1)]);
    await store.save(a, created(2, debit(100)));

    source.membershipUpdates.add([membership(b)]);
    await settle();
    expect((await db.select(db.books).get()).single.name, 'Home');
    expect(await db.select(db.acceptedEvents).get(), isEmpty);
    expect(await db.select(db.entryViews).get(), isEmpty);
    // Only what this person wrote themselves waits until they have seen it.
    expect(
      (await store.watchPending().first).single.state,
      OutboxState.blocked,
    );
    await sync.cancel();
  });

  test('a book in the middle of being erased is shown to nobody', () async {
    final store = LedgerStore(db);
    final sync = directory.sync().listen((_) {});
    await settle();
    source.membershipUpdates.add([membership(a, role: MemberRole.admin)]);
    await settle();
    source.ledgerUpdates.add(ledger(a, 'Trip'));
    await settle();
    await store.applySnapshot(a, [created(1, credit(500), at: 1)]);
    source.ledgerUpdates.add(
      ledger(a, 'Trip', archived: true, isErasing: true),
    );
    await settle();
    expect(await books(), isEmpty);
    expect(await db.select(db.acceptedEvents).get(), isEmpty);
    // Its owner is still a member until the very end, which must not bring it back.
    source.membershipUpdates.add([membership(a, role: MemberRole.admin)]);
    await settle();
    expect(await books(), isEmpty);
    await sync.cancel();
  });

  test('books stay readable with no connection at all', () async {
    final sync = directory.sync().listen((_) {});
    await settle();
    source.membershipUpdates.add([membership(a)]);
    await settle();
    source.ledgerUpdates.add(ledger(a, 'Trip'));
    await settle();
    await sync.cancel();

    final offline = BookDirectory(db, FakeBookSource());
    expect((await offline.watchBooks().first).single.name, 'Trip');
  });

  test('a server failure ends the sync and changes nothing stored', () async {
    final errors = <Object>[];
    var done = false;
    directory.sync().listen(
      (_) {},
      onError: errors.add,
      onDone: () => done = true,
    );
    await settle();
    source.membershipUpdates.add([membership(a)]);
    await settle();
    source.ledgerUpdates.add(ledger(a, 'Trip'));
    await settle();
    source.membershipUpdates.addError(const RemoteFailure(RemoteProblem.quota));
    await settle();
    expect(errors, hasLength(1));
    expect(done, isTrue);
    source.membershipUpdates.add([]);
    await settle();
    expect(await books(), hasLength(1));
  });

  test('losing one book does not stop the others', () async {
    final errors = <Object>[];
    final sync = directory.sync().listen((_) {}, onError: errors.add);
    await settle();
    source.membershipUpdates.add([membership(a)]);
    await settle();
    source.ledgerUpdates.addError(const RemoteFailure(RemoteProblem.denied));
    await settle();
    expect(errors, isEmpty);
    await sync.cancel();
  });

  test(
    'losing access removes shared data and keeps my unsent changes',
    () async {
      final store = LedgerStore(db);
      final sync = directory.sync().listen((_) {});
      await settle();
      source.membershipUpdates.add([membership(a)]);
      await settle();
      source.ledgerUpdates.add(ledger(a, 'Trip'));
      await settle();
      await store.applySnapshot(a, [created(1, credit(500), at: 1)]);
      await store.save(a, created(2, debit(100)));
      expect(await store.countUnsent(), 1);

      source.membershipUpdates.add([membership(a, active: false)]);
      await settle();
      expect(await db.select(db.acceptedEvents).get(), isEmpty);
      expect(await db.select(db.entryViews).get(), isEmpty);
      expect(await db.select(db.bookTotals).get(), isEmpty);
      expect(await store.sendable(), isEmpty);
      final kept = (await store.watchPending().first).single;
      expect(kept.state, OutboxState.blocked);
      expect(kept.reason, OutboxReason.access);
      expect(kept.event.patch.money, debit(100));

      // Restored: nothing is sent until the book is back and the user asks.
      source.membershipUpdates.add([membership(a)]);
      await settle();
      expect(await store.sendable(), isEmpty);
      await expectLater(
        store.resume(kept.sequence),
        throwsA(isA<SaveFailure>()),
      );
      await store.applySnapshot(a, [created(1, credit(500), at: 1)]);
      await store.resume(kept.sequence);
      expect((await store.sendable()).single.event.opId, opId(2));
      expect(await store.matchesReplay(a), isTrue);
      await sync.cancel();
    },
  );
}

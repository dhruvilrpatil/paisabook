import 'dart:async';

import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/data/local/app_database.dart';
import 'package:paisabook/data/local/ledger_store.dart';
import 'package:paisabook/domain/book_settings.dart';
import 'package:paisabook/domain/category.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/sync/settings_sync.dart';

import '../support/fakes.dart';

final book = 'a' * 32;

/// One device of the account, with the book open or not.
class _Device {
  _Device(this.server) : db = AppDatabase(NativeDatabase.memory());

  final AppDatabase db;
  final FakeSettings server;
  late final store = LedgerStore(db);
  StreamSubscription<void>? _open;
  final errors = <Object>[];

  Future<void> join() => db
      .into(db.books)
      .insert(
        BooksCompanion.insert(
          ledgerId: book,
          kind: 'group',
          name: 'Trip',
          ownerUid: 'alice',
          role: 'admin',
          active: true,
        ),
      );

  void open({Duration again = const Duration(seconds: 5)}) =>
      _open = SettingsSync(
        store,
        server,
        again: again,
      ).run(book).listen((_) {}, onError: errors.add);

  Future<void> close() async => _open?.cancel();

  Future<Set<Category>> get categories async =>
      (await store.watchCategories(book).first).toSet();
  Future<List<String>> get order => store.watchCategoryOrder(book).first;
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  const petrol = Category('Petrol', tone: 40, limitMinor: 500000);
  const tea = Category('Tea', tone: 41);
  late FakeSettings server;
  late _Device phone;
  late _Device web;

  Future<void> settle() => pumpEventQueue(times: 200);

  setUp(() async {
    server = FakeSettings();
    phone = _Device(server);
    web = _Device(server);
    for (final each in [phone, web]) {
      await each.join();
      addTearDown(() async {
        await each.close();
        await each.db.close();
      });
    }
  });

  test('what was there before is sent once, and reaches the other', () async {
    // From the time when it stayed on the phone.
    await phone.store.saveCategories(book, keep: [petrol]);
    await phone.store.saveCategoryOrder(book, ['petrol', 'food']);
    phone.open();
    await settle();
    expect(server.writes, 1);
    web.open();
    await settle();
    expect(await web.categories, {petrol});
    expect(await web.order, ['petrol', 'food']);
    expect(server.writes, 1, reason: 'reading sends nothing');
  });

  test('a change shows on the other device while both are open', () async {
    phone.open();
    web.open();
    await settle();
    await web.store.saveCategories(book, keep: [tea]);
    await settle();
    expect(await phone.categories, {tea});
    await phone.store.saveCategories(book, keep: [petrol], gone: [tea]);
    await settle();
    expect(await web.categories, {petrol});
    await web.store.saveCategoryOrder(book, ['petrol']);
    await settle();
    expect(await phone.order, ['petrol']);
    expect(server.writes, 3, reason: 'and none of them answers the other');
  });

  test('changes made without a connection come together', () async {
    phone.open();
    web.open();
    await settle();
    server.connect(value: false);
    await phone.store.saveCategories(book, keep: [petrol]);
    await web.store.saveCategories(book, keep: [tea]);
    await settle();
    expect(server.books, isEmpty);
    server.connect(value: true);
    await settle();
    expect(await phone.categories, {petrol, tea});
    expect(await web.categories, {petrol, tea});
    expect(
      BookSettings.tryParse(server.books[book]!)!.categories.keys.toSet(),
      {'petrol', 'tea'},
    );
  });

  test('what was changed while the book was closed is not lost', () async {
    phone.open();
    web.open();
    await phone.store.saveCategories(book, keep: [petrol, tea]);
    await settle();
    await phone.close();
    await phone.store.saveCategories(book, gone: [tea]);
    await web.store.saveCategoryOrder(book, ['tea']);
    await settle();
    phone.open();
    await settle();
    for (final each in [phone, web]) {
      expect(await each.categories, {petrol});
      expect(await each.order, ['tea']);
    }
  });

  test('a failure keeps it here, and the next chance sends it', () async {
    phone.open();
    await settle();
    server.failure = const RemoteFailure(RemoteProblem.offline);
    await phone.store.saveCategories(book, keep: [petrol]);
    await settle();
    expect(server.books, isEmpty);
    expect(await phone.categories, {petrol});
    expect(phone.errors, isEmpty);
    server.failure = null;
    server.connect(value: true);
    await settle();
    expect(server.writes, 1);
  });

  test('it tries again by itself, unless the server refused', () async {
    phone.open(again: const Duration(milliseconds: 5));
    await settle();
    for (final (problem, writes) in [
      (RemoteProblem.offline, 1),
      (RemoteProblem.denied, 1),
      (RemoteProblem.unknown, 2),
    ]) {
      server.failure = RemoteFailure(problem);
      await phone.store.saveCategories(
        book,
        keep: [Category(problem.name, tone: 40 + problem.index)],
      );
      await settle();
      // Nobody says that it would work now.
      server.failure = null;
      await Future<void>.delayed(const Duration(milliseconds: 200));
      expect(server.writes, writes, reason: problem.name);
    }
    expect(phone.errors, isEmpty);
    expect(
      BookSettings.tryParse(server.books[book]!)!.categories,
      hasLength(3),
      reason: 'the next one takes along what was refused',
    );
  });

  test('what a newer app wrote stays as it is', () async {
    const later = '{"v":2,"new":true}';
    server.put(book, later);
    phone.open();
    await phone.store.saveCategories(book, keep: [petrol]);
    await settle();
    expect(server.books[book], later);
    expect(await phone.categories, {petrol});
  });

  test('a book without access is left alone', () async {
    server.put(book, BookSettings(categories: const [petrol]).text);
    await phone.store.seal(book);
    await phone.db
        .update(phone.db.books)
        .write(const BooksCompanion(active: Value(false)));
    phone.open();
    await settle();
    expect(await phone.categories, isEmpty);
  });
}

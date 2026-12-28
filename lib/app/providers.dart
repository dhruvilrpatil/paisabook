import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseFirestore;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../bootstrap/app_environment.dart';
import '../bootstrap/safe_log.dart';
import '../bootstrap/test_people.dart';
import '../bootstrap/test_verification.dart';
import '../data/local/account_database_opener.dart';
import '../data/local/account_namespace.dart';
import '../data/local/app_database.dart';
import '../data/local/ledger_store.dart';
import '../data/local/platform_opener.dart';
import '../data/photo/photo_source.dart';
import '../data/remote/firestore_support.dart' show clearServerCache;
import '../data/repositories/book_directory.dart';
import '../data/repositories/erasure_repository.dart';
import '../data/repositories/invite_repository.dart';
import '../data/repositories/ledger_repository.dart';
import '../data/repositories/people_repository.dart';
import '../data/repositories/session_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../domain/book.dart';
import '../domain/category.dart';
import '../domain/entry_event.dart';
import '../domain/failures.dart';
import '../domain/invite.dart';
import '../domain/money.dart' show Direction;
import '../domain/pending_change.dart';
import '../domain/person.dart';
import '../domain/sync_status.dart';
import '../sync/book_feed.dart';
import '../sync/event_source.dart';
import '../sync/outbox_worker.dart';
import '../sync/settings_sync.dart';

/// Set once startup has succeeded.
final appConfigProvider = Provider<AppConfig>(
  (ref) => throw StateError('The app configuration is not loaded'),
);

final safeLogProvider = Provider<SafeLog>((ref) => const SafeLog());

final sessionRepositoryProvider = Provider<SessionRepository>(
  (ref) => FirebaseSessionRepository(
    FirebaseAuth.instance,
    googleClientId: ref.watch(appConfigProvider).googleClientId,
  ),
);

/// Verifies the signed-in account during local testing, where no email is sent.
/// Null in every environment with real accounts.
final testVerificationProvider = Provider<Future<void> Function()?>((ref) {
  final emulator = ref.watch(appConfigProvider).authEmulator;
  return emulator == null
      ? null
      : () => verifyTestAccount(emulator, FirebaseAuth.instance);
});

/// Stands in for the page of Google during local testing. Null in every environment with
/// real accounts.
final testPeopleProvider = Provider<Future<void> Function(TestPerson)?>(
  (ref) => ref.watch(appConfigProvider).authEmulator == null
      ? null
      : (person) => signInAsTestPerson(FirebaseAuth.instance, person),
);

/// Stands in for Google when somebody confirms who they are during local testing. Null in every
/// environment with real accounts.
final testConfirmationProvider = Provider<Future<void> Function()?>(
  (ref) => ref.watch(appConfigProvider).authEmulator == null
      ? null
      : () => confirmAsTestPerson(FirebaseAuth.instance),
);

/// Whether the last email to verify an address could be handed over. Null when none was
/// sent since the app started.
final verificationMailProvider = NotifierProvider<VerificationMail, bool?>(
  VerificationMail.new,
);

class VerificationMail extends Notifier<bool?> {
  @override
  bool? build() => null;

  void record({required bool? sent}) => state = sent;
}

final sessionProvider = StreamProvider<Session>(
  (ref) => ref.watch(sessionRepositoryProvider).watch(),
);

/// Who is signed in, for the page about their own account.
final profileProvider = Provider<AccountProfile?>((ref) {
  ref.watch(sessionProvider);
  return ref.watch(sessionRepositoryProvider).profile;
});

/// The verified account whose data may be shown, or null.
final accountProvider = Provider<AccountNamespace?>((ref) {
  final session = ref.watch(sessionProvider);
  // On a session error, lock. Never keep the previous account open.
  if (session.hasError) return null;
  return switch (session.value) {
    VerifiedSession(:final uid) => AccountNamespace(
      projectId: ref.watch(appConfigProvider).projectId,
      uid: uid,
    ),
    _ => null,
  };
});

final databaseOpenerProvider = Provider<AccountDatabaseOpener>(
  (ref) => platformDatabaseOpener(),
);

/// Lets a transaction that is already running finish, then closes.
Future<void> _closeAfterWork(AppDatabase database) async {
  try {
    await database.transaction(() async {});
  } on Object {
    // It is being closed anyway.
  }
  await database.close();
}

/// One account's open database. Every account has its own instance, and it is
/// closed as soon as nothing for that account is on screen.
final accountDatabaseProvider = FutureProvider.autoDispose
    .family<AppDatabase, AccountNamespace>((ref, account) async {
      // Locked is not an error: there is simply no database to give out.
      Future<AppDatabase> locked() => Completer<AppDatabase>().future;
      if (ref.watch(accountProvider) != account) return locked();
      final log = ref.watch(safeLogProvider);
      var disposed = false;
      AppDatabase? opened;
      ref.onDispose(() {
        disposed = true;
        if (opened case final database?) unawaited(_closeAfterWork(database));
      });
      try {
        final database = await ref.watch(databaseOpenerProvider).open(account);
        if (disposed) {
          await database.close();
          return await locked();
        }
        log.record(LogEvent.localStoreOpened);
        return opened = database;
      } on Object catch (error) {
        if (!disposed) log.record(LogEvent.localStoreFailed, error: error);
        rethrow;
      }
    });

final ledgerRepositoryProvider = Provider.autoDispose
    .family<LedgerRepository, AccountNamespace>(
      (ref, account) =>
          FirestoreLedgerRepository(FirebaseFirestore.instance, account.uid),
    );

/// Shows the pictures of this device to choose one. Null where that does not work yet.
final photoSourceProvider = Provider<Future<Uint8List?> Function()?>(
  (_) => canChoosePhoto ? choosePhoto : null,
);

final inviteRepositoryProvider = Provider.autoDispose
    .family<InviteRepository, AccountNamespace>(
      (ref, account) =>
          FirestoreInviteRepository(FirebaseFirestore.instance, account.uid),
    );

final peopleRepositoryProvider = Provider.autoDispose
    .family<PeopleRepository, AccountNamespace>(
      (ref, account) =>
          FirestorePeopleRepository(FirebaseFirestore.instance, account.uid),
    );

final settingsRepositoryProvider = Provider.autoDispose
    .family<SettingsRepository, AccountNamespace>(
      (ref, account) =>
          FirestoreSettingsRepository(FirebaseFirestore.instance, account.uid),
    );

final erasureRepositoryProvider = Provider.autoDispose
    .family<ErasureRepository, AccountNamespace>(
      (ref, account) =>
          FirestoreErasureRepository(FirebaseFirestore.instance, account.uid),
    );

/// Throws away what the library of the server keeps on a phone, once an account is deleted.
final serverCacheProvider = Provider<Future<void> Function()>(
  (_) =>
      () => clearServerCache(FirebaseFirestore.instance),
);

final bookSourceProvider = Provider.autoDispose
    .family<BookSource, AccountNamespace>(
      (ref, account) =>
          FirestoreBookSource(FirebaseFirestore.instance, account.uid),
    );

final bookDirectoryProvider = FutureProvider.autoDispose
    .family<BookDirectory, AccountNamespace>(
      (ref, account) async => BookDirectory(
        await ref.watch(accountDatabaseProvider(account).future),
        ref.watch(bookSourceProvider(account)),
      ),
    );

final ledgerStoreProvider = FutureProvider.autoDispose
    .family<LedgerStore, AccountNamespace>(
      (ref, account) async =>
          LedgerStore(await ref.watch(accountDatabaseProvider(account).future)),
    );

final eventSourceProvider = Provider.autoDispose
    .family<EventSource, AccountNamespace>(
      (ref, account) => FirestoreEventSource(FirebaseFirestore.instance),
    );

/// Sends this account's saved changes while the account is open. Another
/// account never sees or sends them.
final outboxWorkerProvider = FutureProvider.autoDispose
    .family<OutboxWorker, AccountNamespace>((ref, account) async {
      final log = ref.watch(safeLogProvider);
      final worker = OutboxWorker(
        await ref.watch(ledgerStoreProvider(account).future),
        ref.watch(eventSourceProvider(account)),
        renewToken: ref.watch(sessionRepositoryProvider).renewToken,
        onError: (error) => log.record(LogEvent.syncFailed, error: error),
      );
      ref.onDispose(worker.stop);
      worker.start();
      return worker;
    });

/// Counts how often the app came back to the foreground.
final resumeProvider = NotifierProvider<ResumeCounter, int>(ResumeCounter.new);

class ResumeCounter extends Notifier<int> {
  @override
  int build() => 0;

  void record() => state++;
}

/// How long to wait before listening again after a failure. Null means only
/// when the app is opened again or the user asks.
typedef ListenAgain = Duration? Function(RemoteProblem problem, int attempt);

final listenAgainProvider = Provider<ListenAgain>((ref) => listenAgainAfter);

Duration? listenAgainAfter(RemoteProblem problem, int attempt) {
  final step = min(5 << min(attempt - 1, 4), 60);
  return switch (problem) {
    RemoteProblem.denied => null,
    RemoteProblem.quota => Duration(minutes: step),
    _ => Duration(seconds: step),
  };
}

/// Keeps a server listener going for as long as its screen is open.
///
/// A listener ends for good at its first error, so every error is reported and
/// then followed by a new listener. A refusal may only mean an old sign-in
/// token: that is renewed once before the refusal is believed.
Stream<T> _keepListening<T>(Ref ref, Stream<T> Function() listen) async* {
  final sessions = ref.watch(sessionRepositoryProvider);
  final again = ref.watch(listenAgainProvider);
  var renewed = false;
  var attempt = 0;
  while (true) {
    final Object failure;
    final alive = Stopwatch()..start();
    try {
      await for (final value in _whileUsed(ref, listen())) {
        yield value;
      }
      return;
    } on Object catch (error) {
      failure = error;
    }
    final problem = failure is RemoteFailure
        ? failure.problem
        : RemoteProblem.unknown;
    if (problem == RemoteProblem.denied && !renewed) {
      renewed = true;
      try {
        await sessions.renewToken();
        continue;
      } on Object {
        // Without a new token the refusal stands.
      }
    }
    if (alive.elapsed > const Duration(minutes: 1)) attempt = 0;
    yield* Stream<T>.error(failure);
    await _nextChance(ref, again(problem, ++attempt));
    renewed = false;
  }
}

/// Ends [source] as soon as nobody needs it any more. A generator that waits for the next
/// value does not notice that by itself, and would keep the connection until then.
Stream<T> _whileUsed<T>(Ref ref, Stream<T> source) {
  StreamSubscription<T>? listening;
  late final StreamController<T> out;
  Future<void> stop() async {
    await listening?.cancel();
    if (!out.isClosed) await out.close();
  }

  out = StreamController<T>(
    onListen: () => listening = source.listen(
      out.add,
      onError: out.addError,
      onDone: out.close,
    ),
    onPause: () => listening?.pause(),
    onResume: () => listening?.resume(),
    onCancel: () => listening?.cancel(),
  );
  ref.onDispose(() => unawaited(stop()));
  return out.stream;
}

/// Completes after [delay], or as soon as the app is opened again.
Future<void> _nextChance(Ref ref, Duration? delay) {
  final done = Completer<void>();
  void finish() {
    if (!done.isCompleted) done.complete();
  }

  final timer = delay == null ? null : Timer(delay, finish);
  final resumed = ref.listen(resumeProvider, (_, _) => finish());
  ref.onDispose(() => timer?.cancel());
  return done.future.whenComplete(() {
    timer?.cancel();
    resumed.close();
  });
}

typedef BookKey = (AccountNamespace, String);

/// The live connection to one open book.
final bookFeedProvider = StreamProvider.autoDispose.family<FeedState, BookKey>((
  ref,
  key,
) async* {
  final (account, ledgerId) = key;
  final store = await ref.watch(ledgerStoreProvider(account).future);
  final source = ref.watch(eventSourceProvider(account));
  final worker = await ref.watch(outboxWorkerProvider(account).future);
  yield* _keepListening(ref, () {
    var connected = false;
    return BookFeed(store, source).run(ledgerId).map((state) {
      final live = state == FeedState.live || state == FeedState.sending;
      if (live && !connected) worker.connectionReturned();
      connected = live;
      return state;
    });
  });
});

/// Keeps the sums of a closed book up to date while the list of books is on screen. Only
/// what is newer than the copy on this device is read, because every read counts towards
/// the quota. A minute of overlap covers events that were confirmed out of order.
final bookNewsProvider = StreamProvider.autoDispose.family<void, BookKey>((
  ref,
  key,
) async* {
  final (account, ledgerId) = key;
  final store = await ref.watch(ledgerStoreProvider(account).future);
  final source = ref.watch(eventSourceProvider(account));
  yield* _keepListening(ref, () async* {
    final newest = await store.newestTime(ledgerId);
    if (newest == null) return;
    yield* source
        .watchSince(ledgerId, ServerTime(max(newest.seconds - 60, 0), 0))
        .asyncMap((events) => store.acceptNewer(ledgerId, events));
  });
});

final entriesProvider = StreamProvider.autoDispose
    .family<List<EntryItem>, BookKey>((ref, key) async* {
      yield* (await ref.watch(ledgerStoreProvider(key.$1).future))
          .watchEntries(key.$2);
    });

final savedCategoriesProvider = StreamProvider.autoDispose
    .family<List<Category>, BookKey>((ref, key) async* {
      yield* (await ref.watch(ledgerStoreProvider(key.$1).future))
          .watchCategories(key.$2);
    });

final categoryOrderProvider = StreamProvider.autoDispose
    .family<List<String>, BookKey>((ref, key) async* {
      yield* (await ref.watch(ledgerStoreProvider(key.$1).future))
          .watchCategoryOrder(key.$2);
    });

/// All categories of a book, each with its own colour.
final categoriesProvider = Provider.autoDispose.family<BookCategories, BookKey>(
  (ref, key) {
    final entries = ref.watch(entriesProvider(key)).value ?? const [];
    return BookCategories.of(
      saved: ref.watch(savedCategoriesProvider(key)).value ?? const [],
      // Deleted ones count too, so that deleting changes no colour.
      used: {for (final entry in entries.reversed) entry.values.category!},
      order: ref.watch(categoryOrderProvider(key)).value ?? const [],
    );
  },
);

/// Keeps the own categories of this user the same on all their devices while a book is open.
/// Nothing on screen waits for it.
final settingsSyncProvider = StreamProvider.autoDispose.family<void, BookKey>((
  ref,
  key,
) async* {
  final store = await ref.watch(ledgerStoreProvider(key.$1).future);
  final server = ref.watch(settingsRepositoryProvider(key.$1));
  yield* _keepListening(ref, () => SettingsSync(store, server).run(key.$2));
});

final sumsProvider = StreamProvider.autoDispose.family<BookSums?, BookKey>((
  ref,
  key,
) async* {
  yield* (await ref.watch(ledgerStoreProvider(key.$1).future))
      .watchSums(key.$2);
});

/// The sums of all books whose copy on this device is complete.
final allSumsProvider = StreamProvider.autoDispose
    .family<Map<String, BookSums>, AccountNamespace>((ref, account) async* {
      yield* (await ref.watch(ledgerStoreProvider(account).future))
          .watchAllSums();
    });

final replicaProvider = StreamProvider.autoDispose
    .family<ReplicaState, BookKey>((ref, key) async* {
      yield* (await ref.watch(ledgerStoreProvider(key.$1).future))
          .watchReplica(key.$2);
    });

final entryProvider = StreamProvider.autoDispose
    .family<EntryDetail?, (AccountNamespace, String, String)>((
      ref,
      key,
    ) async* {
      yield* (await ref.watch(ledgerStoreProvider(key.$1).future))
          .watchEntry(key.$2, key.$3);
    });

/// Everything this account has not sent, in all books.
final pendingProvider = StreamProvider.autoDispose
    .family<List<PendingChange>, AccountNamespace>((ref, account) async* {
      yield* (await ref.watch(ledgerStoreProvider(account).future))
          .watchPending();
    });

final bookStatusProvider = Provider.autoDispose.family<BookStatus, BookKey>((
  ref,
  key,
) {
  final replica = ref.watch(replicaProvider(key)).value;
  final feed = ref.watch(bookFeedProvider(key));
  final membership = ref.watch(bookSyncProvider(key.$1));
  final mine = (ref.watch(pendingProvider(key.$1)).value ?? const []).where(
    (change) => change.ledgerId == key.$2,
  );
  return BookStatus.of(
    downloaded: replica?.downloaded ?? false,
    needsRepair: replica?.needsRepair ?? false,
    lastSync: replica?.lastSync,
    pending: mine.where((change) => change.state.isLive).length,
    failed: mine.where((change) => !change.state.isLive).length,
    feed: feed.value,
    feedError: feed.error,
    membershipConfirmed: membership.hasValue && !membership.hasError,
  );
});

/// Saves one action on this device, then lets the worker send it. Completes as
/// soon as it is safely stored, connected or not.
Future<void> saveEntryEvent(
  WidgetRef ref,
  AccountNamespace account,
  String ledgerId,
  EntryEvent event,
) async {
  final store = await ref.read(ledgerStoreProvider(account).future);
  final worker = ref.read(outboxWorkerProvider(account)).value;
  await store.save(ledgerId, event);
  worker?.kick();
}

/// The entry that was added last on this device. The page of its book answers it.
typedef AddedEntry = ({String ledgerId, Direction direction, DateTime at});

final lastAddedProvider = NotifierProvider<LastAdded, AddedEntry?>(
  LastAdded.new,
);

class LastAdded extends Notifier<AddedEntry?> {
  @override
  AddedEntry? build() => null;

  void add(String ledgerId, Direction direction) =>
      state = (ledgerId: ledgerId, direction: direction, at: DateTime.now());
}

/// The books on this device. Works offline.
final booksProvider = StreamProvider.autoDispose
    .family<List<Book>, AccountNamespace>((ref, account) async* {
      final directory = await ref.watch(bookDirectoryProvider(account).future);
      yield* directory.watchBooks();
    });

/// Keeps the books on this device up to date while it is watched. Its value is
/// when the server last confirmed the list.
final bookSyncProvider = StreamProvider.autoDispose
    .family<DateTime, AccountNamespace>((ref, account) async* {
      final directory = await ref.watch(bookDirectoryProvider(account).future);
      yield* _keepListening(
        ref,
        () => directory.sync().map((_) => DateTime.now()),
      );
    });

final membersProvider = StreamProvider.autoDispose
    .family<List<Member>, (AccountNamespace, String)>(
      (ref, key) =>
          ref.watch(ledgerRepositoryProvider(key.$1)).watchMembers(key.$2),
    );

final _chosenProfileProvider = StreamProvider.autoDispose
    .family<Person?, AccountNamespace>(
      (ref, account) => _keepListening(
        ref,
        ref.watch(peopleRepositoryProvider(account)).watchMine,
      ),
    );

/// How this user appears to others. Until they choose a name, it is their email address.
/// Null while it is not known whether they chose one.
final meProvider = Provider.autoDispose.family<Person?, AccountNamespace>((
  ref,
  account,
) {
  final chosen = ref.watch(_chosenProfileProvider(account));
  if (chosen.value case final me?) return me;
  if (!chosen.hasValue) return null;
  return defaultPerson(ref.watch(profileProvider));
});

/// Before somebody chooses a name.
Person? defaultPerson(AccountProfile? profile) {
  final email = profile?.email ?? '';
  final name = normalizePersonName(
    email.length > maxPersonNameLength
        ? email.substring(0, maxPersonNameLength)
        : email,
  );
  return name == null ? null : Person(name: name);
}

/// The members of a book by their IDs. Empty until it is known, and for those whose app is
/// too old to say.
final _bookPeopleProvider = StreamProvider.autoDispose
    .family<BookPeople, BookKey>(
      (ref, key) => _keepListening(
        ref,
        () => ref.watch(peopleRepositoryProvider(key.$1)).watchBook(key.$2),
      ),
    );

final peopleProvider = Provider.autoDispose
    .family<Map<String, Person>, BookKey>(
      (ref, key) =>
          ref.watch(_bookPeopleProvider(key)).value?.people ?? const {},
    );

/// Keeps the name of this user right in a shared book while it is open: after joining, and
/// after they changed it while this book could not be reached.
final introductionProvider = Provider.autoDispose.family<void, BookKey>((
  ref,
  key,
) {
  final me = ref.watch(meProvider(key.$1));
  final book = ref.watch(_bookPeopleProvider(key)).value;
  if (me == null || book == null || !book.isConfirmed) return;
  if (book.people[key.$1.uid] == me) return;
  unawaited(_introduce(ref.read(peopleRepositoryProvider(key.$1)), key.$2, me));
});

/// Nothing depends on it, so nobody is told when it fails. It is tried again when the book
/// is opened the next time.
Future<void> _introduce(
  PeopleRepository people,
  String ledgerId,
  Person me,
) async {
  try {
    await people.introduce(ledgerId, me);
  } on Object {
    return;
  }
}

/// Tells the members of a book who joined. Nothing waits for it.
void introduceTo(
  WidgetRef ref,
  AccountNamespace account,
  String ledgerId,
  Person me,
) => unawaited(
  _introduce(ref.read(peopleRepositoryProvider(account)), ledgerId, me),
);

/// Saves the name and picture of this user, and tells all shared books.
Future<void> saveProfile(
  WidgetRef ref,
  AccountNamespace account,
  Person me,
) async {
  final people = ref.read(peopleRepositoryProvider(account));
  final books = ref.read(booksProvider(account)).value ?? const <Book>[];
  await people.saveMine(me);
  await Future.wait([
    for (final book in books)
      if (book.kind == BookKind.group) _introduce(people, book.id, me),
  ]);
}

final inviteStatusProvider = StreamProvider.autoDispose
    .family<InviteStatus, (AccountNamespace, String)>(
      (ref, key) => ref.watch(inviteRepositoryProvider(key.$1)).watch(key.$2),
    );

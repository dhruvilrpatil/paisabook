import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/app/providers.dart';
import 'package:paisabook/bootstrap/app_environment.dart';
import 'package:paisabook/bootstrap/safe_log.dart';
import 'package:paisabook/data/local/account_namespace.dart';
import 'package:paisabook/data/repositories/session_repository.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/domain/sync_status.dart';
import 'package:paisabook/sync/event_source.dart';

import '../support/fake_server.dart';
import '../support/fakes.dart';

/// Fails the first listeners in the given ways, then works.
class FlakySource extends FakeDevice {
  FlakySource(super.server, super.uid, this.failures);

  final List<RemoteProblem> failures;
  int listeners = 0;

  @override
  Stream<EventSnapshot> watch(String ledgerId) {
    listeners++;
    return failures.isEmpty
        ? super.watch(ledgerId)
        : Stream.error(RemoteFailure(failures.removeAt(0)));
  }
}

void main() {
  const denied = RemoteFailure(RemoteProblem.denied);
  final config = AppConfig.resolve(
    mode: BuildMode.debug,
    platform: TargetPlatform.android,
    values: const {},
  );
  final account = AccountNamespace(projectId: config.projectId, uid: 'alice');
  final book = 'a' * 32;
  late FakeSessions sessions;
  late FakeBookSource source;
  late List<(RemoteProblem, int)> waits;

  Future<void> settle([int ms = 120]) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  Future<ProviderContainer> start({EventSource? events}) async {
    sessions = FakeSessions();
    source = FakeBookSource();
    waits = [];
    final container = ProviderContainer(
      retry: (_, _) => null,
      overrides: [
        appConfigProvider.overrideWithValue(config),
        safeLogProvider.overrideWithValue(SafeLog((_) {})),
        sessionRepositoryProvider.overrideWithValue(sessions),
        databaseOpenerProvider.overrideWithValue(FakeOpener()),
        bookSourceProvider.overrideWith((_, _) => source),
        eventSourceProvider.overrideWith(
          (_, _) => events ?? FakeDevice(FakeServer(), 'alice'),
        ),
        listenAgainProvider.overrideWithValue((problem, attempt) {
          waits.add((problem, attempt));
          // The real choice of whether to wait at all, but much sooner.
          return listenAgainAfter(problem, attempt) == null
              ? null
              : const Duration(milliseconds: 150);
        }),
      ],
    );
    addTearDown(container.dispose);
    container.listen(sessionProvider, (_, _) {});
    sessions.controller.add(const VerifiedSession('alice'));
    await settle();
    return container;
  }

  test(
    'a refused token is renewed once, then the refusal is reported',
    () async {
      final container = await start();
      final sync = container.listen(bookSyncProvider(account), (_, _) {});
      await settle();

      source.membershipUpdates.addError(denied);
      await settle();
      expect(sessions.calls, ['renewToken']);
      expect(sync.read().hasError, isFalse);

      source.membershipUpdates.addError(denied);
      await settle();
      expect(sessions.calls, ['renewToken']);
      expect(sync.read().error, denied);

      // It is not asked again and again. Opening the app again asks once more.
      await settle(400);
      expect(sessions.calls, ['renewToken']);
      container.read(resumeProvider.notifier).record();
      await settle();
      source.membershipUpdates.add(const []);
      await settle();
      expect(sync.read().hasError, isFalse);
      expect(sync.read().hasValue, isTrue);
    },
  );

  test('the book list recovers by itself after the daily limit', () async {
    final container = await start();
    final sync = container.listen(bookSyncProvider(account), (_, _) {});
    await settle();
    source.membershipUpdates.addError(const RemoteFailure(RemoteProblem.quota));
    await settle(60);
    expect(sync.read().error, isA<RemoteFailure>());
    expect(waits, [(RemoteProblem.quota, 1)]);
    await settle(250);
    source.membershipUpdates.add(const []);
    await settle();
    expect(sync.read().hasError, isFalse);
    expect(sessions.calls, isEmpty);
  });

  test(
    'an open book reconnects by itself and waits longer each time',
    () async {
      final server = FakeServer()..setRole('alice', 'admin');
      final events = FlakySource(server, 'alice', [
        RemoteProblem.quota,
        RemoteProblem.unknown,
        RemoteProblem.offline,
      ]);
      final container = await start(events: events);
      final states = <Object?>[];
      container.listen(
        bookFeedProvider((account, book)),
        (_, next) => states.add(next.hasError ? next.error : next.value),
      );
      await settle(900);
      expect(events.listeners, 4);
      expect(waits, [
        (RemoteProblem.quota, 1),
        (RemoteProblem.unknown, 2),
        (RemoteProblem.offline, 3),
      ]);
      expect(states.whereType<RemoteFailure>(), hasLength(3));
      expect(states.last, FeedState.live);
    },
  );

  test('a refusal stands when the token cannot be renewed', () async {
    final events = FlakySource(FakeServer(), 'alice', [
      RemoteProblem.denied,
      RemoteProblem.denied,
    ]);
    final container = await start(events: events);
    sessions.renewalFailure = const AuthFailure(AuthProblem.network);
    final feed = container.listen(bookFeedProvider((account, book)), (_, _) {});
    await settle();
    expect(events.listeners, 1);
    // The book must be locked, not shown with a message about the network.
    expect((feed.read().error! as RemoteFailure).problem, RemoteProblem.denied);
  });

  test('closing the screen ends the waiting', () async {
    final events = FlakySource(FakeServer(), 'alice', [
      for (var i = 0; i < 9; i++) RemoteProblem.unknown,
    ]);
    final container = await start(events: events);
    final feed = container.listen(bookFeedProvider((account, book)), (_, _) {});
    await settle(60);
    final before = events.listeners;
    feed.close();
    await settle(500);
    expect(events.listeners, before);
  });

  test('waiting times grow to a limit', () {
    Duration? wait(RemoteProblem p, int n) => listenAgainAfter(p, n);
    expect(wait(RemoteProblem.denied, 1), isNull);
    expect(
      [for (var n = 1; n <= 6; n++) wait(RemoteProblem.unknown, n)!.inSeconds],
      [5, 10, 20, 40, 60, 60],
    );
    expect(
      [for (var n = 1; n <= 6; n++) wait(RemoteProblem.quota, n)!.inMinutes],
      [5, 10, 20, 40, 60, 60],
    );
  });
}

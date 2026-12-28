import 'dart:async';
import 'dart:math';

import '../data/local/ledger_store.dart';
import '../domain/entry_event.dart';
import '../domain/failures.dart';
import '../domain/pending_change.dart';
import '../domain/reducer.dart';
import 'event_source.dart';

/// Sends one account's saved changes, one at a time per entry, until each is
/// confirmed or refused.
///
/// The same ID is used for every attempt, so the server can never store a
/// change twice. An unclear result is settled by looking for that ID, never by
/// assuming.
class OutboxWorker {
  OutboxWorker(
    this._store,
    this._source, {
    required this._renewToken,
    Random? random,
    this.echoWait = const Duration(seconds: 2),
    this.maxInFlight = 4,
    this.onError,
  }) : _random = random ?? Random();

  final LedgerStore _store;
  final EventSource _source;
  final Future<void> Function() _renewToken;
  final Random _random;

  /// How long an open book's own listener gets to deliver a confirmation before
  /// it is fetched separately.
  final Duration echoWait;
  final int maxInFlight;
  final void Function(Object error)? onError;

  final Set<int> _inFlight = {};
  final Set<int> _renewedFor = {};
  final Set<Timer> _settling = {};
  Timer? _retry;
  bool _stopped = false;
  bool _pumping = false;
  bool _pumpAgain = false;
  bool _recovered = false;

  void start() => unawaited(_guard(_recover));

  /// Looks for work. Call after every save and whenever something changed.
  void kick() => unawaited(_guard(_pump));

  /// The connection may be back: do not wait for the next retry time.
  void connectionReturned() => unawaited(
    _guard(() async {
      await _store.retryNow();
      if (_recovered) {
        for (final change in await _store.submitted()) {
          // Its answer could not be stored earlier, for example on a full disk.
          if (_inFlight.add(change.sequence)) {
            unawaited(_attempt(change, () => _settle(change, refused: false)));
          }
        }
      }
      await _pump();
    }),
  );

  void stop() {
    _stopped = true;
    _retry?.cancel();
    for (final timer in _settling) {
      timer.cancel();
    }
    _settling.clear();
  }

  Future<void> _guard(Future<void> Function() action) async {
    if (_stopped) return;
    try {
      await action();
    } on Object catch (error) {
      // After stop the database may already be closed.
      if (!_stopped) onError?.call(error);
    }
  }

  /// Works on one change, and gives its place back if that fails unexpectedly.
  Future<void> _attempt(PendingChange change, Future<void> Function() action) =>
      _guard(() async {
        try {
          await action();
        } on Object {
          _inFlight.remove(change.sequence);
          rethrow;
        }
      });

  /// A change marked as sent by an earlier run may or may not have arrived.
  Future<void> _recover() async {
    final unclear = await _store.submitted();
    _inFlight.addAll([for (final change in unclear) change.sequence]);
    kick();
    if (unclear.isEmpty) {
      _recovered = true;
      return;
    }
    var attempt = 0;
    while (!_stopped) {
      try {
        await _source.settleEarlierWrites();
        break;
      } on RemoteFailure {
        await Future<void>.delayed(_delay(++attempt));
      }
    }
    for (final change in unclear) {
      if (_stopped) return;
      await _attempt(change, () => _settle(change, refused: false));
    }
    _recovered = true;
  }

  Future<void> _pump() async {
    if (_pumping) {
      _pumpAgain = true;
      return;
    }
    _pumping = true;
    try {
      do {
        _pumpAgain = false;
        final room = maxInFlight - _inFlight.length;
        if (_stopped || room <= 0) break;
        for (final change in await _store.sendable(limit: room)) {
          if (_stopped) return;
          if (!_inFlight.add(change.sequence)) continue;
          if (await _store.markSubmitted(change.sequence)) {
            unawaited(_attempt(change, () => _send(change)));
          } else {
            _inFlight.remove(change.sequence);
          }
        }
      } while (_pumpAgain);
    } finally {
      _pumping = false;
    }
    await _scheduleRetry();
  }

  static const _shortestRetry = Duration(seconds: 1);

  Future<void> _scheduleRetry() async {
    // With no room to send, the next answer looks for work again by itself.
    final due = _stopped || _inFlight.length >= maxInFlight
        ? null
        : await _store.nextRetry();
    _retry?.cancel();
    _retry = null;
    if (due == null || _stopped) return;
    var wait = due.difference(DateTime.now());
    // Never spin on a change that is due but cannot go yet.
    if (wait < _shortestRetry || wait > LedgerStore.longestRetry) {
      wait = _shortestRetry;
    }
    _retry = Timer(wait, kick);
  }

  Future<void> _send(PendingChange change) async {
    try {
      await _source.send(change.ledgerId, change.event);
    } on RemoteFailure catch (failure) {
      if (_stopped) return;
      if (failure.problem == RemoteProblem.denied) {
        return _settle(change, refused: true);
      }
      return _later(change, failure.problem);
    }
    if (_stopped) return;
    if (await _store.settledWithin(change.sequence, echoWait)) {
      return _done(change);
    }
    if (_stopped) return;
    await _settle(change, refused: false);
  }

  /// Finds out what the server really has.
  Future<void> _settle(
    PendingChange change, {
    required bool refused,
    int attempt = 0,
  }) async {
    final EntryEvent? found;
    try {
      found = await _source.fetch(change.ledgerId, change.event.opId);
    } on HistoryException {
      if (_stopped) return;
      await _store.setAside(
        change.sequence,
        OutboxState.rejected,
        OutboxReason.mismatch,
      );
      return _done(change);
    } on RemoteFailure catch (failure) {
      if (_stopped) return;
      if (failure.problem == RemoteProblem.denied) {
        if (await _tryNewToken(change)) return;
        await _store.setAside(
          change.sequence,
          OutboxState.blocked,
          OutboxReason.access,
        );
        return _done(change);
      }
      // Not knowing is not the same as absent. Ask again later.
      late final Timer timer;
      timer = Timer(_delay(attempt + 1), () {
        _settling.remove(timer);
        unawaited(
          _attempt(
            change,
            () => _settle(change, refused: refused, attempt: attempt + 1),
          ),
        );
      });
      _settling.add(timer);
      return;
    }
    if (_stopped) return;
    if (found == null) {
      if (refused) {
        if (await _tryNewToken(change)) return;
        await _store.setAside(
          change.sequence,
          OutboxState.rejected,
          OutboxReason.refused,
        );
      } else {
        // It never arrived, so sending the same ID again is safe.
        await _store.retryLater(
          change.sequence,
          Duration.zero,
          OutboxReason.network,
        );
      }
    } else if (found.payload == change.event.payload) {
      await _store.acceptOne(change.ledgerId, found);
    } else {
      await _store.setAside(
        change.sequence,
        OutboxState.rejected,
        OutboxReason.mismatch,
      );
    }
    await _done(change);
  }

  /// A refusal can simply mean an old sign-in token. Renew it once per change
  /// and try again before believing it.
  Future<bool> _tryNewToken(PendingChange change) async {
    if (!_renewedFor.add(change.sequence)) return false;
    try {
      await _renewToken();
    } on Object {
      // The next attempt decides.
    }
    if (_stopped) return true;
    await _later(change, RemoteProblem.unknown);
    return true;
  }

  Future<void> _later(PendingChange change, RemoteProblem problem) async {
    final quota = problem == RemoteProblem.quota;
    await _store.retryLater(
      change.sequence,
      _delay(change.attempts + 1, quota: quota),
      quota ? OutboxReason.quota : OutboxReason.network,
    );
    await _done(change);
  }

  Future<void> _done(PendingChange change) async {
    _inFlight.remove(change.sequence);
    if (!_stopped) await _pump();
  }

  /// Exponential, random within its range, and at most a minute. Much slower
  /// once the daily limit is reached.
  Duration _delay(int attempt, {bool quota = false}) {
    final step = 1 << min(attempt, 6);
    final ceiling = quota ? min(step * 150, 3600) * 1000 : min(step, 60) * 1000;
    final floor = quota ? ceiling ~/ 2 : 200;
    return Duration(milliseconds: floor + _random.nextInt(ceiling - floor + 1));
  }
}

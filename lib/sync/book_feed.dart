import 'dart:async';

import '../data/local/ledger_store.dart';
import '../domain/sync_status.dart';
import 'event_source.dart';

/// Keeps one open book's copy up to date and reports how the connection is.
class BookFeed {
  const BookFeed(this._store, this._source, {this.patience = usualPatience});

  static const usualPatience = Duration(seconds: 10);

  final LedgerStore _store;
  final EventSource _source;

  /// How long a cached answer counts as “still connecting” before “offline”.
  final Duration patience;

  /// Ends with an error if the server refuses. Emits only after a snapshot has
  /// been stored, so “live” always describes what is on screen.
  Stream<FeedState> run(String ledgerId) {
    StreamSubscription<EventSnapshot>? subscription;
    Timer? timer;
    late final StreamController<FeedState> out;
    var queue = Future<void>.value();
    var stopped = false;
    var cached = false;

    void emit(FeedState state) {
      if (!stopped) out.add(state);
    }

    Future<void> apply(EventSnapshot snapshot) async {
      if (stopped) return;
      if (!snapshot.isLive) {
        // The library repeats its cached copy after every local change.
        if (cached) return;
        cached = true;
        emit(FeedState.connecting);
        timer = Timer(patience, () => emit(FeedState.offline));
        return;
      }
      timer?.cancel();
      cached = false;
      if (snapshot.hasPendingWrites && !await _store.isDownloaded(ledgerId)) {
        // A first copy must not depend on writes that have no answer yet.
        emit(FeedState.sending);
        return;
      }
      if (snapshot.isReadable) {
        await _store.applySnapshot(
          ledgerId,
          snapshot.confirmed,
          present: snapshot.present,
          conclusive: !snapshot.hasPendingWrites,
        );
      } else {
        await _store.markNeedsRepair(ledgerId);
      }
      emit(snapshot.hasPendingWrites ? FeedState.sending : FeedState.live);
    }

    Future<void> stop() async {
      stopped = true;
      timer?.cancel();
      await subscription?.cancel();
    }

    void fail(Object error) {
      if (stopped) return;
      out.addError(error);
      unawaited(stop().then((_) => out.close()));
    }

    out = StreamController<FeedState>(
      onListen: () => subscription = _source
          .watch(ledgerId)
          .listen(
            (snapshot) =>
                queue = queue.then((_) => apply(snapshot)).catchError(fail),
            onError: fail,
          ),
      onCancel: stop,
    );
    return out.stream;
  }
}

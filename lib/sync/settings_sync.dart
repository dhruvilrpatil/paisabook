import 'dart:async';

import '../data/local/ledger_store.dart';
import '../data/repositories/settings_repository.dart';
import '../domain/book_settings.dart';
import '../domain/failures.dart';

/// Keeps the own categories of an account the same on all its devices while a book is open.
class SettingsSync {
  const SettingsSync(
    this._store,
    this._server, {
    this.again = const Duration(seconds: 5),
  });

  final LedgerStore _store;
  final SettingsRepository _server;

  /// How long to wait after a failure that may pass by itself. Doubles each time.
  final Duration again;
  static const _longest = Duration(minutes: 5);

  /// Emits nothing. Ends with an error if the server refuses or cannot be read.
  Stream<void> run(String ledgerId) {
    StreamSubscription<String>? theirs;
    StreamSubscription<BookSettings>? mine;
    late final StreamController<void> out;
    // One comparison after the other.
    var queue = Future<void>.value();
    var stopped = false;
    Timer? timer;
    var wait = again;

    /// The newest that the server is known to have. Until it has said something, or when it is
    /// from a newer app, nothing is compared.
    ({String text, BookSettings settings})? known;

    late final void Function() next;
    late final void Function(String text) hear;

    Future<void> compare() async {
      timer?.cancel();
      final now = known;
      if (stopped || now == null) return;
      final unsent = await _store.mergeSettings(ledgerId, now.settings);
      if (unsent == null || stopped) return;
      try {
        await _server.save(ledgerId, unsent.text, known: now.text);
      } on RemoteFailure catch (failure) {
        // It stays on this device. When another one was faster, the server says so soon, and
        // this starts again. Everything else may pass by itself, unless it is a refusal.
        if (stopped || failure.problem == RemoteProblem.denied) return;
        timer = Timer(wait, next);
        wait = wait * 2 > _longest ? _longest : wait * 2;
        return;
      }
      if (known != null) hear(unsent.text);
    }

    Future<void> stop() async {
      stopped = true;
      timer?.cancel();
      await Future.wait([?theirs?.cancel(), ?mine?.cancel()]);
    }

    void fail(Object error) {
      if (stopped) return;
      out.addError(error);
      unawaited(stop().then((_) => out.close()));
    }

    next = () => queue = queue.then((_) => compare()).catchError(fail);

    hear = (text) {
      final settings = text.isEmpty
          ? BookSettings.none
          : BookSettings.tryParse(text);
      if (settings == null) {
        known = null;
        return;
      }
      // From before this device saved something. The right one is on its way.
      if (settings.isBefore(known?.settings ?? BookSettings.none)) return;
      known = (text: text, settings: settings);
      wait = again;
      next();
    };

    out = StreamController<void>(
      onListen: () {
        theirs = _server.watch(ledgerId).listen(hear, onError: fail);
        mine = _store
            .watchSettings(ledgerId)
            .listen((_) => next(), onError: fail);
      },
      onCancel: stop,
    );
    return out.stream;
  }
}

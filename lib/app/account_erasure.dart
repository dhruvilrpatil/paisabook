import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../bootstrap/safe_log.dart';
import '../data/local/account_namespace.dart';
import '../data/repositories/erasure_repository.dart';
import 'providers.dart';

/// How far the deletion of the own account is.
@immutable
class ErasureState {
  const ErasureState({
    this.step,
    this.failure,
    this.isOnlyAccountLeft = false,
    this.isDone = false,
  });

  /// What goes at the moment. Null when nothing is being deleted.
  final ErasureStep? step;

  /// Why it stopped. Whatever is gone by then stays gone.
  final Object? failure;

  /// All data is gone, but the account itself could not be deleted yet.
  final bool isOnlyAccountLeft;

  /// Nothing is left. True until somebody signs in again.
  final bool isDone;

  bool get isRunning => step != null;
}

final accountErasureProvider = NotifierProvider<AccountErasure, ErasureState>(
  AccountErasure.new,
);

/// Deletes an account with everything that is its own: first on the server, then the account,
/// and last on this device. It outlives the page that starts it, because nobody is signed in
/// any more before it is done.
class AccountErasure extends Notifier<ErasureState> {
  @override
  ErasureState build() {
    ref.listen(accountProvider, (_, account) {
      if (account != null && state.isDone) state = const ErasureState();
    });
    return const ErasureState();
  }

  /// Whoever this is has to be confirmed shortly before, see
  /// `SessionRepository.confirmIdentity`. After a failure it can be started again.
  Future<void> start(AccountNamespace account) async {
    if (state.isRunning) return;
    final sessions = ref.read(sessionRepositoryProvider);
    final server = ref.read(erasureRepositoryProvider(account));
    final device = ref.read(databaseOpenerProvider);
    final clearCache = ref.read(serverCacheProvider);
    final log = ref.read(safeLogProvider);
    var isOnlyAccountLeft = false;
    state = const ErasureState(step: (book: null, done: 0, total: 1));
    try {
      await for (final step in server.erase()) {
        state = ErasureState(step: step);
      }
      isOnlyAccountLeft = true;
      await sessions.deleteAccount();
    } on Object catch (error) {
      state = ErasureState(
        failure: error,
        isOnlyAccountLeft: isOnlyAccountLeft,
      );
      return;
    }
    // Nobody is signed in now, so all pages and connections of the account are closing.
    await _closed(account);
    for (final clean in [() => device.erase(account), clearCache]) {
      try {
        await clean().timeout(const Duration(seconds: 8));
      } on Object catch (error) {
        // The key of the file goes first, so what may be left cannot be read.
        log.record(LogEvent.localStoreFailed, error: error);
      }
    }
    state = const ErasureState(isDone: true);
  }

  Future<void> _closed(AccountNamespace account) async {
    for (
      var i = 0;
      i < 50 && ref.read(accountDatabaseProvider(account).exists);
      i++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }
}

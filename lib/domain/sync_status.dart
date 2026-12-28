import 'package:meta/meta.dart';

import 'failures.dart';

/// What the live connection to an open book is doing.
enum FeedState { connecting, offline, sending, live }

enum StatusKind {
  /// The server refused access, so nothing of the book may be shown.
  locked,
  downloading,
  needsDownload,
  attention,
  pending,
  syncing,
  checking,
  offline,
  synced,
}

@immutable
class BookStatus {
  const BookStatus(
    this.kind, {
    this.pending = 0,
    this.failed = 0,
    this.lastSync,
  });

  final StatusKind kind;
  final int pending;
  final int failed;
  final DateTime? lastSync;

  /// Decides the one status to show. “Synced” needs every condition at once: a
  /// live server copy that is stored here, nothing left to send, nothing
  /// refused, and a membership confirmed in this session.
  factory BookStatus.of({
    required bool downloaded,
    required bool needsRepair,
    required DateTime? lastSync,
    required int pending,
    required int failed,
    required FeedState? feed,
    required Object? feedError,
    required bool membershipConfirmed,
  }) {
    BookStatus status(StatusKind kind) =>
        BookStatus(kind, pending: pending, failed: failed, lastSync: lastSync);

    if (feedError case RemoteFailure(problem: RemoteProblem.denied)) {
      return status(StatusKind.locked);
    }
    if (needsRepair || failed > 0) return status(StatusKind.attention);
    if (feedError != null) return status(StatusKind.attention);
    if (!downloaded) {
      return status(
        feed == FeedState.offline
            ? StatusKind.needsDownload
            : StatusKind.downloading,
      );
    }
    final connected = feed == FeedState.live || feed == FeedState.sending;
    if (pending > 0) {
      return status(connected ? StatusKind.syncing : StatusKind.pending);
    }
    return status(switch (feed) {
      null || FeedState.connecting => StatusKind.checking,
      FeedState.offline => StatusKind.offline,
      FeedState.sending => StatusKind.syncing,
      FeedState.live =>
        membershipConfirmed ? StatusKind.synced : StatusKind.checking,
    });
  }
}

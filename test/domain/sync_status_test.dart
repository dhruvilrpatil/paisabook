import 'package:flutter_test/flutter_test.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/domain/sync_status.dart';

void main() {
  BookStatus status({
    bool downloaded = true,
    bool needsRepair = false,
    int pending = 0,
    int failed = 0,
    FeedState? feed = FeedState.live,
    Object? feedError,
    bool membership = true,
  }) => BookStatus.of(
    downloaded: downloaded,
    needsRepair: needsRepair,
    lastSync: null,
    pending: pending,
    failed: failed,
    feed: feed,
    feedError: feedError,
    membershipConfirmed: membership,
  );

  test('“synced” needs every condition, checked over all combinations', () {
    for (final downloaded in [true, false]) {
      for (final repair in [true, false]) {
        for (final pending in [0, 1]) {
          for (final failed in [0, 1]) {
            for (final feed in [null, ...FeedState.values]) {
              for (final error in [
                null,
                const RemoteFailure(RemoteProblem.quota),
                const RemoteFailure(RemoteProblem.denied),
              ]) {
                for (final membership in [true, false]) {
                  final result = status(
                    downloaded: downloaded,
                    needsRepair: repair,
                    pending: pending,
                    failed: failed,
                    feed: feed,
                    feedError: error,
                    membership: membership,
                  );
                  expect(
                    result.kind == StatusKind.synced,
                    downloaded &&
                        !repair &&
                        pending == 0 &&
                        failed == 0 &&
                        feed == FeedState.live &&
                        error == null &&
                        membership,
                  );
                }
              }
            }
          }
        }
      }
    }
  });

  test('the most important thing is shown first', () {
    const denied = RemoteFailure(RemoteProblem.denied);
    expect(
      status(feedError: denied, failed: 1, needsRepair: true).kind,
      StatusKind.locked,
    );
    expect(status(failed: 1, pending: 2).kind, StatusKind.attention);
    for (final feed in [null, ...FeedState.values]) {
      expect(
        status(downloaded: false, feed: feed).kind,
        // “Connect” is only asked for once there really is no connection.
        feed == FeedState.offline
            ? StatusKind.needsDownload
            : StatusKind.downloading,
      );
    }
    expect(
      status(pending: 2, feed: FeedState.offline).kind,
      StatusKind.pending,
    );
    expect(status(pending: 2).kind, StatusKind.syncing);
    expect(status(feed: FeedState.offline).kind, StatusKind.offline);
    expect(status(feed: FeedState.connecting).kind, StatusKind.checking);
  });
}

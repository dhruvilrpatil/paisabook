import 'package:meta/meta.dart';

import 'entry_event.dart';

enum OutboxState {
  /// Saved here, not sent yet.
  queued('queued'),

  /// Handed to the network. The result is not known.
  submitted('submitted'),

  /// Will be sent again later.
  retryWait('retry_wait'),

  /// Kept, but not sent: access ended, or it depends on a refused change.
  blocked('blocked'),

  /// The server refused it.
  rejected('rejected');

  const OutboxState(this.stored);

  final String stored;

  static OutboxState parse(String stored) =>
      values.firstWhere((state) => state.stored == stored);

  /// Counts towards what the user sees.
  bool get isLive => index <= retryWait.index;
}

/// Why a change is waiting, blocked or refused.
enum OutboxReason { network, quota, access, refused, dependsOnOther, mismatch }

/// One change made on this device that the server has not confirmed.
@immutable
class PendingChange {
  const PendingChange({
    required this.sequence,
    required this.ledgerId,
    required this.event,
    required this.state,
    required this.attempts,
    this.reason,
  });

  final int sequence;
  final String ledgerId;
  final EntryEvent event;
  final OutboxState state;
  final int attempts;
  final OutboxReason? reason;
}

/// Why a change could not be saved on this device.
enum SaveProblem {
  notDownloaded,
  readOnly,
  archived,
  needsRepair,
  alreadyDeleted,
  invalid,
  storage,
}

class SaveFailure implements Exception {
  const SaveFailure(this.problem);

  final SaveProblem problem;

  @override
  String toString() => 'SaveFailure(${problem.name})';
}

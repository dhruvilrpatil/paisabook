import 'dart:async';

import 'package:paisabook/domain/entry_event.dart';
import 'package:paisabook/domain/failures.dart';
import 'package:paisabook/sync/event_source.dart';

/// Stands in for the server's rules on events: append only, one entry per ID,
/// a confirmed base, and the sender's current role.
class FakeServer {
  final Map<String, EntryEvent> events = {};
  final Map<String, String> roles = {};
  int _clock = 1000;
  final _changed = StreamController<void>.broadcast(sync: true);

  void write(String uid, EntryEvent event) {
    final role = roles[uid];
    final base = events[event.baseId];
    final allowed =
        (role == 'admin' || role == 'editor') &&
        event.updatedBy == uid &&
        event.isValid &&
        !events.containsKey(event.opId) &&
        (event.kind == EventKind.create ||
            (base != null &&
                base.entryId == event.entryId &&
                base.createdBy == event.createdBy &&
                base.kind != EventKind.delete));
    if (!allowed) throw const RemoteFailure(RemoteProblem.denied);
    events[event.opId] = event.confirmedAt(ServerTime(_clock++, 0));
    _changed.add(null);
  }

  void setRole(String uid, String? role) {
    role == null ? roles.remove(uid) : roles[uid] = role;
    _changed.add(null);
  }
}

/// Moments at which a phone can lose power around one send.
enum CrashPoint { beforeSend, whileOffline, afterServerAccepted, afterReply }

/// One device's connection, with a queue that survives restarts the way the
/// Firestore library's does.
class FakeDevice implements EventSource {
  FakeDevice(this.server, this.uid, {List<EntryEvent>? leftInLibraryQueue})
    : _libraryQueue = leftInLibraryQueue ?? [];

  final FakeServer server;
  final String uid;
  final List<EntryEvent> _libraryQueue;
  List<EntryEvent> get libraryQueue => List.of(_libraryQueue);

  /// Writes the library still lists as unanswered, whatever the connection.
  final stillSending = <EntryEvent>[];

  bool online = true;
  RemoteProblem? sendProblem;
  RemoteProblem? fetchProblem;
  final sent = <String>[];
  var fetches = 0;
  final _connection = StreamController<bool>.broadcast(sync: true);

  /// Called at each dangerous moment. Return true to lose power right then.
  Future<bool> Function(CrashPoint point)? onMoment;

  void connect({required bool value}) {
    online = value;
    _connection.add(value);
  }

  Future<void> _untilOnline() async {
    while (!online) {
      await _connection.stream.first;
    }
  }

  Never _powerLost() => throw StateError('power lost');

  @override
  Future<void> send(String ledgerId, EntryEvent event) async {
    if (await onMoment?.call(CrashPoint.beforeSend) ?? false) _powerLost();
    sent.add(event.opId);
    if (sendProblem case final problem?) throw RemoteFailure(problem);
    _libraryQueue.add(event);
    if (!online && (await onMoment?.call(CrashPoint.whileOffline) ?? false)) {
      _powerLost();
    }
    await _untilOnline();
    _libraryQueue.remove(event);
    server.write(uid, event);
    if (await onMoment?.call(CrashPoint.afterServerAccepted) ?? false) {
      _powerLost();
    }
    if (await onMoment?.call(CrashPoint.afterReply) ?? false) _powerLost();
  }

  @override
  Future<EntryEvent?> fetch(String ledgerId, String opId) async {
    fetches++;
    if (!online) throw const RemoteFailure(RemoteProblem.offline);
    if (fetchProblem case final problem?) throw RemoteFailure(problem);
    if (!server.roles.containsKey(uid)) {
      throw const RemoteFailure(RemoteProblem.denied);
    }
    return server.events[opId];
  }

  @override
  Future<void> settleEarlierWrites() async {
    await _untilOnline();
    for (final event in List.of(_libraryQueue)) {
      _libraryQueue.remove(event);
      try {
        server.write(uid, event);
      } on RemoteFailure {
        // The library reports this to nobody after a restart.
      }
    }
  }

  /// How many connections to books are open.
  var connections = 0;

  /// How many events the list of books has read.
  var newsRead = 0;

  @override
  Stream<List<EntryEvent>> watchSince(String ledgerId, ServerTime since) =>
      watch(ledgerId).where((snapshot) => snapshot.isLive).map((snapshot) {
        final events = [
          for (final event in snapshot.confirmed)
            if (event.updatedAt!.compareTo(since) >= 0) event,
        ];
        newsRead += events.length;
        return events;
      });

  @override
  Stream<EventSnapshot> watch(String ledgerId) {
    late final StreamController<EventSnapshot> out;
    final subscriptions = <StreamSubscription<Object?>>[];
    void emit() {
      if (out.isClosed) return;
      if (online && !server.roles.containsKey(uid)) {
        out.addError(const RemoteFailure(RemoteProblem.denied));
        return;
      }
      out.add(
        EventSnapshot(
          confirmed: online
              ? [
                  for (final event in server.events.values)
                    if (!stillSending.any((s) => s.opId == event.opId)) event,
                ]
              : const [],
          present: online
              ? {
                  ...server.events.keys,
                  for (final event in stillSending) event.opId,
                }
              : const {},
          isLive: online,
          hasPendingWrites: _libraryQueue.isNotEmpty || stillSending.isNotEmpty,
        ),
      );
    }

    out = StreamController<EventSnapshot>(
      onListen: () {
        connections++;
        subscriptions
          ..add(server._changed.stream.listen((_) => online ? emit() : null))
          ..add(_connection.stream.listen((_) => emit()));
        emit();
      },
      onCancel: () async {
        connections--;
        for (final s in subscriptions) {
          await s.cancel();
        }
      },
    );
    return out.stream;
  }
}

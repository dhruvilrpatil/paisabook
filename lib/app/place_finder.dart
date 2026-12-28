import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:meta/meta.dart';

import '../data/local/account_namespace.dart';
import '../data/place/place_device.dart';
import '../data/place/place_source.dart';
import '../domain/book.dart' show newRandomId;
import '../domain/entry_event.dart';
import '../domain/failures.dart';
import '../domain/place.dart';
import '../domain/reducer.dart';
import 'providers.dart';

/// What this device can say about its location. Null where that does not work yet.
final placeDeviceProvider = Provider<PlaceDevice?>((_) => thisDevice);

/// What is known about the place of this device at the moment.
@immutable
class PlaceState {
  const PlaceState({this.place, this.problem, this.isLooking = false});

  /// The most exact measurement so far.
  final Place? place;

  /// Stays after looking, so that somebody can still read it.
  final PlaceProblem? problem;
  final bool isLooking;
}

final placeFinderProvider = NotifierProvider<PlaceFinder, PlaceState>(
  PlaceFinder.new,
);

/// An entry that was saved before its place was known exactly.
class _Waiting {
  _Waiting(this.kept, this.better) : near = kept;

  /// What it was saved with.
  final Place? kept;

  /// The first measurement that belongs to it. Whoever walks or drives on is soon
  /// somewhere else, so a later one has to agree with this.
  Place? near;
  late final Timer end;
  bool isOver = false;
  final void Function(Place place) better;
}

/// Looks for the place of this device while an entry is recorded, and only then. Saving
/// never waits for it: when nothing exact was found by then, it goes on for a moment.
class PlaceFinder extends Notifier<PlaceState> {
  /// How long it goes on after an entry was saved. Long enough for a satellite, too short
  /// to walk away.
  static const patience = Duration(seconds: 20);

  StreamSubscription<Fix>? _watch;
  final _fixes = <Fix>[];
  final _waiting = <_Waiting>[];

  /// Whether an entry is being recorded.
  bool _isRecording = false;

  @override
  PlaceState build() {
    // Nobody else may get the place of the account before.
    ref
      ..listen(accountProvider, (before, now) {
        if (before != now) _forget();
      })
      ..onDispose(_release);
    return const PlaceState();
  }

  void look() {
    _isRecording = true;
    final device = ref.read(placeDeviceProvider);
    if (_watch != null || device == null) return;
    // Nobody watched since then, so the person may be anywhere.
    final now = DateTime.now();
    _fixes.removeWhere(
      (fix) => now.difference(fix.at) > const Duration(seconds: 15),
    );
    state = PlaceState(place: _best, isLooking: true);
    _watch = device.watch().listen(_measured, onError: _failed);
  }

  void _measured(Fix fix) {
    _fixes.add(fix);
    // Enough to choose from, however long somebody types.
    if (_fixes.length > 60) _fixes.removeAt(0);
    state = PlaceState(place: _best, isLooking: true);
    _serve();
  }

  void _failed(Object error) {
    final problem = error is PlaceFailure
        ? error.problem
        : PlaceProblem.unavailable;
    state = PlaceState(place: _best, problem: problem, isLooking: true);
    // Waiting changes nothing when it is not allowed.
    if (problem == PlaceProblem.denied && !_isRecording) _release();
  }

  Place? get _best => bestPlace(_fixes);

  /// The recording ended without an entry.
  void stop() {
    _isRecording = false;
    if (_waiting.isEmpty) _release();
  }

  /// The place for an entry that is saved now. When it is missing or not exact, [better]
  /// may get one shortly after, once.
  Place? take({required void Function(Place place) better}) {
    final place = _best;
    if (_watch != null && (place == null || place.accuracyM > goodM)) {
      final each = _Waiting(place, better);
      each.end = Timer(patience, () {
        each.isOver = true;
        _serve();
      });
      _waiting.add(each);
    }
    stop();
    return place;
  }

  /// Gives what was found to the entries that wait for it.
  void _serve() {
    final best = _best;
    _waiting.removeWhere((each) {
      final near = each.near ??= best;
      if (near == null) return each.isOver;
      final hasStayed = best != null && best.agreesWith(near);
      if (!each.isOver && hasStayed && best.accuracyM > goodM) return false;
      each.end.cancel();
      final found = hasStayed ? best : near;
      if (isWorthReplacing(each.kept, found)) each.better(found);
      return true;
    });
    if (_waiting.isEmpty && !_isRecording) _release();
  }

  void _release() {
    if (_watch != null) {
      unawaited(_watch!.cancel());
      // Not at once, because a page that closes may have asked for it.
      scheduleMicrotask(() {
        if (!ref.mounted || _watch != null) return;
        state = PlaceState(place: state.place, problem: state.problem);
      });
    }
    _watch = null;
    for (final each in _waiting) {
      each.end.cancel();
    }
    _waiting.clear();
  }

  void _forget() {
    _release();
    _fixes.clear();
    state = const PlaceState();
  }

  /// Looks for the place where somebody is now, and adds it to an entry that has none.
  void findFor(AccountNamespace account, String ledgerId, String entryId) {
    void add(Place place) =>
        unawaited(addTo(account, ledgerId, entryId, place));
    look();
    if (take(better: add) case final place?) add(place);
  }

  /// Adds the place to an entry that is already saved. Without it the entry is still
  /// complete, so nobody is told when this fails.
  Future<void> addTo(
    AccountNamespace account,
    String ledgerId,
    String entryId,
    Place place,
  ) async {
    if (ref.read(accountProvider) != account) return;
    try {
      final store = await ref.read(ledgerStoreProvider(account).future);
      final entry = (await store.watchEntry(ledgerId, entryId).first)?.state;
      if (entry == null || entry.isDeleted) return;
      await store.save(ledgerId, placeOf(entry, place, by: account.uid));
      ref.read(outboxWorkerProvider(account)).value?.kick();
    } on Object {
      return;
    }
  }
}

/// The change that adds [place] to [entry].
EntryEvent placeOf(EntryState entry, Place place, {required String by}) =>
    EntryEvent(
      opId: newRandomId(),
      entryId: entry.entryId,
      baseId: entry.latestBaseId,
      kind: EventKind.edit,
      patch: EntryPatch(place: place),
      createdBy: entry.createdBy,
      updatedBy: by,
    );

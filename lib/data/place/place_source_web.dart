import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../../domain/failures.dart';
import '../../domain/place.dart';
import 'place_device.dart';

PlaceDevice? get thisDevice => const _Browser();

class _Browser implements PlaceDevice {
  const _Browser();

  static web.Geolocation get _geolocation => web.window.navigator.geolocation;

  static web.PositionOptions get _exact => web.PositionOptions(
    enableHighAccuracy: true,
    // Never one from before, which may be from another place.
    maximumAge: 0,
    timeout: 20000,
  );

  @override
  Stream<Fix> watch() {
    late final StreamController<Fix> found;
    int? watch;

    void measured(web.GeolocationPosition position) {
      final place = Place.measured(
        position.coords.latitude,
        position.coords.longitude,
        position.coords.accuracy.toDouble(),
      );
      if (place == null || found.isClosed) return;
      found.add((
        place: place,
        at: DateTime.fromMillisecondsSinceEpoch(position.timestamp.toInt()),
      ));
    }

    void failed(web.GeolocationPositionError error) {
      if (found.isClosed) return;
      switch (error.code) {
        case web.GeolocationPositionError.PERMISSION_DENIED:
          found.addError(const PlaceFailure(PlaceProblem.denied));
        case web.GeolocationPositionError.POSITION_UNAVAILABLE:
          found.addError(const PlaceFailure(PlaceProblem.unavailable));
        // Only slow. It goes on trying.
        case web.GeolocationPositionError.TIMEOUT:
      }
    }

    found = StreamController<Fix>(
      onListen: () => watch = _geolocation.watchPosition(
        measured.toJS,
        failed.toJS,
        _exact,
      ),
      onCancel: () {
        if (watch case final id?) _geolocation.clearWatch(id);
      },
    );
    return found.stream;
  }

  @override
  Future<PlacePermission> permission() async {
    try {
      final status = await web.window.navigator.permissions
          .query({'name': 'geolocation'}.jsify()! as JSObject)
          .toDart;
      return switch (status.state) {
        'granted' => PlacePermission.granted,
        'denied' => PlacePermission.denied,
        _ => PlacePermission.notAsked,
      };
    } on Object {
      // Older browsers only tell when they are asked for the location itself.
      return PlacePermission.notAsked;
    }
  }

  /// A browser asks when a page wants to know the location.
  @override
  Future<PlacePermission> ask() async {
    final wasAllowed = Completer<bool>();
    void tell(bool allowed) {
      if (!wasAllowed.isCompleted) wasAllowed.complete(allowed);
    }

    _geolocation.getCurrentPosition(
      ((web.GeolocationPosition _) => tell(true)).toJS,
      // Anything but “denied” means that it was allowed and is only not found yet.
      ((web.GeolocationPositionError error) => tell(
        error.code != web.GeolocationPositionError.PERMISSION_DENIED,
      )).toJS,
      _exact,
    );
    if (await wasAllowed.future) return PlacePermission.granted;
    // Closing the question without an answer is no refusal. It may be asked again.
    final now = await permission();
    return now == PlacePermission.granted ? PlacePermission.denied : now;
  }

  static const _explained = 'paisabook.place.explained';

  @override
  Future<bool> wasExplained() async =>
      web.window.localStorage.getItem(_explained) != null;

  @override
  Future<void> rememberExplained() async =>
      web.window.localStorage.setItem(_explained, '1');
}

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/failures.dart';
import '../../domain/place.dart';
import 'place_device.dart';

/// `PlaceReader.kt` answers on Android. The same part for iPhones is still missing, so
/// entries made there have no place yet. Those of others can be opened everywhere.
PlaceDevice? get thisDevice =>
    defaultTargetPlatform == TargetPlatform.android ? const _Phone() : null;

class _Phone implements PlaceDevice {
  const _Phone();

  static const _places = EventChannel('paisabook/place');
  static const _owner = MethodChannel('paisabook/place-permission');

  @override
  Stream<Fix> watch() => _places
      .receiveBroadcastStream()
      .map((event) {
        final fix = event as Map<Object?, Object?>;
        final place = Place.measured(
          fix['lat']! as double,
          fix['lng']! as double,
          fix['accuracy']! as double,
        );
        if (place == null) return null;
        // By how long ago it was, because clocks can be changed.
        final age = Duration(milliseconds: fix['age_ms']! as int);
        return (place: place, at: DateTime.now().subtract(age));
      })
      .where((fix) => fix != null)
      .cast<Fix>()
      .handleError((Object error) {
        throw PlaceFailure(switch (error) {
          PlatformException(code: 'denied') => PlaceProblem.denied,
          PlatformException(code: 'off') => PlaceProblem.off,
          _ => PlaceProblem.unavailable,
        });
      });

  static PlacePermission _named(String? name) =>
      PlacePermission.values.asNameMap()[name] ?? PlacePermission.denied;

  @override
  Future<PlacePermission> permission() async =>
      _named(await _owner.invokeMethod<String>('state'));

  @override
  Future<PlacePermission> ask() async =>
      _named(await _owner.invokeMethod<String>('ask'));

  @override
  Future<bool> wasExplained() async =>
      await _owner.invokeMethod<bool>('wasExplained') ?? true;

  @override
  Future<void> rememberExplained() =>
      _owner.invokeMethod<void>('rememberExplained');
}

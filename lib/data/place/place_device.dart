import '../../domain/place.dart';

/// What the owner of a device said about its location.
enum PlacePermission { granted, notAsked, denied }

/// Everything the app asks a device about its location.
abstract interface class PlaceDevice {
  /// Where it is, again and again until nobody listens. A [PlaceFailure] does not end
  /// it, because a location can be allowed or switched on later.
  Stream<Fix> watch();

  Future<PlacePermission> permission();

  /// Shows the question of the device itself.
  Future<PlacePermission> ask();

  /// Whether this app has explained its question at an earlier start.
  Future<bool> wasExplained();
  Future<void> rememberExplained();
}

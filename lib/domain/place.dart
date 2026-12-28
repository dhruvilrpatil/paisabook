import 'dart:math';

import 'package:meta/meta.dart';

/// Where an entry was made, and how exact that is known.
///
/// Whole millionths of a degree, which is about 11 centimetres. So a place is the same
/// number on every device, and two copies of an entry can be compared.
@immutable
class Place {
  const Place({
    required this.latE6,
    required this.lngE6,
    required this.accuracyM,
  });

  /// From what a device measured. Null when that is no place on earth.
  static Place? measured(double lat, double lng, double accuracy) {
    if (!lat.isFinite || !lng.isFinite || !accuracy.isFinite || accuracy < 0) {
      return null;
    }
    final place = Place(
      latE6: (lat * 1000000).round(),
      lngE6: (lng * 1000000).round(),
      // Rounded up, so that it never promises too much.
      accuracyM: min(accuracy, maxAccuracyM).ceil(),
    );
    return place.isValid ? place : null;
  }

  static const maxAccuracyM = 100000;

  final int latE6;
  final int lngE6;

  /// The real place is most likely within this many metres.
  final int accuracyM;

  bool get isValid =>
      latE6.abs() <= 90000000 &&
      lngE6.abs() <= 180000000 &&
      accuracyM >= 0 &&
      accuracyM <= maxAccuracyM;

  /// Latitude and longitude, such as `15.299326, 74.123996`.
  String get coordinates => '${_degrees(latE6)}, ${_degrees(lngE6)}';

  /// Without a detour through a floating-point number.
  static String _degrees(int e6) {
    final size = e6.abs();
    final rest = '${size % 1000000}'.padLeft(6, '0');
    return '${e6 < 0 ? '-' : ''}${size ~/ 1000000}.$rest';
  }

  /// Opens the Google Maps app where there is one, and its website elsewhere.
  Uri get inGoogleMaps => Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': '${_degrees(latE6)},${_degrees(lngE6)}',
  });

  /// In metres, straight over the ground. Exact enough for distances in a town.
  double distanceTo(Place other) {
    const metresPerDegree = 111195.0;
    final north = (other.latE6 - latE6) / 1000000 * metresPerDegree;
    var turn = (other.lngE6 - lngE6).abs() / 1000000;
    // The short way around the earth.
    if (turn > 180) turn = 360 - turn;
    final middle = (latE6 + other.latE6) / 2000000 * pi / 180;
    final east = turn * metresPerDegree * cos(middle);
    return sqrt(north * north + east * east);
  }

  /// Whether both can be the same place, as far as either is known.
  bool agreesWith(Place other) =>
      distanceTo(other) <= accuracyM + other.accuracyM;

  Map<String, Object> toJson() => {
    'lat_e6': latE6,
    'lng_e6': lngE6,
    'accuracy_m': accuracyM,
  };

  factory Place.fromJson(Map<String, dynamic> json) => Place(
    latE6: json['lat_e6'] as int,
    lngE6: json['lng_e6'] as int,
    accuracyM: json['accuracy_m'] as int,
  );

  @override
  bool operator ==(Object other) =>
      other is Place &&
      other.latE6 == latE6 &&
      other.lngE6 == lngE6 &&
      other.accuracyM == accuracyM;

  @override
  int get hashCode => Object.hash(latE6, lngE6, accuracyM);

  // Where somebody was belongs in no log.
  @override
  String toString() => 'Place';
}

/// One measurement and when it was made.
typedef Fix = ({Place place, DateTime at});

/// Worse than this is no answer to the question where something was.
const worstKeptM = 1000;

/// Good enough to stop looking for something better.
const goodM = 30;

/// The best of several measurements, oldest first. The newest one is not always the
/// most exact: indoors a device may jump from 15 metres to 900. An older one only counts
/// while it agrees with the newest, because otherwise the person has moved on. How old
/// they are says nothing: a device that rests may measure only once.
Place? bestPlace(List<Fix> fixes) {
  Place? best;
  Place? newest;
  for (final (:place, at: _) in fixes.reversed) {
    if (place.accuracyM > worstKeptM) continue;
    newest ??= place;
    if (!place.agreesWith(newest)) break;
    if (best == null || place.accuracyM < best.accuracyM) best = place;
  }
  return best;
}

/// Whether [found] should replace [kept] after an entry was saved. A little better is not
/// worth another line in its history.
bool isWorthReplacing(Place? kept, Place found) =>
    kept == null || found.accuracyM * 2 <= kept.accuracyM;

import 'dart:math';

import 'airport.dart';
import 'search_index.dart';
import 'time_zone_names.dart';

/// The parsed airports with every lookup index, built in one go so that it can
/// be created in a background isolate and handed over whole.
class Dataset {
  /// Indexes [airports].
  Dataset(this.airports)
    : searchIndex = SearchIndex(airports),
      _byLatitude = List<int>.generate(airports.length, (i) => i) {
    for (final airport in airports) {
      if (airport.iata.isNotEmpty) byIata[airport.iata] = airport;
      if (airport.icao.isNotEmpty) byIcao[airport.icao] = airport;
      (_byCountry[airport.countryCode] ??= []).add(airport);
      (_byContinent[airport.continent] ??= []).add(airport);
      (_byTimeZone[currentTimeZoneName(airport.time)] ??= []).add(airport);
      final type = airport.type.toLowerCase();
      (_byType[type] ??= []).add(airport);
      // 'airport' stands for large, medium and small airports.
      if (type.contains('airport')) (_byType['airport'] ??= []).add(airport);
    }
    _byLatitude.sort((a, b) {
      final byLat = airports[a].latitude.compareTo(airports[b].latitude);
      return byLat != 0 ? byLat : a.compareTo(b);
    });
  }

  /// All airports, in dataset order.
  final List<Airport> airports;

  /// Search keys, importance scores and city indexes.
  final SearchIndex searchIndex;

  /// Airports by uppercase IATA code.
  final Map<String, Airport> byIata = {};

  /// Airports by uppercase ICAO code.
  final Map<String, Airport> byIcao = {};

  final Map<String, List<Airport>> _byCountry = {};
  final Map<String, List<Airport>> _byContinent = {};
  final Map<String, List<Airport>> _byType = {};
  final Map<String, List<Airport>> _byTimeZone = {};

  /// Positions in [airports], sorted by latitude.
  final List<int> _byLatitude;

  // The lists below are the indexes themselves: callers must not hand them out.

  /// Airports of an uppercase country code, in dataset order.
  List<Airport> inCountry(String code) => _byCountry[code] ?? const [];

  /// Airports of an uppercase continent code, in dataset order.
  List<Airport> onContinent(String code) => _byContinent[code] ?? const [];

  /// Airports of a lowercase type, or of all airport types for 'airport'.
  List<Airport> ofType(String type) => _byType[type] ?? const [];

  /// Airports in a time zone, given by its current or a retired name.
  List<Airport> inTimeZone(String name) =>
      _byTimeZone[currentTimeZoneName(name)] ?? const [];

  /// First position in [_byLatitude] whose latitude is at least [lat].
  int _lowerBound(double lat) {
    var low = 0;
    var high = _byLatitude.length;
    while (low < high) {
      final mid = (low + high) >> 1;
      if (airports[_byLatitude[mid]].latitude < lat) {
        low = mid + 1;
      } else {
        high = mid;
      }
    }
    return low;
  }

  /// Airports within [radiusKm] of a point with their distances, nearest first.
  List<(Airport, double)> within(double lat, double lon, double radiusKm) {
    final latDelta = _maxLatitudeDelta(radiusKm);
    final found = <(int, double)>[];
    for (var p = _lowerBound(lat - latDelta); p < _byLatitude.length; p++) {
      final i = _byLatitude[p];
      final a = airports[i];
      if (a.latitude > lat + latDelta) break;
      final d = haversineDistance(lat, lon, a.latitude, a.longitude);
      if (d <= radiusKm) found.add((i, d));
    }
    found.sort((x, y) {
      final byDistance = x.$2.compareTo(y.$2);
      return byDistance != 0 ? byDistance : x.$1.compareTo(y.$1);
    });
    return [for (final (i, d) in found) (airports[i], d)];
  }

  /// The airport nearest to a point and its distance, or null without data.
  ///
  /// Walks outwards from the point's latitude and stops once the latitude
  /// difference alone is farther than the best match.
  (Airport, double)? nearest(double lat, double lon) {
    var best = -1;
    var bestDistance = double.infinity;
    void visit(int i) {
      final a = airports[i];
      final d = haversineDistance(lat, lon, a.latitude, a.longitude);
      if (d < bestDistance || (d == bestDistance && i < best)) {
        best = i;
        bestDistance = d;
      }
    }

    var up = _lowerBound(lat);
    var down = up - 1;
    var maxDelta = double.infinity;
    while (true) {
      final canGoUp =
          up < _byLatitude.length &&
          airports[_byLatitude[up]].latitude - lat <= maxDelta;
      final canGoDown =
          down >= 0 && lat - airports[_byLatitude[down]].latitude <= maxDelta;
      if (!canGoUp && !canGoDown) break;
      if (canGoUp) visit(_byLatitude[up++]);
      if (canGoDown) visit(_byLatitude[down--]);
      maxDelta = _maxLatitudeDelta(bestDistance);
    }
    return best < 0 ? null : (airports[best], bestDistance);
  }

  /// Degrees of latitude that cover [km], rounded up slightly so that floating
  /// point error never excludes a match.
  static double _maxLatitudeDelta(double km) => km / 111;
}

/// Great-circle distance between two points in kilometers (haversine formula).
double haversineDistance(double lat1, double lon1, double lat2, double lon2) {
  const earthRadiusKm = 6371.0;
  double rad(double deg) => deg * (pi / 180);

  final sinLat = sin(rad(lat2 - lat1) / 2);
  final sinLon = sin(rad(lon2 - lon1) / 2);
  // Rounding can push antipodal points slightly above 1.
  final a = min(
    1.0,
    sinLat * sinLat + cos(rad(lat1)) * cos(rad(lat2)) * sinLon * sinLon,
  );
  return earthRadiusKm * 2 * atan2(sqrt(a), sqrt(1 - a));
}

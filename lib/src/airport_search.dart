import 'airport.dart';

/// Which field produced an [AirportSearchResult] match.
enum SearchMatchType {
  iata('iata'),
  icao('icao'),
  cityCode('city_code'),
  city('city'),
  name('name'),
  fuzzy('fuzzy');

  const SearchMatchType(this.value);

  /// The name used by the other airport-data libraries ("iata", "city_code", ...).
  final String value;

  @override
  String toString() => value;
}

/// An airport returned by `AirportData.search`, with ranking details.
class AirportSearchResult {
  /// Creates an [AirportSearchResult].
  const AirportSearchResult({
    required this.airport,
    required this.score,
    required this.matchType,
  });

  /// The matching airport.
  final Airport airport;

  /// Relevance score (higher is better). Only meaningful for ordering.
  final double score;

  /// The field that produced the match.
  final SearchMatchType matchType;

  /// Converts this result to a JSON-compatible map.
  Map<String, dynamic> toJson() => {
    'airport': airport.toJson(),
    'score': score,
    'matchType': matchType.value,
  };

  @override
  String toString() =>
      'AirportSearchResult(${airport.iata}/${airport.icao}, '
      '$score, $matchType)';
}

/// The local time at an airport for a given instant.
class AirportLocalTime {
  /// Creates an [AirportLocalTime].
  const AirportLocalTime({
    required this.timeZone,
    required this.iso,
    required this.date,
    required this.time,
    required this.utcOffset,
    required this.utcOffsetString,
    required this.isDst,
    required this.local,
  });

  /// IANA time zone of the airport (e.g. "America/New_York").
  final String timeZone;

  /// Local date-time with offset in ISO 8601 form, e.g. "2026-11-10T07:00:00-05:00".
  final String iso;

  /// Local calendar date, "YYYY-MM-DD".
  final String date;

  /// Local wall-clock time, "HH:mm:ss" (24-hour).
  final String time;

  /// UTC offset in hours at that instant (e.g. -5, 5.5).
  final double utcOffset;

  /// UTC offset as "+HH:MM" / "-HH:MM".
  final String utcOffsetString;

  /// Whether daylight saving time is in effect at that instant.
  final bool isDst;

  /// The instant as a `TZDateTime` in the airport's time zone (from `package:timezone`).
  /// Its year/month/day/hour fields are local, so it can be passed to `intl`'s `DateFormat`.
  final DateTime local;

  /// Converts this time to a JSON-compatible map (without [local]).
  Map<String, dynamic> toJson() => {
    'timeZone': timeZone,
    'iso': iso,
    'date': date,
    'time': time,
    'utcOffset': utcOffset,
    'utcOffsetString': utcOffsetString,
    'isDst': isDst,
  };

  @override
  String toString() => 'AirportLocalTime($timeZone, $iso, isDst: $isDst)';
}

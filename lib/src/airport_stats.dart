/// Statistics about airports in a country.
class AirportCountryStats {
  const AirportCountryStats({
    required this.total,
    required this.byType,
    required this.withScheduledService,
    required this.averageRunwayLength,
    required this.averageElevation,
    required this.timezones,
  });

  /// Total number of airports.
  final int total;

  /// Breakdown of airports by type.
  final Map<String, int> byType;

  /// Number of airports with scheduled commercial service.
  final int withScheduledService;

  /// Average runway length in feet across all airports (with data).
  final double averageRunwayLength;

  /// Average elevation in feet across all airports (with data).
  final double averageElevation;

  /// List of unique timezones represented.
  final List<String> timezones;

  Map<String, dynamic> toJson() => {
    'total': total,
    'byType': byType,
    'withScheduledService': withScheduledService,
    'averageRunwayLength': averageRunwayLength,
    'averageElevation': averageElevation,
    'timezones': timezones,
  };
}

/// Statistics about airports on a continent.
class AirportContinentStats {
  const AirportContinentStats({
    required this.total,
    required this.byType,
    required this.byCountry,
    required this.withScheduledService,
    required this.averageRunwayLength,
    required this.averageElevation,
    required this.timezones,
  });

  /// Total number of airports.
  final int total;

  /// Breakdown of airports by type.
  final Map<String, int> byType;

  /// Breakdown of airport count by country code.
  final Map<String, int> byCountry;

  /// Number of airports with scheduled commercial service.
  final int withScheduledService;

  /// Average runway length in feet across all airports (with data).
  final double averageRunwayLength;

  /// Average elevation in feet across all airports (with data).
  final double averageElevation;

  /// List of unique timezones represented.
  final List<String> timezones;

  Map<String, dynamic> toJson() => {
    'total': total,
    'byType': byType,
    'byCountry': byCountry,
    'withScheduledService': withScheduledService,
    'averageRunwayLength': averageRunwayLength,
    'averageElevation': averageElevation,
    'timezones': timezones,
  };
}

/// External links associated with an airport.
class AirportLinks {
  const AirportLinks({
    this.website,
    this.wikipedia,
    this.flightradar24,
    this.radarbox,
    this.flightaware,
  });

  final String? website;
  final String? wikipedia;
  final String? flightradar24;
  final String? radarbox;
  final String? flightaware;

  Map<String, String?> toJson() => {
    'website': website,
    'wikipedia': wikipedia,
    'flightradar24': flightradar24,
    'radarbox': radarbox,
    'flightaware': flightaware,
  };
}

/// Result of a distance matrix calculation.
class DistanceMatrix {
  const DistanceMatrix({required this.airports, required this.distances});

  /// Information about each airport in the matrix.
  final List<DistanceMatrixAirport> airports;

  /// Distance map: distances[code1][code2] = distance in km.
  final Map<String, Map<String, double>> distances;

  Map<String, dynamic> toJson() => {
    'airports': airports.map((a) => a.toJson()).toList(),
    'distances': distances,
  };
}

/// Airport info used in distance matrix results.
class DistanceMatrixAirport {
  const DistanceMatrixAirport({
    required this.code,
    required this.name,
    required this.iata,
    required this.icao,
  });

  final String code;
  final String name;
  final String iata;
  final String icao;

  Map<String, String> toJson() => {
    'code': code,
    'name': name,
    'iata': iata,
    'icao': icao,
  };
}

/// Filters for advanced airport search. An airport must match every filter
/// that is set.
class AirportFilter {
  /// Creates an [AirportFilter].
  const AirportFilter({
    this.countryCode,
    this.continent,
    this.type,
    this.hasScheduledService,
    this.minRunwayFt,
    this.city,
    this.cityCode,
    this.faaCode,
    this.iata,
    this.icao,
    this.time,
    this.airport,
    this.elevationFt,
    this.runwayLength,
    this.wikipedia,
    this.website,
    this.flightradar24Url,
    this.radarboxUrl,
    this.flightawareUrl,
  });

  /// 2-letter ISO country code, case-insensitive.
  final String? countryCode;

  /// 2-letter continent code, case-insensitive.
  final String? continent;

  /// Airport type, or 'airport' for large, medium and small airports.
  final String? type;

  /// Whether the airport has scheduled commercial service.
  final bool? hasScheduledService;

  /// Minimum length of the longest runway in feet.
  final int? minRunwayFt;

  /// Exact city name (use `AirportData.getAirportsByCity` for a
  /// case/accent-insensitive match).
  final String? city;

  /// IATA city/metro code (e.g. "NYC"), case-insensitive.
  final String? cityCode;

  /// FAA location identifier (e.g. "80F"), case-insensitive.
  final String? faaCode;

  /// IATA code, case-insensitive. An empty string matches airports without one.
  final String? iata;

  /// ICAO code, case-insensitive. An empty string matches airports without one.
  final String? icao;

  /// IANA time zone. Retired spellings work too ("Europe/Kiev").
  final String? time;

  /// Exact airport name (use `AirportData.searchByName` for a partial match).
  final String? airport;

  /// Exact elevation in feet.
  final num? elevationFt;

  /// Exact length of the longest runway in feet.
  final num? runwayLength;

  /// Exact Wikipedia URL. An empty string matches airports without one.
  final String? wikipedia;

  /// Exact website URL. An empty string matches airports without one.
  final String? website;

  /// Exact Flightradar24 URL.
  final String? flightradar24Url;

  /// Exact RadarBox URL.
  final String? radarboxUrl;

  /// Exact FlightAware URL.
  final String? flightawareUrl;
}

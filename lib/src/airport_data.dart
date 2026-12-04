import 'dart:math';

import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'airport.dart';
import 'airport_search.dart';
import 'airport_stats.dart';
import 'data_loader.dart';
import 'search_index.dart';

/// Main class providing all airport data lookup and analysis functions.
class AirportData {
  // =========================================================================
  // Core Search Functions
  // =========================================================================

  /// Finds an airport by its 3-letter IATA code.
  ///
  /// Returns a list containing the matching airport, or throws if not found.
  /// The IATA code is case-insensitive.
  ///
  /// ```dart
  /// final airports = AirportData.getAirportByIata('LHR');
  /// print(airports.first.airport); // "London Heathrow Airport"
  /// ```
  static List<Airport> getAirportByIata(String iataCode) {
    if (iataCode.isEmpty) {
      throw ArgumentError('IATA code cannot be empty');
    }

    final code = iataCode.trim().toUpperCase();
    final airport = DataLoader.iataIndex[code];

    if (airport == null) {
      throw StateError('No data found for IATA code: $iataCode');
    }

    return [airport];
  }

  /// Finds an airport by its 4-character ICAO code.
  ///
  /// Returns a list containing the matching airport, or throws if not found.
  /// The ICAO code is case-insensitive.
  ///
  /// ```dart
  /// final airports = AirportData.getAirportByIcao('EGLL');
  /// print(airports.first.airport); // "London Heathrow Airport"
  /// ```
  static List<Airport> getAirportByIcao(String icaoCode) {
    if (icaoCode.isEmpty) {
      throw ArgumentError('ICAO code cannot be empty');
    }

    final code = icaoCode.trim().toUpperCase();
    final airport = DataLoader.icaoIndex[code];

    if (airport == null) {
      throw StateError('No data found for ICAO code: $icaoCode');
    }

    return [airport];
  }

  /// Searches for airports by name: partial, case- and accent-insensitive
  /// matching ("Zurich" matches "Zürich"). The query needs at least 2 letters
  /// or digits. For city-aware, ranked results use [search].
  ///
  /// ```dart
  /// final airports = AirportData.searchByName('Heathrow');
  /// ```
  static List<Airport> searchByName(String query) {
    final normalized = normalizeText(query);
    if (normalized.length < 2) {
      throw ArgumentError(
        'Search query must contain at least 2 letters or digits',
      );
    }

    final index = DataLoader.searchIndex;
    final airports = index.airports;
    return [
      for (var i = 0; i < airports.length; i++)
        if (index.normalizedName(i).contains(normalized)) airports[i],
    ];
  }

  /// Unified, ranked airport search across codes, cities and names.
  ///
  /// Ranking: exact IATA > exact ICAO > IATA city/metro code ("NYC", "LON") >
  /// exact city > city prefix > name prefix > name word prefix > substring >
  /// typo-tolerant match. Within each tier, large airports with scheduled
  /// service rank first. Matching is case- and accent-insensitive ("zurich"
  /// finds "Zürich"), an exact city match pulls in the rest of the metro area,
  /// and common former names are recognized ("Bombay", "Peking", "Roma").
  ///
  /// [limit] is 1-100 (default 10). [types] restricts to airport types,
  /// [countryCode] to a 2-letter country code, and [fuzzy] turns typo
  /// tolerance on or off.
  ///
  /// ```dart
  /// AirportData.search('New York').map((r) => r.airport.iata); // JFK, EWR, LGA, ...
  /// AirportData.search('frankfrut').first.airport.iata;        // FRA
  /// AirportData.search('paris', limit: 3, scheduledOnly: true);
  /// ```
  ///
  /// Throws [ArgumentError] if the query (at most 100 characters, with at
  /// least 2 letters or digits) or an option is invalid.
  static List<AirportSearchResult> search(
    String query, {
    int limit = 10,
    bool scheduledOnly = false,
    List<String>? types,
    String? countryCode,
    bool fuzzy = true,
  }) {
    if (query.runes.length > 100) {
      throw ArgumentError('Search query must not exceed 100 characters');
    }
    if (normalizeText(query).length < 2) {
      throw ArgumentError(
        'Search query must contain at least 2 letters or digits',
      );
    }
    if (limit < 1 || limit > 100) {
      throw ArgumentError('Invalid limit. Must be between 1 and 100');
    }
    if (types != null &&
        (types.isEmpty || types.any((t) => t.trim().isEmpty))) {
      throw ArgumentError(
        'Invalid types. Expected a non-empty list of airport type strings',
      );
    }
    String? country;
    if (countryCode != null) {
      final cc = countryCode.trim();
      if (!RegExp(r'^[A-Za-z]{2}$').hasMatch(cc)) {
        throw ArgumentError(
          "Invalid countryCode. Expected a 2-letter country code, e.g. 'GB'",
        );
      }
      country = cc.toUpperCase();
    }
    final index = DataLoader.searchIndex;
    return [
      for (final s in index.rank(
        query,
        limit: limit,
        scheduledOnly: scheduledOnly,
        types: types,
        countryCode: country,
        fuzzy: fuzzy,
      ))
        AirportSearchResult(
          airport: index.airports[s.index],
          score: (s.score * 100).round() / 100,
          matchType: s.matchType,
        ),
    ];
  }

  /// Finds airports serving a city: a case- and accent-insensitive exact match
  /// on the city name, major scheduled-service airports first. Common former
  /// and alternative names are recognized ("Bombay", "Peking", "Athens").
  ///
  /// Some airports list the municipality they are in rather than the metro
  /// area they serve (EWR is "Newark"); use [getAirportsByCityCode] for metro
  /// areas. Returns an empty list when nothing matches.
  ///
  /// ```dart
  /// AirportData.getAirportsByCity('sao paulo'); // GRU, CGH, ...
  /// ```
  static List<Airport> getAirportsByCity(String city) {
    final key = normalizeText(city);
    if (key.isEmpty) {
      throw ArgumentError('City must be a non-empty string');
    }
    return DataLoader.searchIndex.byCity(key);
  }

  /// Finds all airports sharing an IATA city/metro code ("NYC" -> JFK, EWR,
  /// LGA, ...; "LON" -> LHR, LGW, STN, ...), major airports first.
  /// Case-insensitive. Returns an empty list when nothing matches.
  ///
  /// ```dart
  /// AirportData.getAirportsByCityCode('NYC');
  /// ```
  static List<Airport> getAirportsByCityCode(String cityCode) {
    final code = cityCode.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(code)) {
      throw ArgumentError(
        "Invalid city code format. Please provide a 3-letter code, e.g. 'NYC'",
      );
    }
    return DataLoader.searchIndex.byCityCode(code);
  }

  // =========================================================================
  // Geographic Functions
  // =========================================================================

  /// Finds airports within a specified radius of given coordinates.
  ///
  /// [lat] and [lon] are the center coordinates.
  /// [radiusKm] is the search radius in kilometers. [limit] optionally caps
  /// the number of results (the nearest ones).
  ///
  /// Returns airports sorted by distance (nearest first), each with a
  /// [distance] field populated.
  ///
  /// ```dart
  /// final nearby = AirportData.findNearbyAirports(51.5074, -0.1278, 100);
  /// final closest3 = AirportData.findNearbyAirports(51.5074, -0.1278, 100, limit: 3);
  /// ```
  static List<Airport> findNearbyAirports(
    double lat,
    double lon,
    double radiusKm, {
    int? limit,
  }) {
    if (limit != null && limit < 1) {
      throw ArgumentError('Invalid limit. Must be a positive integer');
    }
    final airports = DataLoader.loadAirports();
    final results = <Airport>[];

    for (final airport in airports) {
      final dist = _haversineDistance(
        lat,
        lon,
        airport.latitude,
        airport.longitude,
      );
      if (dist <= radiusKm) {
        results.add(
          airport.copyWithDistance(double.parse(dist.toStringAsFixed(2))),
        );
      }
    }

    results.sort((a, b) => a.distance!.compareTo(b.distance!));
    if (limit != null && results.length > limit) {
      return results.sublist(0, limit);
    }
    return results;
  }

  /// Calculates the great-circle distance between two airports.
  ///
  /// Accepts either IATA or ICAO codes. Returns distance in kilometers.
  ///
  /// ```dart
  /// final distance = AirportData.calculateDistance('LHR', 'JFK');
  /// print(distance); // approximately 5541
  /// ```
  static double calculateDistance(String code1, String code2) {
    final airport1 = _resolveAirport(code1);
    final airport2 = _resolveAirport(code2);

    if (airport1 == null) {
      throw ArgumentError('Airport not found for code: $code1');
    }
    if (airport2 == null) {
      throw ArgumentError('Airport not found for code: $code2');
    }

    return _haversineDistance(
      airport1.latitude,
      airport1.longitude,
      airport2.latitude,
      airport2.longitude,
    );
  }

  // =========================================================================
  // Filtering Functions
  // =========================================================================

  /// Finds all airports in a specific country.
  ///
  /// [countryCode] is a 2-letter ISO country code (case-insensitive).
  ///
  /// ```dart
  /// final usAirports = AirportData.getAirportByCountryCode('US');
  /// ```
  static List<Airport> getAirportByCountryCode(String countryCode) {
    if (countryCode.isEmpty) {
      throw ArgumentError('Country code cannot be empty');
    }

    final code = countryCode.trim().toUpperCase();
    final airports = DataLoader.loadAirports();

    return airports.where((a) => a.countryCode == code).toList();
  }

  /// Finds all airports on a specific continent.
  ///
  /// [continentCode] is a 2-letter continent code: AS, EU, NA, SA, AF, OC, AN.
  ///
  /// ```dart
  /// final asianAirports = AirportData.getAirportByContinent('AS');
  /// ```
  static List<Airport> getAirportByContinent(String continentCode) {
    if (continentCode.isEmpty) {
      throw ArgumentError('Continent code cannot be empty');
    }

    final code = continentCode.trim().toUpperCase();
    final airports = DataLoader.loadAirports();

    return airports.where((a) => a.continent == code).toList();
  }

  /// Finds airports by their type.
  ///
  /// Available types: large_airport, medium_airport, small_airport,
  /// heliport, seaplane_base.
  ///
  /// Using 'airport' as the type returns large, medium, and small airports.
  /// The search is case-insensitive.
  ///
  /// ```dart
  /// final largeAirports = AirportData.getAirportsByType('large_airport');
  /// final allAirports = AirportData.getAirportsByType('airport');
  /// final firstFive = AirportData.getAirportsByType('large_airport', limit: 5);
  /// ```
  static List<Airport> getAirportsByType(String type, {int? limit}) {
    if (limit != null && limit < 1) {
      throw ArgumentError('Invalid limit. Must be a positive integer');
    }
    final lowerType = type.trim().toLowerCase();
    final airports = DataLoader.loadAirports();

    final matches = lowerType == 'airport'
        ? airports.where((a) => a.type.toLowerCase().contains('airport'))
        : airports.where((a) => a.type.toLowerCase() == lowerType);
    return (limit != null ? matches.take(limit) : matches).toList();
  }

  /// Finds all airports within a specific timezone.
  ///
  /// ```dart
  /// final londonAirports = AirportData.getAirportsByTimezone('Europe/London');
  /// ```
  static List<Airport> getAirportsByTimezone(String timezone) {
    if (timezone.isEmpty) {
      throw ArgumentError('Timezone cannot be empty');
    }

    final airports = DataLoader.loadAirports();
    return airports.where((a) => a.time == timezone).toList();
  }

  // =========================================================================
  // Advanced Functions
  // =========================================================================

  /// Finds airports matching multiple criteria.
  ///
  /// Supported filter keys:
  /// - `country_code`: 2-letter country code
  /// - `continent`: 2-letter continent code
  /// - `type`: airport type (or 'airport' for all airport types)
  /// - `has_scheduled_service`: bool
  /// - `min_runway_ft`: minimum runway length in feet
  /// - `city`: exact city name
  /// - `city_code`: IATA city/metro code
  /// - `faa_code`: FAA location identifier
  ///
  /// ```dart
  /// final airports = AirportData.findAirports(AirportFilter(
  ///   countryCode: 'GB',
  ///   type: 'large_airport',
  ///   hasScheduledService: true,
  /// ));
  /// ```
  static List<Airport> findAirports(AirportFilter filters) {
    final airports = DataLoader.loadAirports();

    return airports.where((a) {
      if (filters.countryCode != null &&
          a.countryCode.toUpperCase() !=
              filters.countryCode!.trim().toUpperCase()) {
        return false;
      }

      if (filters.continent != null &&
          a.continent.toUpperCase() !=
              filters.continent!.trim().toUpperCase()) {
        return false;
      }

      if (filters.city != null && a.city != filters.city) return false;

      if (filters.cityCode != null &&
          a.cityCode != filters.cityCode!.trim().toUpperCase()) {
        return false;
      }

      if (filters.faaCode != null &&
          a.faaCode != filters.faaCode!.trim().toUpperCase()) {
        return false;
      }

      if (filters.type != null) {
        final filterType = filters.type!.toLowerCase();
        if (filterType == 'airport') {
          if (!a.type.toLowerCase().contains('airport')) return false;
        } else {
          if (a.type.toLowerCase() != filterType) return false;
        }
      }

      if (filters.hasScheduledService != null) {
        if (a.scheduledService != filters.hasScheduledService!) return false;
      }

      if (filters.minRunwayFt != null) {
        final runway = int.tryParse(a.runwayLength) ?? 0;
        if (runway < filters.minRunwayFt!) return false;
      }

      return true;
    }).toList();
  }

  /// Provides up to 10 autocomplete suggestions, ranked like [search] without
  /// typo tolerance: IATA/ICAO codes (including partial ICAO codes), cities,
  /// metro codes and names, major airports first. Queries shorter than 2 or
  /// longer than 100 characters return an empty list.
  ///
  /// ```dart
  /// final suggestions = AirportData.getAutocompleteSuggestions('Lon');
  /// ```
  static List<Airport> getAutocompleteSuggestions(String query) {
    if (query.length < 2 || query.length > 100) return [];
    final index = DataLoader.searchIndex;
    return [
      for (final s in index.rank(query, limit: 10, fuzzy: false))
        index.airports[s.index],
    ];
  }

  // =========================================================================
  // Time Zone & Local Time
  // =========================================================================

  static bool _timeZonesLoaded = false;

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  static tz.Location _airportLocation(String code) {
    final airport = _resolveAirport(code);
    if (airport == null) {
      throw ArgumentError('Airport not found for code: $code');
    }
    if (!_timeZonesLoaded) {
      tzdata.initializeTimeZones();
      _timeZonesLoaded = true;
    }
    try {
      return tz.getLocation(legacyTimeZones[airport.time] ?? airport.time);
    } on tz.LocationNotFoundException {
      throw ArgumentError(
        "Unknown time zone '${airport.time}' for airport $code",
      );
    }
  }

  static String _pad(int n, [int width = 2]) =>
      n.toString().padLeft(width, '0');

  /// Gets an airport's real UTC offset in hours at [date] (default: now),
  /// accounting for daylight saving time. Prefer this over [Airport.utc],
  /// which is a July snapshot.
  ///
  /// ```dart
  /// AirportData.getUtcOffset('JFK', DateTime.utc(2026, 7, 1, 12)); // -4.0
  /// AirportData.getUtcOffset('JFK', DateTime.utc(2026, 12, 1, 12)); // -5.0
  /// ```
  static double getUtcOffset(String code, [DateTime? date]) {
    final location = _airportLocation(code);
    final local = tz.TZDateTime.from(date ?? DateTime.now(), location);
    return local.timeZoneOffset.inSeconds / 3600;
  }

  /// Gets the local date and time at an airport for [date] (default: now),
  /// accounting for daylight saving time.
  ///
  /// ```dart
  /// final t = AirportData.getLocalTime('LHR', DateTime.utc(2026, 7, 1, 12));
  /// print(t.iso);   // 2026-07-01T13:00:00+01:00
  /// print(t.isDst); // true
  /// ```
  static AirportLocalTime getLocalTime(String code, [DateTime? date]) {
    final location = _airportLocation(code);
    final local = tz.TZDateTime.from(date ?? DateTime.now(), location);
    final offset = local.timeZoneOffset.inSeconds;

    // Trust the tz database's DST flag, so permanent offset changes (e.g.
    // Moscow moving from +04 to +03 in October 2014) are not reported as DST.
    // The one exception, kept for parity with airport-data-js, is a negative
    // DST such as Morocco's Ramadan shift: the zone drops below its usual
    // offset, and that usual offset is itself flagged as DST in the
    // (rearguard) data, so the flag alone would report false.
    tz.TZDateTime sample(int month) =>
        tz.TZDateTime.from(DateTime.utc(local.year, month), location);
    final jan = sample(1), jul = sample(7);
    final usual = min(
      jan.timeZoneOffset.inSeconds,
      jul.timeZoneOffset.inSeconds,
    );
    final isDst =
        local.timeZone.isDst ||
        (offset < usual && jan.timeZone.isDst && jul.timeZone.isDst);

    final minutes = offset.abs() ~/ 60;
    final offsetString =
        '${offset < 0 ? '-' : '+'}${_pad(minutes ~/ 60)}:${_pad(minutes % 60)}';
    final dateString =
        '${_pad(local.year, 4)}-${_pad(local.month)}-${_pad(local.day)}';
    final timeString =
        '${_pad(local.hour)}:${_pad(local.minute)}:${_pad(local.second)}';
    return AirportLocalTime(
      timeZone: location.name,
      iso: '${dateString}T$timeString$offsetString',
      date: dateString,
      time: timeString,
      utcOffset: offset / 3600,
      utcOffsetString: offsetString,
      isDst: isDst,
      local: local,
    );
  }

  /// Formats [date] (default: now) in an airport's local time.
  ///
  /// Without a [formatter], returns English text like "Nov 10, 2026, 9:00 AM".
  /// Pass a [formatter] to control the output; it receives the local
  /// `TZDateTime`, so `intl`'s `DateFormat(...).format` works directly:
  ///
  /// ```dart
  /// AirportData.formatAirportTime('NRT', date: DateTime.utc(2026, 11, 10));
  /// // "Nov 10, 2026, 9:00 AM"
  /// AirportData.formatAirportTime('CDG', formatter: DateFormat.Hm('fr').format);
  /// ```
  static String formatAirportTime(
    String code, {
    DateTime? date,
    String Function(DateTime local)? formatter,
  }) {
    final location = _airportLocation(code);
    final local = tz.TZDateTime.from(date ?? DateTime.now(), location);
    if (formatter != null) return formatter(local);
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final period = local.hour < 12 ? 'AM' : 'PM';
    return '${_months[local.month - 1]} ${local.day}, ${local.year}, '
        '$hour12:${_pad(local.minute)} $period';
  }

  /// Gets external links for an airport using IATA or ICAO code.
  ///
  /// Returns an [AirportLinks] object with available URLs.
  ///
  /// ```dart
  /// final links = AirportData.getAirportLinks('SIN');
  /// print(links.wikipedia);
  /// ```
  static AirportLinks getAirportLinks(String code) {
    final airport = _resolveAirport(code);

    if (airport == null) {
      throw ArgumentError('Airport not found for code: $code');
    }

    return AirportLinks(
      website: airport.website.isNotEmpty ? airport.website : null,
      wikipedia: airport.wikipedia.isNotEmpty ? airport.wikipedia : null,
      flightradar24: airport.flightradar24Url.isNotEmpty
          ? airport.flightradar24Url
          : null,
      radarbox: airport.radarboxUrl.isNotEmpty ? airport.radarboxUrl : null,
      flightaware: airport.flightawareUrl.isNotEmpty
          ? airport.flightawareUrl
          : null,
    );
  }

  // =========================================================================
  // Statistical & Analytical Functions
  // =========================================================================

  /// Gets comprehensive statistics about airports in a specific country.
  ///
  /// Throws if no airports are found for the given country code.
  ///
  /// ```dart
  /// final stats = AirportData.getAirportStatsByCountry('US');
  /// print(stats.total);
  /// print(stats.byType['large_airport']);
  /// ```
  static AirportCountryStats getAirportStatsByCountry(String countryCode) {
    final code = countryCode.trim().toUpperCase();
    final airports = DataLoader.loadAirports()
        .where((a) => a.countryCode == code)
        .toList();

    if (airports.isEmpty) {
      throw StateError('No airports found for country code: $countryCode');
    }

    return _buildCountryStats(airports);
  }

  /// Gets comprehensive statistics about airports on a specific continent.
  ///
  /// Throws if no airports are found for the given continent code.
  ///
  /// ```dart
  /// final stats = AirportData.getAirportStatsByContinent('AS');
  /// print(stats.total);
  /// print(stats.byCountry);
  /// ```
  static AirportContinentStats getAirportStatsByContinent(
    String continentCode,
  ) {
    final code = continentCode.trim().toUpperCase();
    final airports = DataLoader.loadAirports()
        .where((a) => a.continent == code)
        .toList();

    if (airports.isEmpty) {
      throw StateError('No airports found for continent code: $continentCode');
    }

    return _buildContinentStats(airports);
  }

  /// Gets the largest airports on a continent by runway length or elevation.
  ///
  /// [continentCode] is a 2-letter continent code.
  /// [limit] is the maximum number of results (default 10).
  /// [sortBy] is either 'runway' (default) or 'elevation'.
  ///
  /// ```dart
  /// final top5 = AirportData.getLargestAirportsByContinent('AS', 5, 'runway');
  /// ```
  static List<Airport> getLargestAirportsByContinent(
    String continentCode, [
    int limit = 10,
    String sortBy = 'runway',
  ]) {
    final code = continentCode.trim().toUpperCase();
    final airports = DataLoader.loadAirports()
        .where((a) => a.continent == code)
        .toList();

    if (sortBy == 'elevation') {
      airports.sort((a, b) {
        final elevA = int.tryParse(a.elevationFt) ?? 0;
        final elevB = int.tryParse(b.elevationFt) ?? 0;
        return elevB.compareTo(elevA);
      });
    } else {
      airports.sort((a, b) {
        final runwayA = int.tryParse(a.runwayLength) ?? 0;
        final runwayB = int.tryParse(b.runwayLength) ?? 0;
        return runwayB.compareTo(runwayA);
      });
    }

    return airports.take(limit).toList();
  }

  // =========================================================================
  // Bulk Operations
  // =========================================================================

  /// Fetches multiple airports by their IATA or ICAO codes in one call.
  ///
  /// Returns a list of airports in the same order as the input codes.
  /// Returns `null` for codes that are not found.
  ///
  /// ```dart
  /// final airports = AirportData.getMultipleAirports(['SIN', 'LHR', 'JFK']);
  /// ```
  static List<Airport?> getMultipleAirports(List<String> codes) {
    if (codes.isEmpty) return [];

    // Ensure data is loaded
    DataLoader.loadAirports();

    return codes.map((code) => _resolveAirport(code)).toList();
  }

  /// Calculates distances between all pairs of airports in a list.
  ///
  /// Requires at least 2 valid airport codes.
  ///
  /// ```dart
  /// final matrix = AirportData.calculateDistanceMatrix(['SIN', 'LHR', 'JFK']);
  /// print(matrix.distances['SIN']!['LHR']);
  /// ```
  static DistanceMatrix calculateDistanceMatrix(List<String> codes) {
    if (codes.length < 2) {
      throw ArgumentError(
        'At least 2 airport codes are required for distance matrix',
      );
    }

    // Ensure data is loaded
    DataLoader.loadAirports();

    final resolvedAirports = <String, Airport>{};
    for (final code in codes) {
      final airport = _resolveAirport(code);
      if (airport == null) {
        throw ArgumentError('Airport not found for code: $code');
      }
      resolvedAirports[code] = airport;
    }

    final matrixAirports = codes.map((code) {
      final a = resolvedAirports[code]!;
      return DistanceMatrixAirport(
        code: code,
        name: a.airport,
        iata: a.iata,
        icao: a.icao,
      );
    }).toList();

    final distances = <String, Map<String, double>>{};
    for (final code1 in codes) {
      distances[code1] = {};
      for (final code2 in codes) {
        if (code1 == code2) {
          distances[code1]![code2] = 0;
        } else {
          final a1 = resolvedAirports[code1]!;
          final a2 = resolvedAirports[code2]!;
          final dist = _haversineDistance(
            a1.latitude,
            a1.longitude,
            a2.latitude,
            a2.longitude,
          );
          distances[code1]![code2] = double.parse(dist.toStringAsFixed(0));
        }
      }
    }

    return DistanceMatrix(airports: matrixAirports, distances: distances);
  }

  /// Finds the single nearest airport to given coordinates.
  ///
  /// Optionally filters by type and/or country code.
  /// Returns the airport with a [distance] field populated in km.
  ///
  /// ```dart
  /// final nearest = AirportData.findNearestAirport(1.35019, 103.994003);
  /// print(nearest.airport); // "Singapore Changi Airport"
  /// ```
  static Airport findNearestAirport(
    double lat,
    double lon, [
    AirportFilter? filters,
  ]) {
    var airports = DataLoader.loadAirports();

    if (filters != null) {
      airports = findAirports(filters);
    }

    if (airports.isEmpty) {
      throw StateError('No airports match the given filters');
    }

    Airport? nearest;
    double minDist = double.infinity;

    for (final airport in airports) {
      final dist = _haversineDistance(
        lat,
        lon,
        airport.latitude,
        airport.longitude,
      );
      if (dist < minDist) {
        minDist = dist;
        nearest = airport;
      }
    }

    return nearest!.copyWithDistance(double.parse(minDist.toStringAsFixed(2)));
  }

  // =========================================================================
  // Validation & Utilities
  // =========================================================================

  /// Validates if an IATA code exists in the database.
  ///
  /// The code is case-insensitive. Returns `false` for codes that are not 3 letters
  /// or that don't exist in the database.
  ///
  /// ```dart
  /// final isValid = AirportData.validateIataCode('SIN'); // true
  /// final isInvalid = AirportData.validateIataCode('XYZ'); // false
  /// ```
  static bool validateIataCode(String code) {
    final normalized = code.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(normalized)) return false;

    return DataLoader.iataIndex.containsKey(normalized);
  }

  /// Validates if an ICAO code exists in the database.
  ///
  /// The code is case-insensitive. Returns `false` for codes that are not 4 alphanumeric
  /// characters or that don't exist in the database.
  ///
  /// ```dart
  /// final isValid = AirportData.validateIcaoCode('WSSS'); // true
  /// ```
  static bool validateIcaoCode(String code) {
    final normalized = code.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{4}$').hasMatch(normalized)) return false;

    return DataLoader.icaoIndex.containsKey(normalized);
  }

  /// Gets the count of airports matching the given filters.
  ///
  /// If no filters are provided, returns the total count of all airports.
  ///
  /// ```dart
  /// final total = AirportData.getAirportCount();
  /// final usLarge = AirportData.getAirportCount(AirportFilter(
  ///   countryCode: 'US',
  ///   type: 'large_airport',
  /// ));
  /// ```
  static int getAirportCount([AirportFilter? filters]) {
    if (filters == null) {
      return DataLoader.loadAirports().length;
    }
    return findAirports(filters).length;
  }

  /// Checks if an airport has scheduled commercial service.
  ///
  /// Accepts either IATA or ICAO codes.
  ///
  /// ```dart
  /// final operational = AirportData.isAirportOperational('SIN'); // true
  /// ```
  static bool isAirportOperational(String code) {
    final airport = _resolveAirport(code);

    if (airport == null) {
      throw ArgumentError('Airport not found for code: $code');
    }

    return airport.scheduledService;
  }

  // =========================================================================
  // Private Helpers
  // =========================================================================

  /// Resolves an airport by trying IATA first, then ICAO.
  static Airport? _resolveAirport(String code) {
    final upperCode = code.trim().toUpperCase();
    if (upperCode.isEmpty) return null;

    // Ensure data is loaded
    DataLoader.loadAirports();

    // Try IATA first (3-letter codes)
    final byIata = DataLoader.iataIndex[upperCode];
    if (byIata != null) return byIata;

    // Try ICAO (4-letter codes)
    final byIcao = DataLoader.icaoIndex[upperCode];
    if (byIcao != null) return byIcao;

    return null;
  }

  /// Calculates the great-circle distance between two points using the
  /// Haversine formula.
  ///
  /// Returns distance in kilometers.
  static double _haversineDistance(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusKm = 6371.0;

    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);

    final a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_degToRad(lat1)) *
            cos(_degToRad(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return earthRadiusKm * c;
  }

  static double _degToRad(double deg) => deg * (pi / 180);

  static AirportCountryStats _buildCountryStats(List<Airport> airports) {
    final byType = <String, int>{};
    var withScheduledService = 0;
    var totalRunway = 0.0;
    var runwayCount = 0;
    var totalElevation = 0.0;
    var elevationCount = 0;
    final timezoneSet = <String>{};

    for (final a in airports) {
      byType[a.type] = (byType[a.type] ?? 0) + 1;

      if (a.scheduledService) withScheduledService++;

      final runway = int.tryParse(a.runwayLength);
      if (runway != null && runway > 0) {
        totalRunway += runway;
        runwayCount++;
      }

      final elevation = int.tryParse(a.elevationFt);
      if (elevation != null) {
        totalElevation += elevation;
        elevationCount++;
      }

      if (a.time.isNotEmpty) {
        timezoneSet.add(a.time);
      }
    }

    return AirportCountryStats(
      total: airports.length,
      byType: byType,
      withScheduledService: withScheduledService,
      averageRunwayLength: runwayCount > 0
          ? double.parse((totalRunway / runwayCount).toStringAsFixed(0))
          : 0,
      averageElevation: elevationCount > 0
          ? double.parse((totalElevation / elevationCount).toStringAsFixed(0))
          : 0,
      timezones: timezoneSet.toList()..sort(),
    );
  }

  static AirportContinentStats _buildContinentStats(List<Airport> airports) {
    final byType = <String, int>{};
    final byCountry = <String, int>{};
    var withScheduledService = 0;
    var totalRunway = 0.0;
    var runwayCount = 0;
    var totalElevation = 0.0;
    var elevationCount = 0;
    final timezoneSet = <String>{};

    for (final a in airports) {
      byType[a.type] = (byType[a.type] ?? 0) + 1;
      byCountry[a.countryCode] = (byCountry[a.countryCode] ?? 0) + 1;

      if (a.scheduledService) withScheduledService++;

      final runway = int.tryParse(a.runwayLength);
      if (runway != null && runway > 0) {
        totalRunway += runway;
        runwayCount++;
      }

      final elevation = int.tryParse(a.elevationFt);
      if (elevation != null) {
        totalElevation += elevation;
        elevationCount++;
      }

      if (a.time.isNotEmpty) {
        timezoneSet.add(a.time);
      }
    }

    return AirportContinentStats(
      total: airports.length,
      byType: byType,
      byCountry: byCountry,
      withScheduledService: withScheduledService,
      averageRunwayLength: runwayCount > 0
          ? double.parse((totalRunway / runwayCount).toStringAsFixed(0))
          : 0,
      averageElevation: elevationCount > 0
          ? double.parse((totalElevation / elevationCount).toStringAsFixed(0))
          : 0,
      timezones: timezoneSet.toList()..sort(),
    );
  }
}

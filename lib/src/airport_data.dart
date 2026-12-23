import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'airport.dart';
import 'airport_search.dart';
import 'airport_stats.dart';
import 'airport_tools.dart' as tools;
import 'data_loader.dart';
import 'dataset.dart';
import 'daylight_saving.dart';
import 'exceptions.dart';
import 'search_index.dart';
import 'time_zone_names.dart';

/// Main class providing all airport data lookup and analysis functions.
///
/// Every error is an [AirportDataException]: an [AirportValidationException] for
/// malformed input, or an [AirportNotFoundException] when a lookup for one
/// airport, or statistics, find nothing. Functions that return a list of matches
/// return an empty list instead.
class AirportData {
  // =========================================================================
  // Loading
  // =========================================================================

  /// Loads the dataset in a background isolate.
  ///
  /// The first lookup otherwise parses it on the calling isolate, which shows as
  /// a pause in a Flutter app. Call this once at startup, or while a splash
  /// screen is visible. It returns immediately when the data is already loaded,
  /// and every other function works without it. On the web, which has no
  /// isolates, the work still happens on the main thread.
  ///
  /// ```dart
  /// await AirportData.init();
  /// ```
  static Future<void> init() => DataLoader.loadInBackground();

  /// Whether the dataset is in memory, so lookups do not have to parse it.
  static bool get isLoaded => DataLoader.isLoaded;

  /// Whether this build uses the smaller lite dataset: only airports with an IATA
  /// code, and no website, Wikipedia or tracker links. Choose it at compile time
  /// with `--define=airport_data.lite=true` (`--dart-define` in Flutter).
  static const bool isLite = isLiteBuild;

  // =========================================================================
  // Core Search Functions
  // =========================================================================

  /// Finds an airport by its 3-letter IATA code.
  ///
  /// Returns a list containing the matching airport, or throws an
  /// [AirportNotFoundException] if there is none.
  /// The IATA code is case-insensitive.
  ///
  /// ```dart
  /// final airports = AirportData.getAirportByIata('LHR');
  /// print(airports.first.airport); // "London Heathrow Airport"
  /// ```
  static List<Airport> getAirportByIata(String iataCode) {
    final code = _code(
      iataCode,
      _threeAlphanumerics,
      "Invalid IATA format. Please provide a 3-character code, e.g. 'LHR'",
    );
    final airport = DataLoader.dataset.byIata[code];

    if (airport == null) {
      throw AirportNotFoundException('No data found for IATA code: $iataCode');
    }

    return [airport];
  }

  /// Finds an airport by its 4-character ICAO code.
  ///
  /// Returns a list containing the matching airport, or throws an
  /// [AirportNotFoundException] if there is none.
  /// The ICAO code is case-insensitive.
  ///
  /// ```dart
  /// final airports = AirportData.getAirportByIcao('EGLL');
  /// print(airports.first.airport); // "London Heathrow Airport"
  /// ```
  static List<Airport> getAirportByIcao(String icaoCode) {
    final code = _code(
      icaoCode,
      _fourAlphanumerics,
      "Invalid ICAO format. Please provide a 4-character code, e.g. 'EGLL'",
    );
    final airport = DataLoader.dataset.byIcao[code];

    if (airport == null) {
      throw AirportNotFoundException('No data found for ICAO code: $icaoCode');
    }

    return [airport];
  }

  /// Searches for airports by name: partial, case- and accent-insensitive
  /// matching ("Zurich" matches "Zürich"). The query needs at least 2 Latin
  /// letters or digits. For city-aware, ranked results use [search].
  ///
  /// ```dart
  /// final airports = AirportData.searchByName('Heathrow');
  /// ```
  static List<Airport> searchByName(String query) {
    final normalized = normalizeText(query);
    if (normalized.length < 2) {
      throw AirportValidationException(
        'Search query must contain at least 2 Latin letters or digits',
      );
    }

    final index = DataLoader.dataset.searchIndex;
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
  /// Throws an [AirportValidationException] if the query (at most 100 characters,
  /// with at least 2 Latin letters or digits) or an option is invalid.
  static List<AirportSearchResult> search(
    String query, {
    int limit = 10,
    bool scheduledOnly = false,
    List<String>? types,
    String? countryCode,
    bool fuzzy = true,
  }) {
    if (query.runes.length > 100) {
      throw AirportValidationException(
        'Search query must not exceed 100 characters',
      );
    }
    if (normalizeText(query).length < 2) {
      throw AirportValidationException(
        'Search query must contain at least 2 Latin letters or digits',
      );
    }
    if (limit < 1 || limit > 100) {
      throw AirportValidationException(
        'Invalid limit. Must be between 1 and 100',
      );
    }
    if (types != null &&
        (types.isEmpty || types.any((t) => t.trim().isEmpty))) {
      throw AirportValidationException(
        'Invalid types. Expected a non-empty list of airport type strings',
      );
    }
    String? country;
    if (countryCode != null) {
      country = _code(
        countryCode,
        _twoLetters,
        "Invalid countryCode. Expected a 2-letter country code, e.g. 'GB'",
      );
    }
    final index = DataLoader.dataset.searchIndex;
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
    if (city.runes.length > 100) {
      throw AirportValidationException('City must not exceed 100 characters');
    }
    final key = normalizeText(city);
    if (key.isEmpty) {
      throw AirportValidationException('City must be a non-empty string');
    }
    return DataLoader.dataset.searchIndex.byCity(key);
  }

  /// Finds all airports sharing an IATA city/metro code ("NYC" -> JFK, EWR,
  /// LGA, ...; "LON" -> LHR, LGW, STN, ...), major airports first.
  /// Case-insensitive. Returns an empty list when nothing matches.
  ///
  /// ```dart
  /// AirportData.getAirportsByCityCode('NYC');
  /// ```
  static List<Airport> getAirportsByCityCode(String cityCode) {
    final code = _code(
      cityCode,
      _threeLetters,
      "Invalid city code format. Please provide a 3-letter code, e.g. 'NYC'",
    );
    return DataLoader.dataset.searchIndex.byCityCode(code);
  }

  // =========================================================================
  // Geographic Functions
  // =========================================================================

  /// Finds airports within a specified radius of given coordinates.
  ///
  /// [lat] (-90 to 90) and [lon] (-180 to 180) are the center coordinates.
  /// [radiusKm] is the search radius in kilometers, above 0. [limit] optionally caps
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
    _checkCoordinates(lat, lon);
    if (!radiusKm.isFinite || radiusKm <= 0) {
      throw AirportValidationException(
        'Invalid radius. Must be a positive finite number in kilometers',
      );
    }
    _checkLimit(limit);
    final matches = DataLoader.dataset.within(lat, lon, radiusKm);
    return [
      for (final (airport, distance) in matches.take(limit ?? matches.length))
        airport.copyWithDistance(_round2(distance)),
    ];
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
    final airport1 = _requireAirport(code1);
    final airport2 = _requireAirport(code2);

    return haversineDistance(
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
  /// [countryCode] is a 2-letter ISO country code (case-insensitive). Returns an
  /// empty list when the country has no airports.
  ///
  /// ```dart
  /// final usAirports = AirportData.getAirportByCountryCode('US');
  /// ```
  static List<Airport> getAirportByCountryCode(String countryCode) {
    return DataLoader.dataset.inCountry(_countryCode(countryCode)).toList();
  }

  /// Finds all airports on a specific continent.
  ///
  /// [continentCode] is a 2-letter continent code: AS, EU, NA, SA, AF, OC, AN.
  ///
  /// ```dart
  /// final asianAirports = AirportData.getAirportByContinent('AS');
  /// ```
  static List<Airport> getAirportByContinent(String continentCode) {
    return DataLoader.dataset
        .onContinent(_continentCode(continentCode))
        .toList();
  }

  /// Finds airports by their type.
  ///
  /// Available types: large_airport, medium_airport, small_airport,
  /// heliport, seaplane_base, closed. An unknown type returns an empty list.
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
    _checkLimit(limit);
    final lowerType = type.trim().toLowerCase();
    if (lowerType.isEmpty) {
      throw AirportValidationException('Airport type cannot be empty');
    }
    final matches = DataLoader.dataset.ofType(lowerType);
    return matches.take(limit ?? matches.length).toList();
  }

  /// Finds all airports within a specific timezone.
  ///
  /// Retired spellings work too: 'Europe/Kiev' finds the 'Europe/Kyiv' airports.
  /// An unknown timezone returns an empty list.
  ///
  /// ```dart
  /// final londonAirports = AirportData.getAirportsByTimezone('Europe/London');
  /// ```
  static List<Airport> getAirportsByTimezone(String timezone) {
    final name = timezone.trim();
    if (name.isEmpty) {
      throw AirportValidationException('Timezone cannot be empty');
    }
    return DataLoader.dataset.inTimeZone(name).toList();
  }

  // =========================================================================
  // Advanced Functions
  // =========================================================================

  /// Finds airports matching multiple criteria.
  ///
  /// Every filter that is set must match; see [AirportFilter] for the fields.
  ///
  /// ```dart
  /// final airports = AirportData.findAirports(AirportFilter(
  ///   countryCode: 'GB',
  ///   type: 'large_airport',
  ///   hasScheduledService: true,
  /// ));
  /// ```
  static List<Airport> findAirports(AirportFilter filters) =>
      _matching(filters).toList();

  /// Airports matching [filters] in dataset order, scanning only the smallest
  /// index that applies.
  static Iterable<Airport> _matching(AirportFilter filters) {
    final data = DataLoader.dataset;
    final countryCode = filters.countryCode?.trim().toUpperCase();
    final continent = filters.continent?.trim().toUpperCase();
    final type = filters.type?.trim().toLowerCase();
    final cityCode = filters.cityCode?.trim().toUpperCase();
    final faaCode = filters.faaCode?.trim().toUpperCase();
    final iata = filters.iata?.trim().toUpperCase();
    final icao = filters.icao?.trim().toUpperCase();
    final time = filters.time?.trim();

    var candidates = data.airports;
    void narrow(List<Airport> indexed) {
      if (indexed.length < candidates.length) candidates = indexed;
    }

    // These indexes contain exactly the matching airports, so where one is not
    // the smallest, its condition is checked below.
    if (countryCode != null) narrow(data.inCountry(countryCode));
    if (continent != null) narrow(data.onContinent(continent));
    if (type != null) narrow(data.ofType(type));
    if (time != null) narrow(data.inTimeZone(time));
    if (iata != null && iata.isNotEmpty) narrow([?data.byIata[iata]]);
    if (icao != null && icao.isNotEmpty) narrow([?data.byIcao[icao]]);

    final timeZone = time == null ? null : currentTimeZoneName(time);
    bool hasType(String value) => type == 'airport'
        ? value.toLowerCase().contains('airport')
        : value.toLowerCase() == type;

    return candidates.where(
      (a) =>
          (countryCode == null || a.countryCode == countryCode) &&
          (continent == null || a.continent == continent) &&
          (type == null || hasType(a.type)) &&
          (timeZone == null || currentTimeZoneName(a.time) == timeZone) &&
          (iata == null || a.iata == iata) &&
          (icao == null || a.icao == icao) &&
          (cityCode == null || a.cityCode == cityCode) &&
          (faaCode == null || a.faaCode == faaCode) &&
          (filters.city == null || a.city == filters.city) &&
          (filters.airport == null || a.airport == filters.airport) &&
          (filters.hasScheduledService == null ||
              a.scheduledService == filters.hasScheduledService) &&
          (filters.minRunwayFt == null ||
              (a.runwayLength ?? 0) >= filters.minRunwayFt!) &&
          (filters.elevationFt == null ||
              a.elevationFt == filters.elevationFt) &&
          (filters.runwayLength == null ||
              a.runwayLength == filters.runwayLength) &&
          (filters.wikipedia == null || a.wikipedia == filters.wikipedia) &&
          (filters.website == null || a.website == filters.website) &&
          (filters.flightradar24Url == null ||
              a.flightradar24Url == filters.flightradar24Url) &&
          (filters.radarboxUrl == null ||
              a.radarboxUrl == filters.radarboxUrl) &&
          (filters.flightawareUrl == null ||
              a.flightawareUrl == filters.flightawareUrl),
    );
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
    final index = DataLoader.dataset.searchIndex;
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

  /// The airport's time zone. Its name stays as stored: merged zones such as
  /// America/Yellowknife are still valid names for that place.
  static tz.Location _airportLocation(String code) {
    final airport = _requireAirport(code);
    if (!_timeZonesLoaded) {
      tzdata.initializeTimeZones();
      _timeZonesLoaded = true;
    }
    try {
      return tz.getLocation(airport.time);
    } on tz.LocationNotFoundException {
      throw AirportNotFoundException(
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
      isDst: isDaylightSaving(location, local),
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
    final airport = _requireAirport(code);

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
  /// Throws an [AirportNotFoundException] if there are no airports for the given country code.
  ///
  /// ```dart
  /// final stats = AirportData.getAirportStatsByCountry('US');
  /// print(stats.total);
  /// print(stats.byType['large_airport']);
  /// ```
  static AirportCountryStats getAirportStatsByCountry(String countryCode) {
    final airports = DataLoader.dataset.inCountry(_countryCode(countryCode));

    if (airports.isEmpty) {
      throw AirportNotFoundException(
        'No airports found for country code: $countryCode',
      );
    }

    return _buildCountryStats(airports);
  }

  /// Gets comprehensive statistics about airports on a specific continent.
  ///
  /// Throws an [AirportNotFoundException] if there are no airports for the given continent code.
  ///
  /// ```dart
  /// final stats = AirportData.getAirportStatsByContinent('AS');
  /// print(stats.total);
  /// print(stats.byCountry);
  /// ```
  static AirportContinentStats getAirportStatsByContinent(
    String continentCode,
  ) {
    final airports = DataLoader.dataset.onContinent(
      _continentCode(continentCode),
    );

    if (airports.isEmpty) {
      throw AirportNotFoundException(
        'No airports found for continent code: $continentCode',
      );
    }

    return _buildContinentStats(airports);
  }

  /// Gets the largest airports on a continent by runway length or elevation.
  ///
  /// [continentCode] is a 2-letter continent code.
  /// [limit] is the maximum number of results (1-1000, default 10).
  /// [sortBy] is either 'runway' (default) or 'elevation'. Airports of equal
  /// size keep the dataset order, and those without a value come last.
  ///
  /// ```dart
  /// final top5 = AirportData.getLargestAirportsByContinent('AS', 5, 'runway');
  /// ```
  static List<Airport> getLargestAirportsByContinent(
    String continentCode, [
    int limit = 10,
    String sortBy = 'runway',
  ]) {
    final code = _continentCode(continentCode);
    if (limit < 1 || limit > 1000) {
      throw AirportValidationException(
        'Invalid limit. Must be between 1 and 1000',
      );
    }
    if (sortBy != 'runway' && sortBy != 'elevation') {
      throw AirportValidationException(
        "Invalid sortBy value. Must be 'runway' or 'elevation'",
      );
    }
    final entries = [
      for (final (i, a) in DataLoader.dataset.onContinent(code).indexed)
        (i, a, sortBy == 'elevation' ? a.elevationFt : a.runwayLength),
    ];
    entries.sort((x, y) {
      const unknown = double.negativeInfinity;
      final bySize = (y.$3 ?? unknown).compareTo(x.$3 ?? unknown);
      return bySize != 0 ? bySize : x.$1.compareTo(y.$1);
    });
    return [for (final (_, airport, _) in entries.take(limit)) airport];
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
    return codes.map(_resolveAirport).toList();
  }

  /// Calculates distances between all pairs of airports in a list.
  ///
  /// Requires 2 to 100 valid airport codes.
  ///
  /// ```dart
  /// final matrix = AirportData.calculateDistanceMatrix(['SIN', 'LHR', 'JFK']);
  /// print(matrix.distances['SIN']!['LHR']);
  /// ```
  static DistanceMatrix calculateDistanceMatrix(List<String> codes) {
    if (codes.length < 2) {
      throw AirportValidationException(
        'At least 2 airport codes are required for distance matrix',
      );
    }

    if (codes.length > 100) {
      throw AirportValidationException(
        'Too many codes for distance matrix. Maximum allowed is 100',
      );
    }

    final resolvedAirports = {
      for (final code in codes) code: _requireAirport(code),
    };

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
          final dist = haversineDistance(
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
  /// Optionally considers only airports that match [filters]. Returns the airport
  /// with its `distance` in km, or throws an [AirportNotFoundException] if no
  /// airport matches the filters.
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
    _checkCoordinates(lat, lon);
    if (filters == null) {
      final (airport, distance) = DataLoader.dataset.nearest(lat, lon)!;
      return airport.copyWithDistance(_round2(distance));
    }

    Airport? nearest;
    var minDist = double.infinity;
    for (final airport in _matching(filters)) {
      final dist = haversineDistance(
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
    if (nearest == null) {
      throw AirportNotFoundException('No airports match the given filters');
    }
    return nearest.copyWithDistance(_round2(minDist));
  }

  // =========================================================================
  // Validation & Utilities
  // =========================================================================

  /// Validates if an IATA code exists in the database.
  ///
  /// The code is case-insensitive. Returns `false` for codes that are not 3 characters
  /// or that don't exist in the database.
  ///
  /// ```dart
  /// final isValid = AirportData.validateIataCode('SIN'); // true
  /// final isInvalid = AirportData.validateIataCode('XYZ'); // false
  /// ```
  static bool validateIataCode(String code) {
    final normalized = code.trim().toUpperCase();
    if (!_threeAlphanumerics.hasMatch(normalized)) return false;

    return DataLoader.dataset.byIata.containsKey(normalized);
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
    if (!_fourAlphanumerics.hasMatch(normalized)) return false;

    return DataLoader.dataset.byIcao.containsKey(normalized);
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
      return DataLoader.dataset.airports.length;
    }
    return _matching(filters).length;
  }

  /// Checks if an airport has scheduled commercial service.
  ///
  /// Accepts either IATA or ICAO codes.
  ///
  /// ```dart
  /// final operational = AirportData.isAirportOperational('SIN'); // true
  /// ```
  static bool isAirportOperational(String code) {
    return _requireAirport(code).scheduledService;
  }

  // =========================================================================
  // LLM Tools
  // =========================================================================

  /// Runs one of the [tools.airportTools] by name, so a tool call from an LLM can
  /// be dispatched in one line.
  ///
  /// [args] is the decoded JSON object the model produced. It is checked against
  /// the tool's JSON Schema first. The result can be passed to `jsonEncode`:
  /// airports are maps with the dataset's field names, where `elevation_ft` and
  /// `runway_length` are numbers or null.
  ///
  /// Dates without a UTC offset are read as UTC.
  ///
  /// ```dart
  /// AirportData.executeTool('search', {'query': 'New York', 'limit': 3});
  /// AirportData.executeTool('getAirportByIata', {'iataCode': 'LHR'});
  /// ```
  ///
  /// Throws an [AirportValidationException] if the tool is unknown or the
  /// arguments do not match its schema, and whatever the function itself throws,
  /// such as an [AirportNotFoundException] for an unknown code.
  static Object? executeTool(
    String name, [
    Map<String, Object?> args = const {},
  ]) => tools.executeTool(name, args);

  // =========================================================================
  // Private Helpers
  // =========================================================================

  /// Resolves an airport by trying IATA first, then ICAO.
  static Airport? _resolveAirport(String code) {
    final data = DataLoader.dataset;
    final upperCode = code.trim().toUpperCase();
    return data.byIata[upperCode] ?? data.byIcao[upperCode];
  }

  /// Like [_resolveAirport], but throws when there is no such airport.
  static Airport _requireAirport(String code) =>
      _resolveAirport(code) ??
      (throw AirportNotFoundException('Airport not found for code: $code'));

  static final _twoLetters = RegExp(r'^[A-Z]{2}$');
  static final _threeLetters = RegExp(r'^[A-Z]{3}$');
  // IATA codes are letters, but the dataset has one with a digit (YR6).
  static final _threeAlphanumerics = RegExp(r'^[A-Z0-9]{3}$');
  static final _fourAlphanumerics = RegExp(r'^[A-Z0-9]{4}$');

  /// Trims and uppercases [value], and throws [message] if it is not a [format].
  static String _code(String value, RegExp format, String message) {
    final code = value.trim().toUpperCase();
    if (!format.hasMatch(code)) throw AirportValidationException(message);
    return code;
  }

  static String _countryCode(String value) => _code(
    value,
    _twoLetters,
    "Invalid country code format. Please provide a 2-letter code, e.g. 'US'",
  );

  static String _continentCode(String value) => _code(
    value,
    _twoLetters,
    "Invalid continent code format. Please provide a 2-letter code, e.g. 'AS'",
  );

  static void _checkCoordinates(double lat, double lon) {
    // Written so that NaN fails too.
    if (!(lat >= -90 && lat <= 90)) {
      throw AirportValidationException(
        'Invalid latitude. Must be between -90 and 90',
      );
    }
    if (!(lon >= -180 && lon <= 180)) {
      throw AirportValidationException(
        'Invalid longitude. Must be between -180 and 180',
      );
    }
  }

  static void _checkLimit(int? limit) {
    if (limit != null && limit < 1) {
      throw AirportValidationException(
        'Invalid limit. Must be a positive integer',
      );
    }
  }

  static double _round2(double value) => double.parse(value.toStringAsFixed(2));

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

      final runway = a.runwayLength;
      if (runway != null && runway > 0) {
        totalRunway += runway;
        runwayCount++;
      }

      final elevation = a.elevationFt;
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

      final runway = a.runwayLength;
      if (runway != null && runway > 0) {
        totalRunway += runway;
        runwayCount++;
      }

      final elevation = a.elevationFt;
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

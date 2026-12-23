import 'airport.dart';
import 'airport_data.dart';
import 'airport_search.dart';
import 'airport_stats.dart';
import 'exceptions.dart';

/// A JSON Schema tool definition for one library function, for LLM function
/// calling. Run the calls with `AirportData.executeTool`.
class AirportTool {
  /// Creates an [AirportTool].
  const AirportTool({
    required this.name,
    required this.description,
    required this.properties,
    this.required = const [],
  });

  /// The function name, which is also the name `AirportData.executeTool` takes.
  final String name;

  /// What the tool does, written for the model.
  final String description;

  /// JSON Schema of each argument.
  final Map<String, Object?> properties;

  /// Arguments that must be present.
  final List<String> required;

  /// JSON Schema of the arguments object. Anthropic calls this `input_schema`,
  /// OpenAI `parameters`.
  Map<String, Object?> get parameters => {
    'type': 'object',
    'properties': properties,
    'required': required,
    'additionalProperties': false,
  };

  /// The definition in the shape OpenAI function calling and airport-data-js use.
  Map<String, Object?> toJson() => {
    'name': name,
    'description': description,
    'parameters': parameters,
  };

  @override
  String toString() => 'AirportTool($name)';
}

/// Filters shared by findAirports, findNearestAirport and getAirportCount.
const Map<String, Object?> _filterProperties = {
  'country_code': {
    'type': 'string',
    'description': '2-letter ISO country code filter',
    'pattern': r'^[A-Za-z]{2}$',
  },
  'continent': {
    'type': 'string',
    'description': '2-letter continent code filter',
    'enum': ['AF', 'AN', 'AS', 'EU', 'NA', 'OC', 'SA'],
  },
  'type': {
    'type': 'string',
    'description': 'Airport type filter',
    'enum': [
      'large_airport',
      'medium_airport',
      'small_airport',
      'heliport',
      'seaplane_base',
      'closed',
    ],
  },
  'has_scheduled_service': {
    'type': 'boolean',
    'description': 'Filter by scheduled commercial service availability',
  },
  'min_runway_ft': {
    'type': 'number',
    'description': 'Minimum runway length in feet',
    'minimum': 0,
  },
  'time': {
    'type': 'string',
    'description': 'IANA timezone filter (e.g., "Europe/London")',
    'maxLength': 64,
  },
  'city_code': {
    'type': 'string',
    'description': '3-letter IATA city/metro code filter (e.g., "NYC")',
    'pattern': r'^[A-Za-z]{3}$',
  },
};

/// Tool definitions for the library's functions, ready for OpenAI function
/// calling, Anthropic tool use and similar. Names and schemas match
/// `airportTools` in airport-data-js.
///
/// ```dart
/// // Anthropic
/// final tools = [
///   for (final tool in airportTools)
///     {
///       'name': tool.name,
///       'description': tool.description,
///       'input_schema': tool.parameters,
///     },
/// ];
/// // OpenAI
/// final functions = [
///   for (final tool in airportTools)
///     {'type': 'function', 'function': tool.toJson()},
/// ];
/// ```
const List<AirportTool> airportTools = [
  AirportTool(
    name: 'getAirportByIata',
    description:
        'Look up an airport by its 3-letter IATA code (e.g., "LHR" for London Heathrow, "JFK" for New York JFK, "SIN" for Singapore Changi). Returns full airport details including location, timezone, and links.',
    properties: {
      'iataCode': {
        'type': 'string',
        'description':
            '3-letter uppercase IATA airport code (e.g., "LHR", "JFK", "SIN")',
        'pattern': r'^[A-Za-z]{3}$',
      },
    },
    required: ['iataCode'],
  ),
  AirportTool(
    name: 'getAirportByIcao',
    description:
        'Look up an airport by its 4-character ICAO code (e.g., "EGLL" for London Heathrow, "KJFK" for New York JFK). Returns full airport details.',
    properties: {
      'icaoCode': {
        'type': 'string',
        'description':
            '4-character uppercase ICAO airport code (e.g., "EGLL", "KJFK", "WSSS")',
        'pattern': r'^[A-Za-z0-9]{4}$',
      },
    },
    required: ['icaoCode'],
  ),
  AirportTool(
    name: 'getAirportByCountryCode',
    description:
        'Get all airports in a country by its ISO 3166-1 alpha-2 code (e.g., "US" for United States, "GB" for United Kingdom, "SG" for Singapore).',
    properties: {
      'countryCode': {
        'type': 'string',
        'description':
            '2-letter uppercase ISO country code (e.g., "US", "GB", "SG")',
      },
    },
    required: ['countryCode'],
  ),
  AirportTool(
    name: 'getAirportByContinent',
    description:
        'Get all airports on a continent. Valid codes: AF (Africa), AN (Antarctica), AS (Asia), EU (Europe), NA (North America), OC (Oceania), SA (South America).',
    properties: {
      'continentCode': {
        'type': 'string',
        'description': '2-letter continent code',
        'enum': ['AF', 'AN', 'AS', 'EU', 'NA', 'OC', 'SA'],
      },
    },
    required: ['continentCode'],
  ),
  AirportTool(
    name: 'searchByName',
    description:
        'Search for airports by name using case-insensitive partial matching. Use this when you have an airport name but not its code (e.g., "Heathrow", "Changi", "Charles de Gaulle").',
    properties: {
      'query': {
        'type': 'string',
        'description':
            'Airport name or partial name to search for (2-100 characters)',
      },
    },
    required: ['query'],
  ),
  AirportTool(
    name: 'findNearbyAirports',
    description:
        'Find all airports within a radius of a geographic point. Useful for finding airports near a city or location.',
    properties: {
      'lat': {
        'type': 'number',
        'description': 'Latitude in decimal degrees (-90 to 90)',
        'minimum': -90,
        'maximum': 90,
      },
      'lon': {
        'type': 'number',
        'description': 'Longitude in decimal degrees (-180 to 180)',
        'minimum': -180,
        'maximum': 180,
      },
      'radiusKm': {
        'type': 'number',
        'description': 'Search radius in kilometers (minimum 1)',
        'minimum': 1,
        'default': 100,
      },
      'limit': {
        'type': 'integer',
        'description':
            'Optional maximum number of results, nearest first (default: all matching airports)',
        'minimum': 1,
        'maximum': 10000,
      },
    },
    required: ['lat', 'lon'],
  ),
  AirportTool(
    name: 'getAirportsByType',
    description:
        'Filter airports by classification type. Types: "large_airport", "medium_airport", "small_airport", "heliport", "seaplane_base", "closed". Pass "airport" to get all airport types.',
    properties: {
      'type': {
        'type': 'string',
        'description': 'Airport type classification',
        'enum': [
          'large_airport',
          'medium_airport',
          'small_airport',
          'heliport',
          'seaplane_base',
          'closed',
          'airport',
        ],
      },
      'limit': {
        'type': 'integer',
        'description':
            'Optional maximum number of results (default: all matching airports)',
        'minimum': 1,
        'maximum': 100000,
      },
    },
    required: ['type'],
  ),
  AirportTool(
    name: 'getAutocompleteSuggestions',
    description:
        'Get autocomplete suggestions for airports based on partial input. Matches IATA/ICAO codes, city names, metro codes, and airport names, with major airports first. Returns up to 10 results.',
    properties: {
      'query': {
        'type': 'string',
        'description': 'Partial search query (2-100 characters)',
      },
    },
    required: ['query'],
  ),
  AirportTool(
    name: 'calculateDistance',
    description:
        'Calculate the great-circle (Haversine) distance in kilometers between two airports. Accepts either IATA or ICAO codes.',
    properties: {
      'code1': {
        'type': 'string',
        'description': 'IATA or ICAO code of the first airport',
      },
      'code2': {
        'type': 'string',
        'description': 'IATA or ICAO code of the second airport',
      },
    },
    required: ['code1', 'code2'],
  ),
  AirportTool(
    name: 'getAirportLinks',
    description:
        'Get external links for an airport including Wikipedia, official website, FlightRadar24, RadarBox, and FlightAware URLs.',
    properties: {
      'code': {
        'type': 'string',
        'description': 'IATA or ICAO code of the airport',
      },
    },
    required: ['code'],
  ),
  AirportTool(
    name: 'getAirportsByTimezone',
    description:
        'Get all airports in a specific IANA timezone (e.g., "Europe/London", "Asia/Singapore", "America/New_York").',
    properties: {
      'timezone': {
        'type': 'string',
        'description': 'IANA timezone identifier (e.g., "Europe/London")',
      },
    },
    required: ['timezone'],
  ),
  AirportTool(
    name: 'findAirports',
    description:
        'Advanced multi-criteria airport search. Combine filters with AND logic. Supports country, continent, type, timezone, scheduled service, and minimum runway length filters.',
    properties: {..._filterProperties},
  ),
  AirportTool(
    name: 'getAirportStatsByCountry',
    description:
        'Get aggregated airport statistics for a country: total count, breakdown by type, scheduled service count, average runway length, average elevation, and timezones.',
    properties: {
      'countryCode': {
        'type': 'string',
        'description': '2-letter uppercase ISO country code',
      },
    },
    required: ['countryCode'],
  ),
  AirportTool(
    name: 'getAirportStatsByContinent',
    description:
        'Get aggregated airport statistics for a continent: total count, breakdown by type and country, scheduled service count, average runway length, and average elevation.',
    properties: {
      'continentCode': {
        'type': 'string',
        'description': '2-letter continent code',
        'enum': ['AF', 'AN', 'AS', 'EU', 'NA', 'OC', 'SA'],
      },
    },
    required: ['continentCode'],
  ),
  AirportTool(
    name: 'getLargestAirportsByContinent',
    description:
        'Get the top airports on a continent ranked by runway length or elevation.',
    properties: {
      'continentCode': {
        'type': 'string',
        'description': '2-letter continent code',
        'enum': ['AF', 'AN', 'AS', 'EU', 'NA', 'OC', 'SA'],
      },
      'limit': {
        'type': 'integer',
        'description': 'Number of results to return (1-1000)',
        'minimum': 1,
        'maximum': 1000,
        'default': 10,
      },
      'sortBy': {
        'type': 'string',
        'description': 'Ranking criteria',
        'enum': ['runway', 'elevation'],
      },
    },
    required: ['continentCode'],
  ),
  AirportTool(
    name: 'getMultipleAirports',
    description:
        'Fetch multiple airports in a single call by their IATA or ICAO codes. Returns null for unresolved codes. Maximum 500 codes.',
    properties: {
      'codes': {
        'type': 'array',
        'description': 'Array of 2-500 IATA or ICAO codes',
        'items': {'type': 'string', 'pattern': r'^[A-Za-z0-9]{3,4}$'},
        'minItems': 1,
        'maxItems': 500,
      },
    },
    required: ['codes'],
  ),
  AirportTool(
    name: 'calculateDistanceMatrix',
    description:
        'Calculate distances between all pairs of airports. Returns a symmetric distance matrix. Maximum 100 codes.',
    properties: {
      'codes': {
        'type': 'array',
        'description': 'Array of 2-100 IATA or ICAO codes',
        'items': {'type': 'string', 'pattern': r'^[A-Za-z0-9]{3,4}$'},
        'minItems': 2,
        'maxItems': 100,
      },
    },
    required: ['codes'],
  ),
  AirportTool(
    name: 'findNearestAirport',
    description:
        'Find the single closest airport to a geographic point, optionally filtered by type, country, or other criteria.',
    properties: {
      'lat': {
        'type': 'number',
        'description': 'Latitude in decimal degrees (-90 to 90)',
        'minimum': -90,
        'maximum': 90,
      },
      'lon': {
        'type': 'number',
        'description': 'Longitude in decimal degrees (-180 to 180)',
        'minimum': -180,
        'maximum': 180,
      },
      ..._filterProperties,
    },
    required: ['lat', 'lon'],
  ),
  AirportTool(
    name: 'validateIataCode',
    description:
        'Check whether a 3-letter IATA code exists in the airport database. Returns true/false.',
    properties: {
      'code': {
        'type': 'string',
        'description': '3-letter IATA code to validate',
        'pattern': r'^[A-Za-z]{3}$',
      },
    },
    required: ['code'],
  ),
  AirportTool(
    name: 'validateIcaoCode',
    description:
        'Check whether a 4-character ICAO code exists in the airport database. Returns true/false.',
    properties: {
      'code': {
        'type': 'string',
        'description': '4-character ICAO code to validate',
        'pattern': r'^[A-Za-z0-9]{4}$',
      },
    },
    required: ['code'],
  ),
  AirportTool(
    name: 'getAirportCount',
    description:
        'Get the count of airports matching optional filters. Call with no filters for the total number of airports in the database.',
    properties: {..._filterProperties},
  ),
  AirportTool(
    name: 'isAirportOperational',
    description:
        'Check whether an airport has scheduled commercial service (is operational). Accepts IATA or ICAO code.',
    properties: {
      'code': {
        'type': 'string',
        'description': 'IATA or ICAO code of the airport',
      },
    },
    required: ['code'],
  ),
  AirportTool(
    name: 'search',
    description:
        'Ranked airport search across codes, cities, and names. Best general-purpose lookup when the user gives a city ("New York", "London"), a metro code ("NYC", "LON"), an airport name ("Heathrow"), or a code. Accent-insensitive and typo-tolerant; major airports with scheduled service rank first. Optional limit, scheduledOnly, types, country_code and fuzzy.',
    properties: {
      'query': {
        'type': 'string',
        'description':
            'Search text, 2-100 characters (e.g., "new york", "LON", "heathrow", "Zürich")',
        'minLength': 2,
        'maxLength': 100,
      },
      'limit': {
        'type': 'integer',
        'description': 'Maximum number of results (1-100, default 10)',
        'minimum': 1,
        'maximum': 100,
      },
      'scheduledOnly': {
        'type': 'boolean',
        'description': 'Only return airports with scheduled commercial service',
      },
      'country_code': {
        'type': 'string',
        'description': 'Optional 2-letter ISO country code filter (e.g., "US")',
        'pattern': r'^[A-Za-z]{2}$',
      },
      'types': {
        'type': 'array',
        'description':
            'Optional airport types to restrict to (e.g., ["large_airport", "medium_airport"])',
        'items': {
          'type': 'string',
          'enum': [
            'large_airport',
            'medium_airport',
            'small_airport',
            'heliport',
            'seaplane_base',
            'closed',
          ],
        },
        'minItems': 1,
        'maxItems': 6,
      },
      'fuzzy': {
        'type': 'boolean',
        'description': 'Allow typo-tolerant matching (default true)',
      },
    },
    required: ['query'],
  ),
  AirportTool(
    name: 'getAirportsByCity',
    description:
        'Find airports serving a city by name (case- and accent-insensitive), major airports first. Some airports list their own municipality (e.g., EWR is "Newark"); use getAirportsByCityCode for whole metro areas.',
    properties: {
      'city': {
        'type': 'string',
        'description': 'City name (e.g., "London", "São Paulo", "Tokyo")',
        'minLength': 1,
        'maxLength': 100,
      },
    },
    required: ['city'],
  ),
  AirportTool(
    name: 'getAirportsByCityCode',
    description:
        'Find all airports in an IATA city/metropolitan area code (e.g., "NYC" for JFK, LGA, EWR; "LON" for LHR, LGW, STN, LTN, LCY; "TYO" for HND, NRT).',
    properties: {
      'cityCode': {
        'type': 'string',
        'description':
            '3-letter uppercase IATA city code (e.g., "NYC", "LON", "PAR")',
      },
    },
    required: ['cityCode'],
  ),
  AirportTool(
    name: 'getUtcOffset',
    description:
        'Get the real UTC offset in hours at an airport for a given moment, accounting for daylight saving time (e.g., JFK is -4 in July and -5 in December). Prefer this over the static utc field.',
    properties: {
      'code': {
        'type': 'string',
        'description': 'IATA or ICAO code of the airport',
      },
      'date': {
        'type': 'string',
        'description': 'Optional ISO 8601 date-time (default: now)',
      },
    },
    required: ['code'],
  ),
  AirportTool(
    name: 'getLocalTime',
    description:
        'Get the current (or a given) local date and time at an airport, with UTC offset and whether daylight saving time is in effect.',
    properties: {
      'code': {
        'type': 'string',
        'description': 'IATA or ICAO code of the airport',
      },
      'date': {
        'type': 'string',
        'description': 'Optional ISO 8601 date-time to convert (default: now)',
      },
    },
    required: ['code'],
  ),
  AirportTool(
    name: 'formatAirportTime',
    description:
        'Format a moment as human-readable English text in the airport\'s local time zone (e.g., "Nov 10, 2026, 9:00 AM").',
    properties: {
      'code': {
        'type': 'string',
        'description': 'IATA or ICAO code of the airport',
      },
      'date': {
        'type': 'string',
        'description': 'Optional ISO 8601 date-time to format (default: now)',
      },
    },
    required: ['code'],
  ),
];

typedef _Args = Map<String, Object?>;

final Map<String, Object? Function(_Args)> _handlers = {
  'getAirportByIata': (a) =>
      _airports(AirportData.getAirportByIata(a['iataCode'] as String)),
  'getAirportByIcao': (a) =>
      _airports(AirportData.getAirportByIcao(a['icaoCode'] as String)),
  'getAirportByCountryCode': (a) => _airports(
    AirportData.getAirportByCountryCode(a['countryCode'] as String),
  ),
  'getAirportByContinent': (a) => _airports(
    AirportData.getAirportByContinent(a['continentCode'] as String),
  ),
  'searchByName': (a) =>
      _airports(AirportData.searchByName(a['query'] as String)),
  'findNearbyAirports': (a) => _airports(
    AirportData.findNearbyAirports(
      _double(a['lat'])!,
      _double(a['lon'])!,
      _double(a['radiusKm']) ?? 100,
      limit: _int(a['limit']),
    ),
  ),
  'getAirportsByType': (a) => _airports(
    AirportData.getAirportsByType(a['type'] as String, limit: _int(a['limit'])),
  ),
  'getAutocompleteSuggestions': (a) =>
      _airports(AirportData.getAutocompleteSuggestions(a['query'] as String)),
  'calculateDistance': (a) =>
      AirportData.calculateDistance(a['code1'] as String, a['code2'] as String),
  'getAirportLinks': (a) =>
      AirportData.getAirportLinks(a['code'] as String).toJson(),
  'getAirportsByTimezone': (a) =>
      _airports(AirportData.getAirportsByTimezone(a['timezone'] as String)),
  'findAirports': (a) =>
      _airports(AirportData.findAirports(_filter(a) ?? const AirportFilter())),
  'getAirportStatsByCountry': (a) =>
      AirportData.getAirportStatsByCountry(a['countryCode'] as String).toJson(),
  'getAirportStatsByContinent': (a) => AirportData.getAirportStatsByContinent(
    a['continentCode'] as String,
  ).toJson(),
  'getLargestAirportsByContinent': (a) => _airports(
    AirportData.getLargestAirportsByContinent(
      a['continentCode'] as String,
      _int(a['limit']) ?? 10,
      a['sortBy'] as String? ?? 'runway',
    ),
  ),
  'getMultipleAirports': (a) => [
    for (final airport in AirportData.getMultipleAirports(_strings(a['codes'])))
      airport == null ? null : _airport(airport),
  ],
  'calculateDistanceMatrix': (a) =>
      AirportData.calculateDistanceMatrix(_strings(a['codes'])).toJson(),
  'findNearestAirport': (a) => _airport(
    AirportData.findNearestAirport(
      _double(a['lat'])!,
      _double(a['lon'])!,
      _filter(a),
    ),
  ),
  'validateIataCode': (a) => AirportData.validateIataCode(a['code'] as String),
  'validateIcaoCode': (a) => AirportData.validateIcaoCode(a['code'] as String),
  'getAirportCount': (a) => AirportData.getAirportCount(_filter(a)),
  'isAirportOperational': (a) =>
      AirportData.isAirportOperational(a['code'] as String),
  'search': (a) => [
    for (final result in AirportData.search(
      a['query'] as String,
      limit: _int(a['limit']) ?? 10,
      scheduledOnly: a['scheduledOnly'] as bool? ?? false,
      types: a['types'] == null ? null : _strings(a['types']),
      countryCode: a['country_code'] as String?,
      fuzzy: a['fuzzy'] as bool? ?? true,
    ))
      _result(result),
  ],
  'getAirportsByCity': (a) =>
      _airports(AirportData.getAirportsByCity(a['city'] as String)),
  'getAirportsByCityCode': (a) =>
      _airports(AirportData.getAirportsByCityCode(a['cityCode'] as String)),
  'getUtcOffset': (a) =>
      AirportData.getUtcOffset(a['code'] as String, _date(a['date'])),
  'getLocalTime': (a) =>
      AirportData.getLocalTime(a['code'] as String, _date(a['date'])).toJson(),
  'formatAirportTime': (a) => AirportData.formatAirportTime(
    a['code'] as String,
    date: _date(a['date']),
  ),
};

final Map<String, AirportTool> _toolsByName = {
  for (final tool in airportTools) tool.name: tool,
};

/// Implements `AirportData.executeTool`.
Object? executeTool(String name, Map<String, Object?> args) {
  final tool = _toolsByName[name];
  if (tool == null) {
    final shown = name.length > 64 ? name.substring(0, 64) : name;
    throw AirportValidationException(
      'Unknown tool: $shown. Available tools: ${_toolsByName.keys.join(', ')}',
    );
  }
  final (problems, checked) = _check(tool, args);
  if (problems.isNotEmpty) {
    throw AirportValidationException(
      'Invalid arguments for $name: ${problems.join('; ')}',
    );
  }
  return _handlers[name]!(checked);
}

// ---------------------------------------------------------------------------
// Argument checks
// ---------------------------------------------------------------------------

/// Longest string accepted for any argument, whatever its schema says.
const _maxStringLength = 1000;

/// Checks [args] against the schema of [tool]. Returns the problems, and the
/// arguments as they were checked (trimmed and case-normalized codes), so a value
/// that passes cannot fail later.
///
/// Covers the keywords the schemas use: type, required, additionalProperties,
/// enum, minimum, maximum, minLength, maxLength, pattern, items, minItems and
/// maxItems.
(List<String>, _Args) _check(AirportTool tool, _Args args) {
  final problems = [
    for (final key in tool.required)
      if (!args.containsKey(key)) '$key is required',
  ];
  final checked = <String, Object?>{};
  for (final MapEntry(:key, :value) in args.entries) {
    final schema = tool.properties[key] as Map<String, Object?>?;
    if (schema == null) {
      problems.add('$key is not a known argument');
      continue;
    }
    try {
      checked[key] = _checkValue(key, key, value, schema);
    } on FormatException catch (e) {
      problems.add(e.message);
    }
  }
  return (problems, checked);
}

/// Returns [value] in normalized form, or throws a [FormatException].
Object? _checkValue(
  String name,
  String path,
  Object? value,
  Map<String, Object?> schema,
) {
  Never fail(String problem) => throw FormatException('$path $problem');

  switch (schema['type']) {
    case 'string':
      if (value is! String) fail('must be a string, got ${_describe(value)}');
      if (value.length > _maxStringLength) {
        fail('is longer than $_maxStringLength characters');
      }
      final minLength = schema['minLength'] as int?;
      if (minLength != null && value.length < minLength) {
        fail('must have at least $minLength characters');
      }
      final maxLength = schema['maxLength'] as int?;
      if (maxLength != null && value.length > maxLength) {
        fail('must have at most $maxLength characters');
      }
      final pattern = schema['pattern'] as String?;
      final allowed = schema['enum'] as List<Object?>?;
      if (pattern == null && allowed == null) return value;
      final normalized = switch (name) {
        'continent' || 'continentCode' => value.trim().toUpperCase(),
        'type' || 'types' => value.trim().toLowerCase(),
        _ => value.trim(),
      };
      if (pattern != null && !RegExp(pattern).hasMatch(normalized)) {
        fail('does not match $pattern');
      }
      if (allowed != null && !allowed.contains(normalized)) {
        fail('must be one of ${allowed.join(', ')}');
      }
      return normalized;
    case 'number' || 'integer':
      if (value is! num || !value.isFinite) {
        fail('must be a finite number, got ${_describe(value)}');
      }
      if (schema['type'] == 'integer' && value != value.truncate()) {
        fail('must be an integer');
      }
      final minimum = schema['minimum'] as num?;
      if (minimum != null && value < minimum) fail('must be >= $minimum');
      final maximum = schema['maximum'] as num?;
      if (maximum != null && value > maximum) fail('must be <= $maximum');
      return value;
    case 'boolean':
      if (value is! bool) fail('must be a boolean, got ${_describe(value)}');
      return value;
    case 'array':
      if (value is! List) fail('must be an array, got ${_describe(value)}');
      final minItems = schema['minItems'] as int?;
      if (minItems != null && value.length < minItems) {
        fail('must have at least $minItems item(s)');
      }
      final maxItems = schema['maxItems'] as int?;
      if (maxItems != null && value.length > maxItems) {
        fail('must have at most $maxItems item(s)');
      }
      final items = schema['items'] as Map<String, Object?>;
      return [
        for (final (i, item) in value.indexed)
          _checkValue(name, '$path[$i]', item, items),
      ];
    case final type:
      throw StateError('Unsupported schema type $type for $path');
  }
}

String _describe(Object? value) => switch (value) {
  null => 'null',
  String() => 'string',
  bool() => 'boolean',
  num() => 'number',
  List() => 'array',
  _ => 'object',
};

// ---------------------------------------------------------------------------
// Conversions between JSON and the library's types
// ---------------------------------------------------------------------------

double? _double(Object? value) => (value as num?)?.toDouble();

int? _int(Object? value) => (value as num?)?.toInt();

List<String> _strings(Object? value) => (value as List).cast<String>();

/// The filters in [a], or null without any, which the library answers faster.
AirportFilter? _filter(_Args a) {
  if (!_filterProperties.keys.any(a.containsKey)) return null;
  return AirportFilter(
    countryCode: a['country_code'] as String?,
    continent: a['continent'] as String?,
    type: a['type'] as String?,
    hasScheduledService: a['has_scheduled_service'] as bool?,
    // Lengths are whole feet, so "at least 99.5" is "at least 100".
    minRunwayFt: (a['min_runway_ft'] as num?)?.ceil(),
    time: a['time'] as String?,
    cityCode: a['city_code'] as String?,
  );
}

final _isoDate = RegExp(
  r'^(\d{4})-(\d{2})-(\d{2})'
  r'(?:[T ](\d{2}):(\d{2})(?::(\d{2})(?:\.\d+)?)?(Z|[+-](\d{2}):?(\d{2}))?)?$',
);

/// Parses an ISO 8601 date or date-time; without an offset it is UTC, so the
/// result does not depend on the machine's time zone.
DateTime? _date(Object? value) {
  if (value == null) return null;
  final text = (value as String).trim().toUpperCase();
  final match = _isoDate.firstMatch(text);
  int part(int group) => int.parse(match!.group(group) ?? '0');
  // DateTime.parse accepts overflowing parts ("2026-02-31" is 3 March).
  if (match == null ||
      part(2) < 1 ||
      part(2) > 12 ||
      part(3) < 1 ||
      part(3) > DateTime.utc(part(1), part(2) + 1, 0).day ||
      part(4) > 23 ||
      part(5) > 59 ||
      part(6) > 59 ||
      part(8) > 23 ||
      part(9) > 59) {
    throw AirportValidationException(
      'Invalid date. Provide an ISO 8601 string, e.g. "2026-07-01T09:00:00Z"',
    );
  }
  if (match.group(4) == null) return DateTime.parse('${text}T00:00:00Z');
  return DateTime.parse(match.group(7) == null ? '${text}Z' : text);
}

/// An airport as airport-data-js returns it: missing numbers are null.
Map<String, Object?> _airport(Airport airport) => {
  ...airport.toJson(),
  'elevation_ft': airport.elevationFeet,
  'runway_length': airport.runwayLengthFeet,
};

List<Object?> _airports(List<Airport> airports) => [
  for (final airport in airports) _airport(airport),
];

Map<String, Object?> _result(AirportSearchResult result) => {
  ...result.toJson(),
  'airport': _airport(result.airport),
};

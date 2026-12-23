# Airport Data Dart

A comprehensive Dart library for retrieving airport information by IATA codes, ICAO codes, and various other criteria. This library provides easy access to a large dataset of airports worldwide with detailed information including coordinates, timezone, type, and external links.

## Installation

Add this to your `pubspec.yaml`:

```yaml
dependencies:
  airport_data: ^1.1.0
```

Then run:

```bash
dart pub get
```

## Platform Support

| Platform | Supported |
|---|---|
| Flutter Android | Yes |
| Flutter iOS | Yes |
| Flutter macOS | Yes |
| Flutter Windows | Yes |
| Flutter Linux | Yes |
| Flutter Web | Yes |
| Dart CLI / Server | Yes |

On `dart:io` platforms (mobile, desktop, CLI), gzip decompression uses the native codec for maximum performance. On web, a pure-Dart fallback from `package:archive` is used automatically — no configuration needed.

## Loading the Data

The first call parses the dataset, which takes around 100 ms on a desktop and longer on a phone. In a Flutter app, load
it in a background isolate at startup so that the UI does not freeze:

```dart
await AirportData.init();
AirportData.isLoaded; // true
```

This is optional: every function also works without it. The web has no isolates, so `init()` still uses the main thread
there.

### Smaller builds

The lite dataset has only the airports with an IATA code (about 10,200) and leaves out the website, Wikipedia and flight
tracker links. It makes a compiled app about 1 MB smaller and loads faster. The API is the same. Choose it at compile
time, and the full dataset is left out of the app:

```bash
flutter build apk --dart-define=airport_data.lite=true
dart compile exe --define=airport_data.lite=true bin/main.dart
```

`AirportData.isLite` tells which dataset a build has.

## Features

- Comprehensive airport database with worldwide coverage
- Works on all Flutter platforms including web
- Search by IATA codes, ICAO codes, country, continent, and more
- Ranked, typo-tolerant search across codes, cities and names (`search`)
- City and metro-area lookups (`getAirportsByCity`, `getAirportsByCityCode`)
- DST-aware local time helpers (`getUtcOffset`, `getLocalTime`, `formatAirportTime`)
- Case- and whitespace-insensitive codes (`'lhr'`, `' LHR '` and `'LHR'` are equivalent)
- Geographic proximity search with customizable radius
- External links to Wikipedia, airport websites, and flight tracking services
- Distance calculation between airports
- Filter by airport type (large_airport, medium_airport, small_airport, heliport, seaplane_base)
- Timezone-based airport lookup
- Autocomplete suggestions for search interfaces
- Advanced multi-criteria filtering
- Statistical analysis by country and continent
- Bulk operations for multiple airports
- Code validation utilities
- Tool definitions for LLM function calling (`airportTools`, `AirportData.executeTool`)
- Airport ranking by runway length and elevation

## Airport Data Structure

Each `Airport` object contains the following fields:

```dart
Airport(
  iata: 'SIN',                    // 3-letter IATA code
  icao: 'WSSS',                   // 4-letter ICAO code
  time: 'Asia/Singapore',         // Timezone identifier
  utc: 8,                         // Deprecated: July snapshot, ignores DST. Use getUtcOffset
  countryCode: 'SG',              // 2-letter country code
  continent: 'AS',                // 2-letter continent code (AS, EU, NA, SA, AF, OC, AN)
  airport: 'Singapore Changi Airport',  // Airport name
  city: 'Singapore',              // City or municipality served ('' when unknown)
  cityCode: 'SIN',                // IATA city/metro code, e.g. 'NYC', 'LON' ('' when unknown)
  faaCode: '',                    // FAA identifier for US airports without a 4-letter ICAO code (e.g. '80F')
  latitude: 1.35019,              // Latitude coordinate
  longitude: 103.994003,          // Longitude coordinate
  elevationFt: '22',              // Elevation in feet as text; elevationFeet is the number (or null)
  type: 'large_airport',          // Airport type
  scheduledService: true,         // Has scheduled commercial service
  wikipedia: 'https://en.wikipedia.org/wiki/Singapore_Changi_Airport',
  website: 'https://www.changiairport.com',
  runwayLength: '13200',          // Longest runway in feet as text; runwayLengthFeet is the number (or null)
  flightradar24Url: 'https://www.flightradar24.com/airport/SIN',
  radarboxUrl: 'https://www.radarbox.com/airport/WSSS',
  flightawareUrl: 'https://www.flightaware.com/live/airport/WSSS',
)
```

## Basic Usage

```dart
import 'package:airport_data/airport_data.dart';

// Get airport by IATA code
final airports = AirportData.getAirportByIata('SIN');
print(airports.first.airport); // "Singapore Changi Airport"

// Get airport by ICAO code
final airports = AirportData.getAirportByIcao('WSSS');
print(airports.first.countryCode); // "SG"

// Search airports by name
final airports = AirportData.searchByName('Singapore');
print(airports.length); // Multiple airports matching "Singapore"

// Find nearby airports (within 50km of coordinates)
final nearby = AirportData.findNearbyAirports(1.35019, 103.994003, 50);
print(nearby); // Airports near Singapore Changi
```

## API Reference

### Core Search Functions

#### `AirportData.getAirportByIata(String iataCode)`
Finds airports by their 3-letter IATA code.

```dart
final airports = AirportData.getAirportByIata('LHR');
// Returns list of airports with IATA code 'LHR'
```

#### `AirportData.getAirportByIcao(String icaoCode)`
Finds airports by their 4-character ICAO code.

```dart
final airports = AirportData.getAirportByIcao('EGLL');
// Returns list of airports with ICAO code 'EGLL'
```

#### `AirportData.searchByName(String query)`
Searches for airports by name (case- and accent-insensitive, at least 2 Latin letters or digits).

```dart
final airports = AirportData.searchByName('Heathrow');
// Returns airports with 'Heathrow' in their name
final zurich = AirportData.searchByName('Zurich'); // matches "Zürich"
```

#### `AirportData.search(String query, {limit, scheduledOnly, types, countryCode, fuzzy})`
Unified, ranked search: exact IATA > ICAO > IATA city/metro code > exact city > city prefix >
name prefix > substring > typo-tolerant match, with major scheduled-service airports first.
Case- and accent-insensitive. An exact city match pulls in the rest of the metro area, and common
former names are recognized (Bombay, Peking, Saigon, Kiev, Roma, München, ...).

```dart
final results = AirportData.search('New York'); // JFK, EWR, LGA, ...
print('${results[0].airport.iata} ${results[0].matchType} ${results[0].score}');

AirportData.search('LON');       // LHR, LGW, STN, LTN, LCY, SEN
AirportData.search('frankfrut'); // typo-tolerant: FRA first
AirportData.search(
  'paris',
  limit: 3,                      // 1-100, default 10
  scheduledOnly: true,
  types: ['large_airport'],
  countryCode: 'FR',
  fuzzy: true,
);
```

#### `AirportData.getAirportsByCity(String city)`
Airports serving a city (case- and accent-insensitive exact match, major airports first).

```dart
AirportData.getAirportsByCity('sao paulo'); // GRU, CGH, ...
AirportData.getAirportsByCity('Bombay');    // BOM
```

#### `AirportData.getAirportsByCityCode(String cityCode)`
All airports sharing an IATA city/metro code.

```dart
AirportData.getAirportsByCityCode('NYC'); // JFK, EWR, LGA, ...
```

### Geographic Functions

#### `AirportData.findNearbyAirports(double lat, double lon, double radiusKm, {int? limit})`
Finds airports within a specified radius of given coordinates, nearest first, each with its `distance`.

```dart
final nearby = AirportData.findNearbyAirports(51.5074, -0.1278, 100);
// Returns airports within 100km of London coordinates
final closest3 = AirportData.findNearbyAirports(51.5074, -0.1278, 100, limit: 3);
```

#### `AirportData.calculateDistance(String code1, String code2)`
Calculates the great-circle distance between two airports using IATA or ICAO codes.

```dart
final distance = AirportData.calculateDistance('LHR', 'JFK');
// Returns distance in kilometers (approximately 5541)
```

### Filtering Functions

#### `AirportData.getAirportByCountryCode(String countryCode)`
Finds all airports in a specific country.

```dart
final usAirports = AirportData.getAirportByCountryCode('US');
```

#### `AirportData.getAirportByContinent(String continentCode)`
Finds all airports on a specific continent.

```dart
final asianAirports = AirportData.getAirportByContinent('AS');
// Continent codes: AS, EU, NA, SA, AF, OC, AN
```

#### `AirportData.getAirportsByType(String type, {int? limit})`
Finds airports by their type.

```dart
final largeAirports = AirportData.getAirportsByType('large_airport');
// Available types: large_airport, medium_airport, small_airport, heliport, seaplane_base

// Convenience search for all airports
final allAirports = AirportData.getAirportsByType('airport');
// Returns large_airport, medium_airport, and small_airport

// At most 5 results
final firstFive = AirportData.getAirportsByType('large_airport', limit: 5);
```

#### `AirportData.getAirportsByTimezone(String timezone)`
Finds all airports within a specific timezone.

```dart
final londonAirports = AirportData.getAirportsByTimezone('Europe/London');
AirportData.getAirportsByTimezone('Europe/Kiev'); // Same as 'Europe/Kyiv'
```

### Advanced Functions

#### `AirportData.findAirports(AirportFilter filters)`
Finds airports matching multiple criteria. `AirportFilter` also accepts `iata`, `icao`, `time`, `airport`, `elevationFt`,
`runwayLength` and the URL fields; `findNearestAirport` and `getAirportCount` take the same filters.

```dart
// Find large airports in Great Britain with scheduled service
final airports = AirportData.findAirports(const AirportFilter(
  countryCode: 'GB',
  type: 'large_airport',
  hasScheduledService: true,
));

// Find airports with minimum runway length
final longRunwayAirports = AirportData.findAirports(const AirportFilter(
  minRunwayFt: 10000,
));

// City, metro code and FAA identifier filters
final nyc = AirportData.findAirports(const AirportFilter(cityCode: 'NYC'));
```

#### `AirportData.getAutocompleteSuggestions(String query)`
Provides up to 10 autocomplete suggestions, ranked like `search` (codes, partial ICAO codes,
cities, metro codes and names; major airports first). Queries shorter than 2 characters return `[]`.

```dart
final suggestions = AirportData.getAutocompleteSuggestions('Lon');
// LHR, LGW, STN, LTN, LCY, ...
```

### Time Zone & Local Time

These use the airport's IANA time zone (via `package:timezone`), so they follow daylight saving time.
The date defaults to now.

```dart
final july = DateTime.utc(2026, 7, 1, 12);

AirportData.getUtcOffset('JFK', july); // -4.0 (EDT); -5.0 in December

final local = AirportData.getLocalTime('LHR', july);
// local.iso == '2026-07-01T13:00:00+01:00', local.isDst == true
// local.local is a TZDateTime in the airport's zone

AirportData.formatAirportTime('NRT', date: july); // 'Jul 1, 2026, 9:00 PM'
// Any formatter, e.g. intl's DateFormat:
AirportData.formatAirportTime('CDG', formatter: DateFormat.Hm('fr').format);
```

#### `AirportData.getAirportLinks(String code)`
Gets external links for an airport using IATA or ICAO code.

```dart
final links = AirportData.getAirportLinks('SIN');
// Returns AirportLinks with:
//   website, wikipedia, flightradar24, radarbox, flightaware
```

### Statistical & Analytical Functions

#### `AirportData.getAirportStatsByCountry(String countryCode)`
Gets comprehensive statistics about airports in a specific country.

```dart
final stats = AirportData.getAirportStatsByCountry('US');
print(stats.total);                  // Total airport count
print(stats.byType['large_airport']); // Count of large airports
print(stats.averageRunwayLength);     // Average runway length in feet
print(stats.timezones);               // List of timezones
```

#### `AirportData.getAirportStatsByContinent(String continentCode)`
Gets comprehensive statistics about airports on a specific continent.

```dart
final stats = AirportData.getAirportStatsByContinent('AS');
print(stats.total);
print(stats.byCountry); // Breakdown by country code
```

#### `AirportData.getLargestAirportsByContinent(String continentCode, [int limit, String sortBy])`
Gets the largest airports on a continent by runway length or elevation.

```dart
// Get top 5 airports in Asia by runway length
final airports = AirportData.getLargestAirportsByContinent('AS', 5, 'runway');

// Get top 10 airports in South America by elevation
final highAltitude = AirportData.getLargestAirportsByContinent('SA', 10, 'elevation');
```

### Bulk Operations

#### `AirportData.getMultipleAirports(List<String> codes)`
Fetches multiple airports by their IATA or ICAO codes in one call.

```dart
final airports = AirportData.getMultipleAirports(['SIN', 'LHR', 'JFK', 'WSSS']);
// Returns list of Airport? (null for codes not found)
```

#### `AirportData.calculateDistanceMatrix(List<String> codes)`
Calculates distances between all pairs of airports in a list (2 to 100 codes).

```dart
final matrix = AirportData.calculateDistanceMatrix(['SIN', 'LHR', 'JFK']);
print(matrix.distances['SIN']!['LHR']); // Distance in km
print(matrix.distances['LHR']!['JFK']); // Distance in km
```

#### `AirportData.findNearestAirport(double lat, double lon, [AirportFilter? filters])`
Finds the single nearest airport to given coordinates, optionally with filters.

```dart
// Find nearest airport to coordinates
final nearest = AirportData.findNearestAirport(1.35019, 103.994003);
print(nearest.airport);   // Airport name
print(nearest.distance);  // Distance in km

// Find nearest large airport with scheduled service
final nearestHub = AirportData.findNearestAirport(1.35019, 103.994003, const AirportFilter(
  type: 'large_airport',
  hasScheduledService: true,
));
```

### Validation & Utilities

#### `AirportData.validateIataCode(String code)`
Validates if an IATA code exists in the database.

```dart
AirportData.validateIataCode('SIN');  // true
AirportData.validateIataCode('XYZ');  // false
AirportData.validateIataCode('ABCD'); // false (wrong format)
```

#### `AirportData.validateIcaoCode(String code)`
Validates if an ICAO code exists in the database.

```dart
AirportData.validateIcaoCode('WSSS'); // true
AirportData.validateIcaoCode('XXXX'); // false
```

#### `AirportData.getAirportCount([AirportFilter? filters])`
Gets the count of airports matching the given filters.

```dart
final total = AirportData.getAirportCount();
final usLargeCount = AirportData.getAirportCount(const AirportFilter(
  countryCode: 'US',
  type: 'large_airport',
));
```

#### `AirportData.isAirportOperational(String code)`
Checks if an airport has scheduled commercial service.

```dart
AirportData.isAirportOperational('SIN'); // true
```

## LLM Tools

`airportTools` describes the library's functions as JSON Schema, with the same names and schemas as
[airport-data-js](https://github.com/aashishvanand/airport-data-js). `AirportData.executeTool` checks the arguments a
model produced against the schema, runs the function and returns a value you can pass to `jsonEncode`.

```dart
// Anthropic tool use
final tools = [
  for (final tool in airportTools)
    {'name': tool.name, 'description': tool.description, 'input_schema': tool.parameters},
];
// OpenAI function calling
final functions = [
  for (final tool in airportTools) {'type': 'function', 'function': tool.toJson()},
];

final result = AirportData.executeTool('search', {'query': 'New York', 'limit': 3});
```

Unknown tool names and arguments that do not match the schema throw an `AirportValidationException`, whose message you
can send back to the model.

## Error Handling

Everything the library throws is an `AirportDataException`:

- `AirportValidationException`: the input is malformed, such as a 2-letter IATA code or a latitude of 91.
- `AirportNotFoundException`: a lookup for one airport, statistics, or `findNearestAirport` with filters found nothing.

Functions that return a list of matches (by country, continent, type, city, time zone, ...) return an empty list instead.

```dart
try {
  AirportData.getAirportByIata('XYZ');
} on AirportDataException catch (e) {
  print(e.message); // "No data found for IATA code: XYZ"
}
```

Code that catches `StateError` or `ArgumentError`, as needed before 1.1.0, keeps working. Both exceptions match both of
those types, so to handle bad input and missing airports differently, catch the two new types instead.

## Data Source

The dataset is the one of [airport-data-js](https://github.com/aashishvanand/airport-data-js), which is based on
[OurAirports](https://ourairports.com/data/) (public domain) with corrections. Time zone rules come from the
[IANA tz database](https://www.iana.org/time-zones) through [`package:timezone`](https://pub.dev/packages/timezone).

## License

This project is licensed under the Creative Commons Attribution 4.0 International (CC BY 4.0) - see the [LICENSE](LICENSE) file for details.

## Contributing

Contributions, issues, and feature requests are welcome! Feel free to check the [issues page](https://github.com/aashishvanand/airport-data-dart/issues).

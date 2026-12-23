## 2.0.0

### Breaking changes

- `Airport.elevationFt` and `Airport.runwayLength` are `num?` instead of `String`, and null instead of `''` when unknown.
  `toJson` writes numbers or null too; `fromJson` still reads the old text. Replace `int.tryParse(airport.runwayLength)`
  with `airport.runwayLength`.
- Invalid input now throws instead of returning nothing or being ignored: malformed IATA, ICAO, country and continent
  codes, coordinates out of range, a radius that is not positive, an empty airport type, more than 100 codes in
  `calculateDistanceMatrix`, a city name over 100 characters, and an invalid `limit` or `sortBy` in
  `getLargestAirportsByContinent`.

### Other changes

- Sync airport data with airport-data-js 4.2.0 (18,766 airports). Every airport now has `city` and `cityCode`
  (IATA metro code such as `NYC`, `LON`), and 87 US airports have `faaCode` (FAA identifiers like `80F` that were
  previously stored in `icao`). Upstream fixes include merged duplicate airports (`HBE` is now `ALY`), corrected
  continents, coordinates and cities, HTTPS links, about 9,600 corrected or added elevations (Key West EYW had 19,371 ft;
  it is 3) and more than 7,000 corrected or added runway lengths.
- New `AirportData.search`: ranked, accent-insensitive, typo-tolerant search across codes, cities and names, with
  metro-area expansion and common former city names (Bombay, Peking, ...).
- New `getAirportsByCity` and `getAirportsByCityCode`.
- New DST-aware time helpers `getUtcOffset`, `getLocalTime` and `formatAirportTime` (adds a dependency on
  `package:timezone`).
- `getAutocompleteSuggestions` now uses the `search` ranking (major airports first, partial ICAO codes match) and
  needs at least 2 characters.
- `searchByName` is accent-insensitive and needs at least 2 letters or digits.
- `findNearbyAirports` and `getAirportsByType` accept an optional `limit`.
- Minimum Dart SDK is now 3.10 (required by `package:timezone` 0.11). Dependencies and CI actions updated to latest.
- `AirportFilter` gains `city`, `cityCode` and `faaCode`.
- Codes are trimmed and case-insensitive everywhere: `validateIataCode('sin')` and `validateIcaoCode('wsss')` now
  return `true`.
- `search` matches typos in multi-word names: `search('John F Kenedy')` finds JFK and `search('Charles de Gaule')`
  finds CDG.
- Each query word must match a different word of the airport name: `search('john john kennedy')` no longer finds JFK.
  `getAirportsByCity('Izmir')` and `search('izmir')` find both ADB and IGL.
- Retired time zone spellings in the data are renamed (`America/Godthab` to `America/Nuuk`, `Europe/Kiev` to
  `Europe/Kyiv`), and `getAirportsByTimezone` accepts both. Zones that IANA merged into others, such as
  `America/Yellowknife`, keep their own name.
- New `AirportData.init()` loads the data in a background isolate, so a Flutter app does not freeze on the first lookup,
  and `AirportData.isLoaded`.
- New lite dataset, chosen with `--define=airport_data.lite=true` (`--dart-define` in Flutter): only airports with an IATA
  code, without URL fields. `AirportData.isLite` tells which one a build has.
- Lookups by country, continent, type and time zone use indexes, and nearby and nearest searches a latitude index,
  instead of scanning every airport.
- New `airportTools` and `AirportData.executeTool` for LLM function calling, matching airport-data-js.
- New exceptions: `AirportValidationException` and `AirportNotFoundException`, both `AirportDataException`s. They are also
  `StateError`s and `ArgumentError`s, so existing `on` clauses keep working. If you have separate handlers for the two,
  switch to the new types: the first handler now catches both.
- `AirportFilter` also gains `iata`, `icao`, `time`, `airport`, `elevationFt`, `runwayLength` and the URL fields.
- `Airport.utc` is deprecated: it ignores daylight saving time. Use `AirportData.getUtcOffset`.
- Fix: `Airport` equality compared only the ICAO code, so the 1,235 airports without one were all equal.

## 1.0.3

- Sync airport data with airport-data-js (18,776 airports; adds BFY, CSW, DJT, IVD, LSG, TVT and includes upstream data corrections)
- Missing `elevation_ft` / `runway_length` values in the source data are now `null` (still exposed as empty strings)
- Bump `lints` dev dependency to ^6.0.0

## 1.0.2

- Add CI/CD workflows for automated testing and pub.dev publishing
- Add example, LICENSE, and CHANGELOG for improved pub.dev score
- Upgrade actions/checkout to v6 for Node.js 24 compatibility
- Fix dart formatting

## 1.0.1

- Add CI/CD workflows for automated testing and pub.dev publishing
- Add example, LICENSE, and CHANGELOG for improved pub.dev score
- Fix dart formatting

## 1.0.0

- Initial release
- Comprehensive airport database with worldwide coverage
- Search by IATA code, ICAO code, and airport name
- Geographic proximity search and distance calculation
- Filter by country, continent, airport type, and timezone
- Advanced multi-criteria filtering with `AirportFilter`
- Autocomplete suggestions for search interfaces
- External links (Wikipedia, Flightradar24, RadarBox, FlightAware)
- Statistical analysis by country and continent
- Bulk operations: multi-airport fetch, distance matrix, nearest airport
- Code validation utilities
- Cross-platform support (all Flutter platforms, Dart CLI/Server, and Web)

## 1.1.0

- Sync airport data with airport-data-js 4.1.1 (18,765 airports). Every airport now has `city` and `cityCode`
  (IATA metro code such as `NYC`, `LON`), and 87 US airports have `faaCode` (FAA identifiers like `80F` that were
  previously stored in `icao`). Upstream fixes include merged duplicate airports (`HBE` is now `ALY`), corrected
  continents, coordinates and cities, and HTTPS links.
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
- 131 airports used retired time zone names (`America/Yellowknife`, `America/Godthab`, `Europe/Kiev`, ...); they now
  use the current names, and the time helpers map retired names before looking up a zone.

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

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

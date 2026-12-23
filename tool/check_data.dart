// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:airport_data/src/airport_data_embedded.dart';
import 'package:airport_data/src/airport_data_embedded_lite.dart';
import 'package:airport_data/src/time_zone_names.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'src/lite.dart';

const _continents = {'AF', 'AN', 'AS', 'EU', 'NA', 'OC', 'SA'};
const _types = {
  'large_airport',
  'medium_airport',
  'small_airport',
  'heliport',
  'seaplane_base',
  'closed',
};

// Daocheng Yading (DCY), the highest airport in the world, is at 14,472 ft, and
// the Dead Sea area at about -1,400 ft. The longest paved runways are 16,404 ft.
const _minElevationFt = -1500, _maxElevationFt = 14600;
const _minRunwayFt = 300, _maxRunwayFt = 16500;

/// Validates data/airports.json with the rules of `npm run check:duplicates` in
/// airport-data-js, and checks that the files generated from it are up to date.
///
///   dart run tool/check_data.dart
void main() {
  tzdata.initializeTimeZones();
  final source = File('data/airports.json').readAsStringSync();
  final rows = (json.decode(source) as List).cast<Map<String, dynamic>>();
  final problems = <String>[
    for (final row in rows) ..._rowProblems(row),
    ..._duplicates(rows, 'IATA code', (r) => r['iata'] as String),
    ..._duplicates(rows, 'ICAO code', (r) => r['icao'] as String),
    ..._duplicates(
      rows,
      'position',
      // As doubles, so that 57 and 57.0 are the same position.
      (r) =>
          '${(r['latitude'] as num).toDouble()},'
          '${(r['longitude'] as num).toDouble()}',
    ),
    ..._staleFiles(source),
  ];

  if (problems.isEmpty) {
    print('OK: ${rows.length} airports, generated files are up to date.');
    return;
  }
  problems.take(50).forEach(print);
  print('${problems.length} problem(s) found.');
  exitCode = 1;
}

Iterable<String> _rowProblems(Map<String, dynamic> row) sync* {
  final label = [
    row['iata'],
    row['icao'],
    row['airport'],
  ].firstWhere((v) => v is String && v.isNotEmpty, orElse: () => '(unknown)');

  bool text(String field, [Pattern? format]) {
    final value = row[field];
    return value is String &&
        (value.isEmpty ||
            format == null ||
            format.matchAsPrefix(value) != null);
  }

  bool within(Object? value, num low, num high) =>
      value is num && value >= low && value <= high;

  final url = RegExp(r'https?://\S+$');
  final elevation = row['elevation_ft'];
  final runway = row['runway_length'];
  final minRunway = row['type'] == 'heliport' ? 1 : _minRunwayFt;
  final faaCode = row['faa_code'];
  final country = row['country_code'];
  final time = row['time'];
  final checks = {
    'latitude': within(row['latitude'], -90, 90),
    'longitude': within(row['longitude'], -180, 180),
    'elevation_ft':
        elevation == null ||
        within(elevation, _minElevationFt, _maxElevationFt),
    'runway_length': runway == null || within(runway, minRunway, _maxRunwayFt),
    'continent': _continents.contains(row['continent']),
    'type': _types.contains(row['type']),
    'country_code':
        country is String && RegExp(r'^[A-Z]{2}$').hasMatch(country),
    'scheduled_service':
        row['scheduled_service'] == 'TRUE' ||
        row['scheduled_service'] == 'FALSE',
    'utc': row['utc'] is num,
    'time':
        tz.timeZoneDatabase.locations.containsKey(time) &&
        !timeZoneRenames.containsKey(time),
    'airport': text('airport'),
    'city': text('city'),
    'city_code': text('city_code', RegExp(r'[A-Z]{3}$')),
    'iata': text('iata', RegExp(r'[A-Z0-9]{3}$')),
    'icao': text('icao', RegExp(r'[A-Z0-9]{4}$')),
    'faa_code':
        faaCode == null ||
        faaCode is String && RegExp(r'^[A-Z0-9]{3}$').hasMatch(faaCode),
    'website': text('website', url),
    'wikipedia': text('wikipedia', url),
  };
  for (final MapEntry(key: field, value: ok) in checks.entries) {
    if (!ok) yield '$label: invalid $field ${json.encode(row[field])}';
  }
}

Iterable<String> _duplicates(
  List<Map<String, dynamic>> rows,
  String what,
  String Function(Map<String, dynamic>) keyOf,
) sync* {
  final seen = <String>{};
  for (final row in rows) {
    final key = keyOf(row);
    if (key.isNotEmpty && !seen.add(key)) yield 'Duplicate $what: $key';
  }
}

/// Compares contents, not compressed bytes, which depend on the zlib version.
Iterable<String> _staleFiles(String source) sync* {
  String unpack(List<int> bytes) => utf8.decode(gzip.decode(bytes));
  final generated = {
    'data/airports.json.gz': (
      unpack(File('data/airports.json.gz').readAsBytesSync()),
      source,
    ),
    'lib/src/airport_data_embedded.dart': (
      unpack(base64.decode(airportDataBase64)),
      source,
    ),
    'lib/src/airport_data_embedded_lite.dart': (
      unpack(base64.decode(airportDataLiteBase64)),
      liteJson(source),
    ),
  };
  for (final MapEntry(key: path, value: (actual, expected))
      in generated.entries) {
    if (actual != expected) {
      yield '$path does not match data/airports.json. '
          'Run: dart run tool/generate_embedded_data.dart';
    }
  }
}

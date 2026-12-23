// ignore_for_file: avoid_print

import 'package:airport_data/airport_data.dart';

/// Checks the lite build, which is chosen at compile time:
///
///   dart run --define=airport_data.lite=true tool/check_lite.dart
void main() {
  void check(bool ok, String what) {
    if (!ok) throw StateError('Failed: $what');
  }

  final all = AirportData.findAirports(const AirportFilter());
  final lhr = AirportData.getAirportByIata('LHR').first;
  check(AirportData.isLite, 'built with --define=airport_data.lite=true');
  check(all.length > 10000, 'has the airports with an IATA code');
  check(all.every((a) => a.iata.isNotEmpty), 'has only those');
  check(all.every((a) => a.wikipedia.isEmpty), 'has no URLs');
  check(lhr.icao == 'EGLL' && lhr.elevationFeet == 83, 'has the other fields');
  check(
    AirportData.search('London').first.airport == lhr,
    'searches like the full dataset',
  );
  print('OK: ${all.length} airports in the lite dataset.');
}

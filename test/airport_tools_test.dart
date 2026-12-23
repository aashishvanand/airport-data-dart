import 'dart:convert';
import 'dart:io';

import 'package:airport_data/airport_data.dart';
import 'package:test/test.dart';

/// Tools of airport-data-js 4.2.0 for functions this library does not have.
const _notInDart = {
  'getAirportByFaaCode',
  'getAirportByAnyCode',
  'distanceAndBearing',
  'convertAirportTime',
};

Matcher _invalid(String message) => throwsA(
  isA<AirportValidationException>().having(
    (e) => e.message,
    'message',
    contains(message),
  ),
);

void main() {
  test('definitions match airport-data-js', () {
    final js =
        (jsonDecode(
                  File(
                    'test/fixtures/js_airport_tools.json',
                  ).readAsStringSync(),
                )
                as List)
            .cast<Map<String, dynamic>>()
            .where((tool) => !_notInDart.contains(tool['name']))
            .toList();
    expect(airportTools.map((t) => t.name), js.map((t) => t['name']));
    for (final (i, tool) in airportTools.indexed) {
      final expected = js[i];
      if (tool.name == 'search') {
        // Names in other scripts are not indexed here.
        expect(expected['description'], startsWith(tool.description));
        expected['description'] = tool.description;
      }
      if (tool.name == 'formatAirportTime') {
        // Locales and styles need package:intl.
        expected['description'] = tool.description;
        for (final key in ['locale', 'dateStyle', 'timeStyle']) {
          (expected['parameters']['properties'] as Map).remove(key);
        }
      }
      expect(jsonDecode(jsonEncode(tool)), expected, reason: tool.name);
    }
  });

  test('every tool runs and returns JSON', () {
    const date = '2026-07-01T12:00:00Z';
    const calls = <String, Map<String, Object?>>{
      'getAirportByIata': {'iataCode': ' lhr '},
      'getAirportByIcao': {'icaoCode': 'EGLL'},
      'getAirportByCountryCode': {'countryCode': 'SG'},
      'getAirportByContinent': {'continentCode': 'an'},
      'searchByName': {'query': 'Heathrow'},
      'findNearbyAirports': {'lat': 51, 'lon': 0, 'limit': 3},
      'getAirportsByType': {'type': 'Large_Airport', 'limit': 2},
      'getAutocompleteSuggestions': {'query': 'Lon'},
      'calculateDistance': {'code1': 'LHR', 'code2': 'JFK'},
      'getAirportLinks': {'code': 'SIN'},
      'getAirportsByTimezone': {'timezone': 'Europe/Kiev'},
      'findAirports': {'country_code': 'GB', 'min_runway_ft': 10000.5},
      'getAirportStatsByCountry': {'countryCode': 'SG'},
      'getAirportStatsByContinent': {'continentCode': 'EU'},
      'getLargestAirportsByContinent': {
        'continentCode': 'AS',
        'limit': 5.0,
        'sortBy': ' elevation ',
      },
      'getMultipleAirports': {
        'codes': ['SIN', 'ZZZ'],
      },
      'calculateDistanceMatrix': {
        'codes': ['SIN', 'LHR'],
      },
      'findNearestAirport': {'lat': 1.35, 'lon': 104, 'type': 'large_airport'},
      'validateIataCode': {'code': 'SIN'},
      'validateIcaoCode': {'code': 'WSSS'},
      'getAirportCount': {},
      'isAirportOperational': {'code': 'SIN'},
      'search': {
        'query': 'paris',
        'limit': 2,
        'types': ['large_airport'],
        'country_code': 'fr',
        'scheduledOnly': true,
        'fuzzy': false,
      },
      'getAirportsByCity': {'city': 'London'},
      'getAirportsByCityCode': {'cityCode': 'NYC'},
      'getUtcOffset': {'code': 'JFK', 'date': date},
      'getLocalTime': {'code': 'LHR', 'date': date},
      'formatAirportTime': {'code': 'NRT', 'date': date},
    };
    expect(calls.keys, airportTools.map((t) => t.name));
    final results = {
      for (final MapEntry(key: name, value: args) in calls.entries)
        name: jsonDecode(jsonEncode(AirportData.executeTool(name, args))),
    };

    expect(results['getAirportByIata'][0]['icao'], 'EGLL');
    expect(results['getAirportByIata'][0]['elevation_ft'], isA<num>());
    expect(results['findNearbyAirports'], hasLength(3));
    expect(results['getAirportsByType'], hasLength(2));
    expect(results['getAirportsByTimezone'], hasLength(67));
    expect(results['getLargestAirportsByContinent'][0]['iata'], 'DCY');
    expect(results['getMultipleAirports'][1], isNull);
    expect(results['findNearestAirport']['iata'], 'SIN');
    expect(results['getAirportCount'], AirportData.getAirportCount());
    expect(results['search'].map((r) => r['airport']['iata']), ['CDG', 'ORY']);
    expect(results['search'][0]['matchType'], 'city');
    expect(results['getUtcOffset'], -4);
    expect(results['getLocalTime']['iso'], '2026-07-01T13:00:00+01:00');
    expect(results['formatAirportTime'], 'Jul 1, 2026, 9:00 PM');
  });

  test('unknown tools', () {
    for (final name in ['', 'nope', 'constructor', '__proto__', 'toString']) {
      expect(() => AirportData.executeTool(name), _invalid('Unknown tool'));
    }
  });

  test('invalid arguments', () {
    final cases = <(String, Map<String, Object?>, String)>[
      ('search', {'query': 'a'}, 'query must have at least 2 characters'),
      ('search', {}, 'query is required'),
      ('search', {'query': 'paris', 'limit': 1.5}, 'limit must be an integer'),
      ('search', {'query': 'paris', 'limit': 101}, 'limit must be <= 100'),
      ('search', {'query': 'paris', 'fuzzy': 'no'}, 'must be a boolean'),
      ('search', {'query': 'paris', 'types': <String>[]}, 'at least 1 item'),
      (
        'search',
        {
          'query': 'paris',
          'types': ['large_airport', 'spaceport'],
        },
        'types[1] must be one of',
      ),
      ('findNearbyAirports', {'lat': 91, 'lon': 0}, 'lat must be <= 90'),
      (
        'findNearbyAirports',
        {'lat': double.nan, 'lon': 0},
        'lat must be a finite number',
      ),
      ('findNearbyAirports', {'lat': '1', 'lon': 0}, 'got string'),
      ('getAirportsByType', {'type': 'spaceport'}, 'type must be one of'),
      ('getAirportByIata', {'iataCode': null}, 'got null'),
      ('getAirportByIata', {'iataCode': 'LHRX'}, 'does not match'),
      ('getMultipleAirports', {'codes': 'SIN'}, 'must be an array'),
      ('findAirports', {'colour': 'red'}, 'colour is not a known argument'),
      ('getUtcOffset', {'code': 'x' * 1001}, 'longer than 1000'),
      ('getLocalTime', {'code': 'JFK', 'date': 'soon'}, 'Invalid date'),
      ('getLocalTime', {'code': 'JFK', 'date': '2026-02-31'}, 'Invalid date'),
      ('getLocalTime', {'code': 'JFK', 'date': '2026-13-01'}, 'Invalid date'),
      (
        'getUtcOffset',
        {'code': 'JFK', 'date': '2026-07-01T12:00:00+01:99'},
        'Invalid date',
      ),
    ];
    for (final (name, args, message) in cases) {
      expect(
        () => AirportData.executeTool(name, args),
        _invalid(message),
        reason: '$name $args',
      );
    }
    expect(
      () => AirportData.executeTool('getAirportByIata', {'iataCode': 'ZZZ'}),
      throwsA(isA<AirportNotFoundException>()),
    );
  });

  test('dates without an offset are UTC', () {
    String iso(String date) =>
        (AirportData.executeTool('getLocalTime', {'code': 'LHR', 'date': date})
                as Map)['iso']
            as String;
    expect(iso('2026-07-01'), '2026-07-01T01:00:00+01:00');
    expect(iso('2026-07-01T12:00'), '2026-07-01T13:00:00+01:00');
    expect(iso('2026-07-01T12:00:00.5-04:00'), '2026-07-01T17:00:00+01:00');
    expect(iso('2026-07-01t12:00:00z'), '2026-07-01T13:00:00+01:00');
    expect(iso('2026-07-01T12:00:00+0130'), '2026-07-01T11:30:00+01:00');
  });
}

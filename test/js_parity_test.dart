// Expected values come from airport-data-js 4.2.0 on the same dataset.
import 'package:airport_data/airport_data.dart';
import 'package:airport_data/src/search_index.dart' show normalizeText;
import 'package:airport_data/src/time_zone_names.dart';
import 'package:test/test.dart';

String code(Airport a) => a.iata.isEmpty ? a.icao : a.iata;
List<String> codes(Iterable<Airport> airports) => airports.map(code).toList();
List<String> search(
  String query, {
  int limit = 6,
  bool scheduledOnly = false,
  List<String>? types,
  String? countryCode,
  bool fuzzy = true,
}) => AirportData.search(
  query,
  limit: limit,
  scheduledOnly: scheduledOnly,
  types: types,
  countryCode: countryCode,
  fuzzy: fuzzy,
).map((r) => code(r.airport)).toList();

void main() {
  test('normalizes text like airport-data-js', () {
    const cases = {
      'Zürich': 'zurich', 'Tromsø': 'tromso', 'Łódź': 'lodz',
      'Straße': 'strasse', //
      'São Paulo': 'sao paulo', '  New-York!': 'new york', 'éte': 'ete',
      'Hồ Chí Minh': 'ho chi minh',
    };
    cases.forEach(
      (input, expected) =>
          expect(normalizeText(input), expected, reason: input),
    );
  });

  test('search ranking matches airport-data-js', () {
    const cases = {
      'New York': ['JFK', 'EWR', 'LGA', 'JRE', 'NBP', 'NES'],
      'LON': ['LHR', 'LGW', 'STN', 'LTN', 'LCY', 'SEN'],
      'heathrow': ['LHR'],
      'frankfrut': ['FRA', 'HHN', 'KFKR', 'FFT', 'QEF', 'K6B4'],
      'paris': ['CDG', 'ORY', 'BVA', 'XCR', 'JDP', 'JPU'],
      'zurich': ['ZRH', 'LSMD'],
      'Bombay': ['BOM', 'HLBU'],
      'lhr': ['LHR'],
      'EGL': ['EGL', 'LFDE', 'KZ01', 'EGLB', 'KEG', 'YABG'],
      'Tromsø': ['TOS'],
      'san fran': ['SFO', 'SPTE', 'SPSF', 'SEFM', 'PEG', 'SI79'],
      'munchen': ['MUC', 'AGB', 'EDNS'],
      'sao paulo': ['GRU', 'VCP', 'CGH', 'JHF', 'RTE', 'OLC'],
      'KJFK': ['JFK'],
      'tokyo': ['NRT', 'HND', 'OKO', 'TYQ', 'RJTI'],
      'kiev': ['KBP', 'IEV', 'GML', 'KEL'],
    };
    cases.forEach(
      (query, expected) => expect(search(query), expected, reason: query),
    );

    final ny = AirportData.search('New York');
    expect(ny[0].score, 8129.51);
    expect(ny[0].matchType, SearchMatchType.city);
    expect(ny[1].matchType, SearchMatchType.cityCode);
    expect(AirportData.search('KJFK')[0].matchType, SearchMatchType.icao);
    expect(AirportData.search('frankfrut')[0].matchType, SearchMatchType.fuzzy);
    expect(SearchMatchType.cityCode.value, 'city_code');
  });

  test('search options and validation', () {
    expect(search('paris', limit: 3, scheduledOnly: true), [
      'CDG',
      'ORY',
      'BVA',
    ]);
    expect(
      search('london', limit: 10, countryCode: 'gb', types: ['large_airport']),
      ['LHR', 'LGW', 'STN', 'LTN', 'LCY'],
    );
    expect(search('frankfrut', fuzzy: false), isEmpty);

    expect(() => AirportData.search('!!'), throwsArgumentError);
    expect(() => AirportData.search('a' * 101), throwsArgumentError);
    expect(() => AirportData.search('paris', limit: 0), throwsArgumentError);
    expect(() => AirportData.search('paris', limit: 101), throwsArgumentError);
    expect(
      () => AirportData.search('paris', countryCode: 'GBR'),
      throwsArgumentError,
    );
    expect(
      () => AirportData.search('paris', types: [' ']),
      throwsArgumentError,
    );
  });

  test('autocomplete uses search ranking', () {
    expect(codes(AirportData.getAutocompleteSuggestions('Lon')), [
      'LHR',
      'LGW',
      'STN',
      'LTN',
      'LCY',
      'SEN',
      'QQW',
      'BQH',
      'QQS',
      'QQK',
    ]);
    expect(codes(AirportData.getAutocompleteSuggestions('EGL')), [
      'EGL',
      'LFDE',
      'KZ01',
      'EGLB',
      'KEG',
      'YABG',
      'WIHI',
      'LHR',
      'LCY',
      'EGLJ',
    ]);
    expect(codes(AirportData.getAutocompleteSuggestions('zur')), [
      'ZRH',
      'LSMD',
      'NCE',
      'ERZ',
      'SZY',
      'SLSU',
      'EPRD',
      'RKZ',
    ]);
    expect(AirportData.getAutocompleteSuggestions('L'), isEmpty);
  });

  test('airports by city', () {
    List<String> top6(String city) =>
        codes(AirportData.getAirportsByCity(city).take(6));
    expect(top6('London'), ['LHR', 'LGW', 'STN', 'LCY', 'YXU', 'KUYF']);
    expect(top6('sao paulo'), ['GRU', 'CGH', 'RTE']);
    expect(top6('Bombay'), ['BOM']);
    expect(top6('New York'), ['JFK', 'LGA', 'TSS', 'JRA', 'NYS', 'JRB']);
    expect(top6('Paris'), ['CDG', 'ORY', 'KPRG', 'LBG', 'PRX', 'PHT']);
    expect(top6('Nowhere'), isEmpty);
    expect(AirportData.getAirportsByCity('London').length, 10);
    expect(() => AirportData.getAirportsByCity(' - '), throwsArgumentError);
  });

  test('airports by city code', () {
    expect(codes(AirportData.getAirportsByCityCode('NYC')), [
      'JFK',
      'EWR',
      'LGA',
      'JRE',
      'NBP',
      'NES',
      'NWS',
      'TSS',
      'JRA',
      'NYS',
      'JRB',
    ]);
    expect(codes(AirportData.getAirportsByCityCode('lon')), [
      'LHR',
      'LGW',
      'STN',
      'LTN',
      'LCY',
      'SEN',
      'QQW',
      'BQH',
      'QQS',
      'QQK',
      'QQP',
      'QQU',
    ]);
    expect(codes(AirportData.getAirportsByCityCode('TYO')), [
      'NRT',
      'HND',
      'OKO',
      'TYQ',
    ]);
    expect(AirportData.getAirportsByCityCode('ZZZ'), isEmpty);
    expect(() => AirportData.getAirportsByCityCode('NY'), throwsArgumentError);
  });

  test('searchByName is accent-insensitive', () {
    expect(codes(AirportData.searchByName('Zurich')), ['ZRH']);
    expect(() => AirportData.searchByName('!!'), throwsArgumentError);
  });

  test('nearby and type limits', () {
    expect(AirportData.findNearbyAirports(51.5074, -0.1278, 50).length, 26);
    expect(
      codes(AirportData.findNearbyAirports(51.5074, -0.1278, 50, limit: 3)),
      ['QQW', 'QQU', 'QQS'],
    );
    expect(
      AirportData.findNearbyAirports(-16.8, -179.99, 100).first.iata,
      'TVU',
    );
    expect(codes(AirportData.getAirportsByType('large_airport', limit: 3)), [
      'AAL',
      'ABE',
      'ABQ',
    ]);
    expect(AirportData.getAirportsByType('airport', limit: 5).length, 5);
  });

  test('new fields, filters and case-insensitive codes', () {
    expect(AirportData.getAirportCount(), 18766);
    final faa = AirportData.findAirports(const AirportFilter(faaCode: '80f'));
    expect(faa.length, 1);
    expect([faa[0].iata, faa[0].icao, faa[0].faaCode], ['ATE', '', '80F']);
    expect(
      AirportData.getAirportCount(const AirportFilter(cityCode: 'nyc')),
      11,
    );
    final lhr = AirportData.getAirportByIata(' lhr ').first;
    expect([lhr.icao, lhr.city, lhr.cityCode], ['EGLL', 'London', 'LON']);
    expect(AirportData.validateIataCode('sin'), isTrue);
    expect(AirportData.validateIcaoCode('wsss'), isTrue);
    expect(AirportData.validateIataCode('HBE'), isFalse);
    final aly = AirportData.getAirportByIata('ALY').first;
    expect([aly.icao, aly.elevationFt, aly.cityCode], ['HEAX', '171', 'ALY']);
  });

  test('time helpers follow daylight saving time', () {
    expect(
      AirportData.getUtcOffset('JFK', DateTime.parse('2026-07-01T12:00:00Z')),
      -4,
    );
    expect(
      AirportData.getUtcOffset('jfk', DateTime.parse('2026-12-01T12:00:00Z')),
      -5,
    );
    expect(
      AirportData.getUtcOffset('DEL', DateTime.parse('2026-01-01T00:00:00Z')),
      5.5,
    );
    expect(() => AirportData.getUtcOffset('ZZZ'), throwsArgumentError);

    final cases = [
      (
        'LHR',
        '2026-07-01T12:00:00Z',
        'Europe/London',
        '2026-07-01T13:00:00+01:00',
        1.0,
        true,
      ),
      (
        'KJFK',
        '2026-11-10T12:00:00Z',
        'America/New_York',
        '2026-11-10T07:00:00-05:00',
        -5.0,
        false,
      ),
      (
        'SYD',
        '2026-01-15T00:00:00Z',
        'Australia/Sydney',
        '2026-01-15T11:00:00+11:00',
        11.0,
        true,
      ),
      (
        'CMN',
        '2026-03-01T12:00:00Z',
        'Africa/Casablanca',
        '2026-03-01T12:00:00+00:00',
        0.0,
        true,
      ),
    ];
    for (final (airport, at, zone, iso, offset, dst) in cases) {
      final t = AirportData.getLocalTime(airport, DateTime.parse(at));
      expect(t.timeZone, zone);
      expect(t.iso, iso);
      expect(t.date, iso.substring(0, 10));
      expect(t.time, iso.substring(11, 19));
      expect(t.utcOffset, offset);
      expect(t.utcOffsetString, iso.substring(19));
      expect(t.isDst, dst, reason: airport);
    }

    final nrt = DateTime.parse('2026-11-10T00:00:00Z');
    expect(
      AirportData.formatAirportTime('NRT', date: nrt),
      'Nov 10, 2026, 9:00 AM',
    );
    expect(
      AirportData.formatAirportTime(
        'NRT',
        date: nrt,
        formatter: (t) => '${t.hour}:${t.minute}',
      ),
      '9:0',
    );
  });

  test('search matches multi-word typos', () {
    const cases = [
      ('John F Kenedy', 'JFK', 929.51),
      ('Charles de Gaule', 'CDG', 928.83),
      ('Kenedy Internatonal', 'JFK', 729.51),
      ('heathrow airprt', 'LHR', 927.8),
    ];
    for (final (query, want, score) in cases) {
      final top = AirportData.search(query)[0];
      expect(code(top.airport), want, reason: query);
      expect(top.score, score, reason: query);
      expect(top.matchType, SearchMatchType.fuzzy, reason: query);
    }
    expect(search('Kenedy zzzzzz', limit: 10), isNot(contains('JFK')));
    expect(search('John F Kenedy', fuzzy: false), isEmpty);

    // A name-token match closer than the city match decides the fuzzy score:
    // "sa josee" is 2 edits from the city "San Jose" but 1 from "San" + "Jose".
    expect(search('sa josee').first, 'SJC');
  });

  test('each query word needs its own name word', () {
    expect(search('john john kennedy'), isEmpty);
    expect(search('john john kenedy'), isEmpty);
    expect(search('kenedy john').first, 'JFK');
  });

  test('Izmir finds the whole metro area', () {
    expect(codes(AirportData.getAirportsByCity('Izmir')), ['ADB', 'IGL']);
    expect(search('izmir'), ['ADB', 'IGL']);
  });

  test('time zone names: true renames only', () {
    final all = AirportData.findAirports(const AirportFilter());
    expect(
      all.where((a) => timeZoneRenames.containsKey(a.time)).map(code),
      isEmpty,
    );
    final at = DateTime.utc(2026, 7, 1, 12);
    final goh = AirportData.getLocalTime('GOH', at);
    expect(goh.timeZone, 'America/Nuuk');
    expect(goh.iso, '2026-07-01T11:00:00-01:00');
    expect(AirportData.getLocalTime('KBP', at).timeZone, 'Europe/Kyiv');
    // Merged zones keep their own name.
    expect(AirportData.getLocalTime('YZF', at).timeZone, 'America/Yellowknife');
  });

  test('getAirportsByTimezone accepts retired spellings', () {
    int count(String zone) => AirportData.getAirportsByTimezone(zone).length;
    expect(count('Europe/Kiev'), 67);
    expect(count('Europe/Kyiv'), 67);
    expect(count(' America/Godthab '), 58);
    expect(count('America/Yellowknife'), 61);
    expect(count('Not/AZone'), 0);
    expect(
      AirportData.getAirportCount(const AirportFilter(time: 'Europe/Kiev')),
      67,
    );
    expect(() => AirportData.getAirportsByTimezone('  '), throwsArgumentError);
  });

  test('corrected elevations and cities', () {
    Airport iata(String code) => AirportData.getAirportByIata(code).first;
    expect(iata('EYW').elevationFeet, 3);
    expect(iata('DYG').elevationFeet, 712);
    expect(iata('CML').elevationFeet, 780);
    expect(iata('CXR').city, 'Nha Trang');
    expect(iata('ENU').city, 'Enugu');
    final highest = AirportData.getLargestAirportsByContinent(
      'AS',
      1,
      'elevation',
    );
    expect([highest.first.iata, highest.first.elevationFeet], ['DCY', 14472]);
  });

  test('isDst is false after a permanent offset change', () {
    bool dst(String airport, String at) =>
        AirportData.getLocalTime(airport, DateTime.parse(at)).isDst;
    // Turkey stayed on +03 after summer 2016.
    expect(dst('IST', '2016-07-01T12:00:00Z'), isTrue);
    expect(dst('IST', '2016-12-01T12:00:00Z'), isFalse);
    expect(dst('IST', '2017-07-01T12:00:00Z'), isFalse);
    // Morocco: +01 is standard since October 2018, Ramadan is shifted, and the
    // country returned to +00 for good in 2026.
    expect(dst('CMN', '2018-07-01T12:00:00Z'), isTrue);
    expect(dst('CMN', '2018-12-01T12:00:00Z'), isFalse);
    expect(dst('CMN', '2025-07-01T12:00:00Z'), isFalse);
    expect(dst('CMN', '2025-03-10T12:00:00Z'), isTrue);
    expect(dst('CMN', '2026-03-01T12:00:00Z'), isTrue);
    expect(dst('CMN', '2026-12-01T12:00:00Z'), isFalse);
    // Real summer time all year long.
    expect(dst('HAV', '2005-07-01T12:00:00Z'), isTrue);
    expect(dst('HAV', '2006-01-10T12:00:00Z'), isTrue);
  });
}

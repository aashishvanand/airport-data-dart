import 'dart:convert';
import 'dart:math';

import 'package:airport_data/airport_data.dart';
import 'package:airport_data/src/data_loader.dart';
import 'package:airport_data/src/dataset.dart';
import 'package:test/test.dart';

String id(Airport a) => '${a.iata}/${a.icao}/${a.faaCode}/${a.latitude}';

final throwsValidation = throwsA(isA<AirportValidationException>());
final throwsNotFound = throwsA(isA<AirportNotFoundException>());

void main() {
  group('loading', () {
    test('init loads in the background, once', () async {
      DataLoader.clearCache();
      expect(AirportData.isLoaded, isFalse);
      await Future.wait([AirportData.init(), AirportData.init()]);
      expect(AirportData.isLoaded, isTrue);
      final loaded = DataLoader.dataset;
      await AirportData.init();
      expect(DataLoader.dataset, same(loaded));
      expect(AirportData.getAirportByIata('LHR').first.icao, 'EGLL');
      expect(AirportData.search('heathrow').first.airport.iata, 'LHR');
    });

    test('a lookup during init works and its dataset is kept', () async {
      DataLoader.clearCache();
      final loading = AirportData.init();
      expect(AirportData.validateIataCode('LHR'), isTrue);
      final loaded = DataLoader.dataset;
      await loading;
      expect(DataLoader.dataset, same(loaded));
    });
  });

  group('equality', () {
    test('airports without an ICAO code are different airports', () {
      final noIcao = AirportData.findAirports(const AirportFilter(icao: ''));
      expect(noIcao.length, greaterThan(1000));
      expect(noIcao[0], isNot(noIcao[1]));
      expect(noIcao.toSet().length, noIcao.length);
      expect(noIcao.indexOf(noIcao.last), noIcao.length - 1);
    });

    test('every airport is unique', () {
      final all = AirportData.findAirports(const AirportFilter());
      expect(all.toSet().length, all.length);
    });

    test('distance does not matter', () {
      final lhr = AirportData.getAirportByIata('LHR').first;
      final near = AirportData.findNearestAirport(lhr.latitude, lhr.longitude);
      expect(near.distance, 0);
      expect(near, lhr);
      expect(near.hashCode, lhr.hashCode);
    });
  });

  group('indexes return what a full scan returns', () {
    final all = AirportData.findAirports(const AirportFilter());

    test('filters', () {
      void same(AirportFilter filter, bool Function(Airport) matches) {
        final expected = all.where(matches).map(id).toList();
        expect(expected, isNotEmpty);
        expect(AirportData.findAirports(filter).map(id), expected);
        expect(AirportData.getAirportCount(filter), expected.length);
      }

      same(
        const AirportFilter(countryCode: 'gb', type: 'airport'),
        (a) => a.countryCode == 'GB' && a.type.endsWith('_airport'),
      );
      same(
        const AirportFilter(continent: ' eu ', minRunwayFt: 12000),
        (a) => a.continent == 'EU' && (a.runwayLength ?? 0) >= 12000,
      );
      same(
        const AirportFilter(
          time: 'Asia/Calcutta',
          type: 'LARGE_AIRPORT',
          hasScheduledService: true,
        ),
        (a) =>
            a.time == 'Asia/Kolkata' &&
            a.type == 'large_airport' &&
            a.scheduledService,
      );
      same(const AirportFilter(iata: 'lhr'), (a) => a.iata == 'LHR');
      same(const AirportFilter(icao: 'egll'), (a) => a.icao == 'EGLL');
      same(
        const AirportFilter(airport: 'London Heathrow Airport'),
        (a) => a.iata == 'LHR',
      );
      same(const AirportFilter(elevationFt: 83), (a) => a.elevationFt == 83);
      same(
        const AirportFilter(runwayLength: 10000),
        (a) => a.runwayLength == 10000,
      );
      same(
        const AirportFilter(website: '', type: 'large_airport'),
        (a) => a.website.isEmpty && a.type == 'large_airport',
      );
      expect(
        AirportData.findAirports(
          const AirportFilter(iata: 'LHR', countryCode: 'US'),
        ),
        isEmpty,
      );
      expect(
        AirportData.findAirports(const AirportFilter(iata: 'ZZZ')),
        isEmpty,
      );
    });

    test('nearest and nearby', () {
      final random = Random(1);
      final points = [
        (90.0, 0.0),
        (-90.0, 0.0),
        (0.0, 180.0),
        (-16.8, -179.99),
        for (var i = 0; i < 60; i++)
          (random.nextDouble() * 180 - 90, random.nextDouble() * 360 - 180),
      ];
      for (final (lat, lon) in points) {
        final distances = [
          for (final a in all)
            haversineDistance(lat, lon, a.latitude, a.longitude),
        ];
        final nearest = AirportData.findNearestAirport(lat, lon);
        expect(nearest.distance, closeTo(distances.reduce(min), 0.0051));
        for (final radius in [50.0, 1500.0, 15000.0]) {
          final nearby = AirportData.findNearbyAirports(lat, lon, radius);
          expect(nearby.length, distances.where((d) => d <= radius).length);
          for (var i = 1; i < nearby.length; i++) {
            expect(
              nearby[i].distance,
              greaterThanOrEqualTo(nearby[i - 1].distance!),
            );
          }
        }
      }
    });

    test('results are copies of the index', () {
      AirportData.getAirportByCountryCode('SG').clear();
      AirportData.getAirportsByType('large_airport').clear();
      expect(AirportData.getAirportByCountryCode('SG'), isNotEmpty);
      expect(AirportData.getAirportsByType('large_airport'), isNotEmpty);
    });
  });

  group('errors', () {
    test('unknown codes throw a catchable exception', () {
      for (final lookup in [
        () => AirportData.getAirportByIata('ZZZ'),
        () => AirportData.getAirportByIcao('XXXX'),
        () => AirportData.calculateDistance('LHR', 'ZZZ'),
        () => AirportData.getAirportLinks('ZZZ'),
        () => AirportData.getUtcOffset('ZZZ'),
        () => AirportData.isAirportOperational('ZZZ'),
        () => AirportData.calculateDistanceMatrix(['LHR', 'ZZZ']),
        () => AirportData.getAirportStatsByCountry('ZZ'),
        () => AirportData.getAirportStatsByContinent('ZZ'),
        () => AirportData.findNearestAirport(
          0,
          0,
          const AirportFilter(countryCode: 'ZZ'),
        ),
      ]) {
        expect(lookup, throwsNotFound);
        expect(lookup, throwsA(isA<AirportDataException>()));
        // Types that earlier versions threw.
        expect(lookup, throwsStateError);
        expect(lookup, throwsArgumentError);
      }
      try {
        AirportData.getAirportByIata('ZZZ');
      } on AirportDataException catch (e) {
        expect(e.message, 'No data found for IATA code: ZZZ');
        expect((e as Error).stackTrace, isNotNull);
      }
    });

    test('lists of matches are empty instead', () {
      expect(AirportData.getAirportByCountryCode('ZZ'), isEmpty);
      expect(AirportData.getAirportByContinent('ZZ'), isEmpty);
      expect(AirportData.getLargestAirportsByContinent('ZZ'), isEmpty);
      expect(AirportData.getAirportsByType('spaceport'), isEmpty);
      expect(AirportData.getMultipleAirports(['ZZZ', '']), [null, null]);
    });

    test('every IATA code in the dataset can be looked up', () {
      for (final a in AirportData.findAirports(const AirportFilter())) {
        if (a.iata.isEmpty) continue;
        expect(AirportData.getAirportByIata(a.iata), [a]);
        expect(AirportData.validateIataCode(a.iata), isTrue);
      }
    });

    test('invalid input', () {
      for (final call in <Object? Function()>[
        () => AirportData.getAirportByIata('LH'),
        () => AirportData.getAirportByIata('L-R'),
        () => AirportData.getAirportByIcao('EGL'),
        () => AirportData.getAirportByCountryCode('USA'),
        () => AirportData.getAirportByContinent(''),
        () => AirportData.getAirportStatsByCountry('U'),
        () => AirportData.getAirportsByType(' '),
        () => AirportData.getAirportsByCity('a' * 101),
        () => AirportData.findNearbyAirports(91, 0, 10),
        () => AirportData.findNearbyAirports(double.nan, 0, 10),
        () => AirportData.findNearbyAirports(0, -180.5, 10),
        () => AirportData.findNearbyAirports(0, 0, 0),
        () => AirportData.findNearbyAirports(0, 0, double.infinity),
        () => AirportData.findNearestAirport(0, double.nan),
        () => AirportData.findNearestAirport(-91, 0),
        () => AirportData.calculateDistanceMatrix(List.filled(101, 'LHR')),
        () => AirportData.getLargestAirportsByContinent('AS', 0),
        () => AirportData.getLargestAirportsByContinent('AS', 1001),
        () => AirportData.getLargestAirportsByContinent('AS', 5, 'size'),
      ]) {
        expect(call, throwsValidation);
        expect(call, throwsArgumentError);
        expect(call, throwsStateError);
      }
      expect(
        () => AirportData.search('東京'),
        throwsA(
          isA<AirportDataException>().having(
            (e) => e.message,
            'message',
            contains('2 Latin letters'),
          ),
        ),
      );
    });
  });

  group('elevation and runway length are numbers', () {
    test('null when unknown', () {
      final all = AirportData.findAirports(const AirportFilter());
      expect(all.where((a) => a.elevationFt == null).length, 2538);
      expect(all.where((a) => a.runwayLength == null).length, 4863);
      final json = Airport.fromJson({}).toJson();
      expect(json['elevation_ft'], isNull);
      expect(json['runway_length'], isNull);
    });

    test('toJson keeps them', () {
      final sin = AirportData.getAirportByIata('SIN').first;
      final json = jsonDecode(jsonEncode(sin)) as Map<String, dynamic>;
      expect(json['elevation_ft'], sin.elevationFt);
      expect(json['runway_length'], sin.runwayLength);
      final copy = Airport.fromJson(json);
      expect(copy.elevationFt, 22);
      expect(copy.runwayLength, sin.runwayLength);
    });

    test('values JSON cannot represent are unknown', () {
      for (final value in ['NaN', '-Infinity', double.nan, double.infinity]) {
        final airport = Airport.fromJson({
          'elevation_ft': value,
          'runway_length': value,
        });
        expect(airport.elevationFt, isNull);
        expect(airport.runwayLength, isNull);
        expect(() => jsonEncode(airport), returnsNormally);
      }
    });

    test('fromJson reads JSON written by 1.x', () {
      final old = Airport.fromJson({'elevation_ft': '22', 'runway_length': ''});
      expect(old.elevationFt, 22);
      expect(old.runwayLength, isNull);
    });
  });
}

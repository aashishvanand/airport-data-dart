import 'dart:convert';

/// Fields left out of the lite dataset, as in airport-data-js/lite.
const liteOmittedFields = {
  'wikipedia',
  'website',
  'flightradar24_url',
  'radarbox_url',
  'flightaware_url',
};

/// Derives the lite dataset from the contents of data/airports.json.
String liteJson(String airportsJson) => json.encode([
  for (final row in (json.decode(airportsJson) as List).cast<Map>())
    if (row['iata'] != '')
      {
        for (final MapEntry(:key, :value) in row.entries)
          if (!liteOmittedFields.contains(key)) key: value,
      },
]);

// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'src/lite.dart';

/// Generates the embedded datasets and data/airports.json.gz from
/// data/airports.json.
///
/// Run this whenever the airport data is updated:
///   dart run tool/generate_embedded_data.dart
void main() {
  final jsonFile = File('data/airports.json');
  if (!jsonFile.existsSync()) {
    print('Error: data/airports.json not found.');
    print('Run this script from the package root directory.');
    exit(1);
  }

  final jsonBytes = jsonFile.readAsBytesSync();
  final compressed = _gzip(jsonBytes);
  File('data/airports.json.gz').writeAsBytesSync(compressed);
  print('Generated data/airports.json.gz');

  _writeDart(
    'lib/src/airport_data_embedded.dart',
    'airportDataBase64',
    'Base64-encoded gzip-compressed airport JSON data.',
    compressed,
  );
  _writeDart(
    'lib/src/airport_data_embedded_lite.dart',
    'airportDataLiteBase64',
    'The lite dataset: airports with an IATA code, without URL fields.',
    _gzip(utf8.encode(liteJson(utf8.decode(jsonBytes)))),
  );
}

List<int> _gzip(List<int> bytes) => GZipCodec(level: 9).encode(bytes);

void _writeDart(String path, String name, String doc, List<int> compressed) {
  final b64 = base64.encode(compressed);

  // Split into chunks of 76 chars for readability
  final chunks = [
    for (var i = 0; i < b64.length; i += 76)
      "    '${b64.substring(i, i + 76 < b64.length ? i + 76 : b64.length)}'",
  ];

  File(path).writeAsStringSync('''
// GENERATED FILE - DO NOT EDIT
// This file contains gzip-compressed airport data encoded as base64.
// Regenerate with: dart run tool/generate_embedded_data.dart

/// $doc
const $name =
${chunks.join('\n')};
''');
  print('Generated $path (${(b64.length / 1024).round()} KB of base64)');
}

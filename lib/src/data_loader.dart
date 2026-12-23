import 'dart:convert';

import 'airport.dart';
import 'airport_data_embedded.dart';
import 'airport_data_embedded_lite.dart';
import 'background.dart';
import 'dataset.dart';
import 'gzip_decoder.dart';

/// Whether the app was built with `--define=airport_data.lite=true`.
const bool isLiteBuild = bool.fromEnvironment('airport_data.lite');

// A constant condition, so the compiler drops the dataset that is not used.
const String _payload = isLiteBuild ? airportDataLiteBase64 : airportDataBase64;

/// Loads airport data from the embedded compressed dataset.
///
/// Data is embedded as a base64-encoded gzip-compressed JSON string,
/// making this library work without requiring external data files.
///
/// On `dart:io` platforms (Flutter mobile, desktop, Dart CLI/server),
/// gzip decompression uses the native codec for maximum performance.
/// On web platforms, a pure-Dart fallback from `package:archive` is used.
class DataLoader {
  static Dataset? _dataset;
  static Future<void>? _loading;

  /// Whether the dataset is in memory.
  static bool get isLoaded => _dataset != null;

  /// The dataset, parsed on the calling isolate if it is not loaded yet.
  static Dataset get dataset => _dataset ??= _parse();

  /// Parses the dataset in a background isolate. Concurrent calls share one
  /// load, and a dataset that was loaded in the meantime is kept.
  static Future<void> loadInBackground() {
    if (isLoaded) return Future.value();
    return _loading ??= _loadInBackground();
  }

  static Future<void> _loadInBackground() async {
    try {
      final loaded = await runInBackground(_parse);
      _dataset ??= loaded;
    } finally {
      _loading = null;
    }
  }

  static Dataset _parse() {
    // Fusing the decoders parses the bytes directly, without a 12 MB string.
    final rows =
        utf8.decoder
                .fuse(json.decoder)
                .convert(decodeGzip(base64.decode(_payload)))
            as List<dynamic>;
    return Dataset(
      List.unmodifiable([
        for (final row in rows) Airport.fromJson(row as Map<String, dynamic>),
      ]),
    );
  }

  /// Clears the cached data (useful for testing).
  static void clearCache() => _dataset = null;
}

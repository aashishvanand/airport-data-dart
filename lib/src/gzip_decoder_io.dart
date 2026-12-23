import 'dart:io';

/// Decodes gzip-compressed bytes using the native `dart:io` [GZipCodec].
///
/// This is used on platforms where `dart:io` is available (Flutter mobile,
/// desktop, Dart CLI/server) for maximum performance.
List<int> decodeGzip(List<int> bytes) => gzip.decode(bytes);

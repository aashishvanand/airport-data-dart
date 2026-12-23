import 'package:archive/archive.dart';

/// Decodes gzip-compressed bytes using the pure-Dart implementation
/// from `package:archive`.
///
/// This is used on web platforms where `dart:io` is not available.
/// The `archive` package internally uses a full Dart implementation of
/// the DEFLATE algorithm, so no native code or FFI is required.
List<int> decodeGzip(List<int> bytes) => const GZipDecoder().decodeBytes(bytes);

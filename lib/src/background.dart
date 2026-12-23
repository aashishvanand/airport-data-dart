// Runs work off the calling isolate where the platform has isolates.
export 'background_web.dart' if (dart.library.io) 'background_io.dart';

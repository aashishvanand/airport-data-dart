/// The web has no isolates, so [computation] runs on the main thread, after
/// the current event has been handled.
Future<T> runInBackground<T>(T Function() computation) => Future(computation);

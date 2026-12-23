/// Base type of everything this library throws, so callers can catch it with
/// `on AirportDataException`.
abstract interface class AirportDataException implements Exception {
  /// What went wrong.
  String get message;
}

/// An argument is malformed or out of range, e.g. a 2-letter IATA code or a
/// latitude of 91.
///
/// Extends [ArgumentError] and implements [StateError], because earlier versions
/// threw one or the other depending on the function; existing `on` clauses keep
/// working.
class AirportValidationException extends ArgumentError
    implements AirportDataException, StateError {
  /// Creates an [AirportValidationException] with a [message].
  AirportValidationException(String super.message);

  @override
  String get message => super.message as String;

  @override
  String toString() => 'AirportValidationException: $message';
}

/// Nothing in the dataset matches a well-formed code or filter.
///
/// Implements both [StateError] and [ArgumentError], for the same reason as
/// [AirportValidationException].
class AirportNotFoundException extends Error
    implements AirportDataException, StateError, ArgumentError {
  /// Creates an [AirportNotFoundException] with a [message].
  AirportNotFoundException(this.message);

  @override
  final String message;

  @override
  dynamic get invalidValue => null;

  @override
  String? get name => null;

  @override
  String toString() => 'AirportNotFoundException: $message';
}

import 'dart:math';

import 'package:timezone/timezone.dart' as tz;

/// Morocco made +01:00 its standard on 28 October 2018 and shifts backwards for
/// Ramadan. From then on, the tz database's compatibility format flags the
/// standard as DST and the shift as standard.
bool _hasInvertedFlag(tz.Location location, int at) =>
    (location.name == 'Africa/Casablanca' ||
        location.name == 'Africa/El_Aaiun') &&
    at >= DateTime.utc(2018, 10, 28).millisecondsSinceEpoch;

/// Whether [local] is shifted from its zone's standard offset at that moment.
/// Close to the rule of airport-data-js, which has no DST flag to go by:
///
/// 1. In a year whose offset changes, the tz database's DST flag decides, except
///    where it is inverted.
/// 2. Otherwise the lower of the January and July offsets is the standard.
/// 3. An offset carried over from a constant previous year is the old standard
///    (Moscow until October 2014), and a new offset that holds until the next
///    year, and through it, is the new standard (Moscow after October 2014,
///    Turkey after September 2016, Morocco after October 2026).
bool isDaylightSaving(tz.Location location, tz.TZDateTime local) {
  final at = local.millisecondsSinceEpoch;
  final year = local.year;
  int offsetAt(int ms) => location.timeZone(ms).offset.inSeconds;
  int ms(int year, int month, int day) =>
      DateTime.utc(year, month, day).millisecondsSinceEpoch;
  int standardOf(int year) =>
      min(offsetAt(ms(year, 1, 15)), offsetAt(ms(year, 7, 15)));

  /// The 1st and 15th of each month, without 1 January, whose local date can
  /// still be in the previous year.
  Iterable<int> samples(int year) sync* {
    for (var month = 1; month <= 12; month++) {
      if (month > 1) yield ms(year, month, 1);
      yield ms(year, month, 15);
    }
  }

  /// The offset of a whole year, or null if it changes.
  int? constantOffset(int year) {
    const noon = 12 * Duration.millisecondsPerHour;
    final first = offsetAt(ms(year, 1, 1) + noon);
    return offsetAt(ms(year, 12, 31) + noon) == first &&
            samples(year).every((t) => offsetAt(t) == first)
        ? first
        : null;
  }

  final offset = offsetAt(at);
  if (location.timeZone(at).isDst &&
      !_hasInvertedFlag(location, at) &&
      constantOffset(year) == null) {
    return true;
  }

  final standard = standardOf(year);
  if (offset == standard) return false;

  if (constantOffset(year - 1) == offset &&
      samples(year).every((t) => t >= at || offsetAt(t) == offset)) {
    return false;
  }

  if (samples(year).every((t) => t <= at || offsetAt(t) == offset)) {
    if (offset < standard) return standardOf(year + 1) != offset;
    return offsetAt(ms(year + 1, 1, 15)) != offset ||
        offsetAt(ms(year + 1, 7, 15)) != offset;
  }
  return true;
}

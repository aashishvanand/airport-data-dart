import 'package:timezone/timezone.dart' as tz;

/// Whether daylight saving time is in effect at [local].
///
/// This is the tz database's own flag, except for Morocco. Its standard has been
/// +01:00 since 28 October 2018, with a shift back to +00:00 for Ramadan, and the
/// database's compatibility format flags those the wrong way round.
bool isDaylightSaving(tz.Location location, tz.TZDateTime local) {
  final isMorocco =
      location.name == 'Africa/Casablanca' ||
      location.name == 'Africa/El_Aaiun';
  if (!isMorocco || local.isBefore(DateTime.utc(2018, 10, 28))) {
    return local.timeZone.isDst;
  }
  // The Ramadan shift lasts about five weeks. A +00:00 that is still in place
  // after 60 days is a new standard, as from late 2026.
  final later = local.add(const Duration(days: 60));
  return local.timeZoneOffset < later.timeZoneOffset;
}

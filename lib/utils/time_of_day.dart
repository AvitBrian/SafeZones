/// Kigali is UTC+2 all year, with no daylight saving time.
const Duration kigaliOffset = Duration(hours: 2);

/// Kigali's clock at [instant] (default: now), whatever the phone's time
/// zone. The prediction service picks time-of-day windows in Kigali time, so
/// the app must too. Read its hour and date; don't compare it with other
/// times, as it is shifted from the real instant.
DateTime kigaliTime([DateTime? instant]) =>
    (instant ?? DateTime.now()).toUtc().add(kigaliOffset);

/// Must match the `timeOfDay` values the prediction service writes; pass a
/// [kigaliTime].
String timeOfDayFor(DateTime dateTime) {
  final hour = dateTime.hour;
  if (hour >= 5 && hour < 12) {
    return 'morning';
  } else if (hour >= 12 && hour < 17) {
    return 'afternoon';
  } else if (hour >= 17 && hour < 21) {
    return 'evening';
  } else {
    return 'night';
  }
}

String timeOfDayHours(DateTime dateTime) => switch (timeOfDayFor(dateTime)) {
      'morning' => '05:00-12:00',
      'afternoon' => '12:00-17:00',
      'evening' => '17:00-21:00',
      _ => '21:00-05:00',
    };

/// Must match the `timeOfDay` values the prediction service writes.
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

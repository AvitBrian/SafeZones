import 'package:flutter_test/flutter_test.dart';
import 'package:safezones/utils/time_of_day.dart';

void main() {
  test('maps hours to the buckets used by flags and predictions', () {
    String at(int hour) => timeOfDayFor(DateTime(2025, 1, 1, hour));
    expect(at(4), 'night');
    expect(at(5), 'morning');
    expect(at(11), 'morning');
    expect(at(12), 'afternoon');
    expect(at(16), 'afternoon');
    expect(at(17), 'evening');
    expect(at(20), 'evening');
    expect(at(21), 'night');
    expect(at(0), 'night');
  });

  group('kigaliTime', () {
    test('is UTC+2, whatever the phone\'s time zone', () {
      final instant = DateTime.utc(2025, 1, 1, 22, 30);
      for (final given in [instant, instant.toLocal()]) {
        final kigali = kigaliTime(given);
        expect(kigali.year, 2025);
        expect(kigali.month, 1);
        expect(kigali.day, 2);
        expect(kigali.hour, 0);
        expect(kigali.minute, 30);
      }
    });

    test('picks the window from the hour in Kigali', () {
      // 10:00 UTC is noon in Kigali; 03:00 UTC is 05:00.
      expect(
        timeOfDayFor(kigaliTime(DateTime.utc(2025, 6, 1, 10))),
        'afternoon',
      );
      expect(timeOfDayFor(kigaliTime(DateTime.utc(2025, 6, 1, 3))), 'morning');
      expect(
        timeOfDayFor(kigaliTime(DateTime.utc(2025, 6, 1, 2, 59))),
        'night',
      );
      expect(
        timeOfDayHours(kigaliTime(DateTime.utc(2025, 6, 1, 16))),
        '17:00-21:00',
      );
    });

    test('defaults to now', () {
      final expected = DateTime.now().toUtc().add(kigaliOffset);
      expect(
        kigaliTime().difference(expected).inSeconds.abs(),
        lessThanOrEqualTo(1),
      );
    });
  });
}

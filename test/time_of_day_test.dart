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
}

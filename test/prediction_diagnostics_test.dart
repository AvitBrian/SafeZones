import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/prediction_diagnostics.dart';
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/utils/time_of_day.dart';

const LatLng kigali = LatLng(-1.9441, 30.0619);

Zone prediction(
  String id, {
  String? source = Zone.modelSource,
  String? window,
  DateTime? expiresAt,
}) => Zone(
  id: id,
  center: kigali,
  type: ZoneType.flag,
  userId: Zone.aiUserId,
  source: source,
  timeOfDay: window,
  expiresAt: expiresAt,
);

void main() {
  test('sorts loaded zones the way the map decides what to show', () {
    final now = DateTime.utc(2026, 12, 6, 18); // 20:00 in Kigali: evening
    final window = timeOfDayFor(kigaliTime(now));
    final otherWindow = window == 'morning' ? 'night' : 'morning';
    final zones = [
      Zone(
        id: 'f1',
        center: kigali,
        type: ZoneType.flag,
        userId: 'u',
        createdAt: DateTime(2026, 11, 1),
      ),
      Zone(
        id: 'f2',
        center: kigali,
        type: ZoneType.flag,
        userId: 'u',
        createdAt: DateTime(2026, 12, 1),
      ),
      Zone(id: 'cluster', center: kigali, type: ZoneType.dangerZone),
      prediction('now', window: window),
      prediction('later', window: otherWindow),
      prediction('gone', expiresAt: now.subtract(const Duration(hours: 1))),
      prediction('old', source: null),
    ];

    final counts = PredictionDiagnostics.of(zones, now);
    expect(counts.userFlags, 2);
    expect(counts.newestFlag, DateTime(2026, 12, 1));
    expect(counts.current, 1);
    expect(counts.otherTimes, 1);
    expect(counts.expired, 1);
    expect(counts.oldFormat, 1);
    expect(counts.predictions, 4);
  });

  test('no zones, no predictions', () {
    final counts = PredictionDiagnostics.of(const [], DateTime(2026));
    expect(counts.predictions, 0);
    expect(counts.newestFlag, isNull);
  });
}

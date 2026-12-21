import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/models/zone_queries.dart';

Zone flagFrom(DateTime? createdAt) => Zone(
  id: 'f',
  center: const LatLng(-1.9441, 30.0619),
  type: ZoneType.flag,
  userId: 'u',
  createdAt: createdAt,
);

void main() {
  final now = DateTime(2026, 12, 6, 20);

  test('only flags from the chosen period are recent', () {
    expect(
      ZoneQueries.isRecentFlag(flagFrom(DateTime(2026, 12, 1)), now, 7),
      isTrue,
    );
    expect(
      ZoneQueries.isRecentFlag(flagFrom(DateTime(2026, 11, 20)), now, 7),
      isFalse,
    );
    expect(
      ZoneQueries.isRecentFlag(flagFrom(DateTime(2026, 11, 20)), now, 30),
      isTrue,
    );
    expect(
      ZoneQueries.isRecentFlag(flagFrom(DateTime(2026, 9, 1)), now, 30),
      isFalse,
    );
  });

  test('a flag still waiting for its server time counts as new', () {
    expect(ZoneQueries.isRecentFlag(flagFrom(null), now, 7), isTrue);
  });
}

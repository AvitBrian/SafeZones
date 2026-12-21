import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:safezones/models/nearby_places.dart';
import 'package:safezones/services/overpass_places_source.dart';

List<Map<String, dynamic>> fixtureElements() {
  final data = json.decode(
    File('test/fixtures/overpass_nearby.json').readAsStringSync(),
  );
  return List<Map<String, dynamic>>.from(
    (data['elements'] as List).map((e) => Map<String, dynamic>.from(e)),
  );
}

class FakeOverpass {
  int calls = 0;
  bool fail = false;

  Future<List<Map<String, dynamic>>?> fetch(String query) async {
    calls++;
    return fail ? null : fixtureElements();
  }
}

void main() {
  test('points in the same cell share one request', () async {
    final overpass = FakeOverpass();
    final source = OverpassPlacesSource(fetch: overpass.fetch);

    final first = await source.getNearbyPlaces(
      latitude: -1.9441,
      longitude: 30.0619,
    );
    final second = await source.getNearbyPlaces(
      latitude: -1.9442,
      longitude: 30.0620,
    );
    expect(overpass.calls, 1);
    // Distances are measured from each point, not from the cell.
    expect(first.policeDistance, isNot(second.policeDistance));

    await source.getNearbyPlaces(latitude: -1.9600, longitude: 30.0619);
    expect(overpass.calls, 2);
  });

  test('cached results expire after 30 minutes', () async {
    final overpass = FakeOverpass();
    var now = DateTime(2025, 4, 1, 12);
    final source = OverpassPlacesSource(fetch: overpass.fetch, now: () => now);

    await source.getNearbyPlaces(latitude: -1.9441, longitude: 30.0619);
    now = now.add(const Duration(minutes: 29));
    await source.getNearbyPlaces(latitude: -1.9441, longitude: 30.0619);
    expect(overpass.calls, 1);

    now = now.add(const Duration(minutes: 2));
    await source.getNearbyPlaces(latitude: -1.9441, longitude: 30.0619);
    expect(overpass.calls, 2);
  });

  test('a failure gives the failed values and is not cached', () async {
    final overpass = FakeOverpass()..fail = true;
    final source = OverpassPlacesSource(fetch: overpass.fetch);

    final places = await source.getNearbyPlaces(
      latitude: -1.9441,
      longitude: 30.0619,
    );
    expect(places.failed, isTrue);
    expect(places.policeDistance, NearbyPlaces.failedValue);
    expect(places.roadType, isNull);

    overpass.fail = false;
    final retry = await source.getNearbyPlaces(
      latitude: -1.9441,
      longitude: 30.0619,
    );
    expect(retry.failed, isFalse);
    expect(overpass.calls, 2);
  });
}

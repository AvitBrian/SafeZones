import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:safezones/models/nearby_places.dart';
import 'package:safezones/services/overpass_places_source.dart';
import 'package:safezones/services/places_cache.dart';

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
  test('one query covers places, buildings and roads', () {
    final query = OverpassPlacesSource.buildQuery(-1.9441, 30.0619);
    expect(query, contains('[out:json][timeout:25]'));
    expect(query, contains('nwr["amenity"="police"](around:5000,'));
    expect(query, contains(r'nwr["amenity"~"^(hospital|clinic)$"]'));
    expect(query, contains('nwr["building"](around:250,'));
    expect(query, contains('out center;'));
    // Roads come separately with their geometry, from the whole cell.
    expect(query, contains('way["highway"](around:130,'));
    expect(query, contains('out tags geom;'));
    expect(query, contains('-1.944100,30.061900'));
  });

  test('cache key rounds the position to a 0.001 degree cell', () {
    expect(PlacesCache.keyFor(-1.94412, 30.06188), '-1.944,30.062');
    expect(PlacesCache.keyFor(-1.94449, 30.06151), '-1.944,30.062');
    expect(PlacesCache.cellCenter('-1.944,30.062'), [-1.944, 30.062]);
  });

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

  test('the cache keeps at most 20 cells', () async {
    final overpass = FakeOverpass();
    final source = OverpassPlacesSource(fetch: overpass.fetch);
    for (var i = 0; i < 21; i++) {
      await source.getNearbyPlaces(latitude: -1.9 - i * 0.01, longitude: 30.06);
    }
    expect(overpass.calls, 21);
    // The first cell was dropped, so it is fetched again.
    await source.getNearbyPlaces(latitude: -1.9, longitude: 30.06);
    expect(overpass.calls, 22);
  });
}

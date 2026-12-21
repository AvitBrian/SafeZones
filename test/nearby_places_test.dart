import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/nearby_places.dart';

const LatLng kigali = LatLng(-1.9441, 30.0619);

/// Each place sits due north of [kigali] at a known distance.
List<Map<String, dynamic>> fixtureElements() {
  final data = json.decode(
    File('test/fixtures/overpass_nearby.json').readAsStringSync(),
  );
  return List<Map<String, dynamic>>.from(
    (data['elements'] as List).map((e) => Map<String, dynamic>.from(e)),
  );
}

void main() {
  group('NearbyPlaces.fromElements', () {
    final places = NearbyPlaces.fromElements(fixtureElements(), kigali);

    test('takes the nearest place of each kind, in metres', () {
      expect(places.failed, isFalse);
      expect(places.policeDistance, closeTo(300, 2)); // 300 m beats 900 m
      expect(places.hospitalDistance, closeTo(800, 2)); // clinic beats 1.2 km
      expect(places.buildingDistance, closeTo(15, 1)); // 15 m beats 60 m
      expect(places.busStationDistance, closeTo(400, 2));
      expect(places.marketDistance, closeTo(2000, 5));
    });

    test('takes the road type from the nearest road within 50 m', () {
      // Roads at 30 m (residential), 45 m (primary) and 80 m (trunk). The
      // bus stop is a highway node and the pedestrian market area has no
      // road geometry, so neither counts as a road.
      expect(places.roadType, 'residential');
    });
  });

  group('sentinels', () {
    test('nothing in range gives 5000 m and an unclassified road', () {
      final places = NearbyPlaces.fromElements(const [], kigali);
      expect(places.failed, isFalse);
      expect(places.policeDistance, NearbyPlaces.noResult);
      expect(places.hospitalDistance, NearbyPlaces.noResult);
      expect(places.buildingDistance, NearbyPlaces.noResult);
      expect(places.roadType, 'unclassified');
      expect(NearbyPlaces.noResult, 5000.0);
    });

    test('a failed lookup gives 0.0 everywhere and no road type', () {
      final places = NearbyPlaces.failed();
      expect(places.failed, isTrue);
      expect(places.policeDistance, NearbyPlaces.failedValue);
      expect(places.hospitalDistance, 0.0);
      expect(places.buildingDistance, 0.0);
      expect(places.marketDistance, 0.0);
      expect(places.busStationDistance, 0.0);
      expect(places.roadType, isNull);
    });
  });
}

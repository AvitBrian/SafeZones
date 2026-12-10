import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/nearby_places.dart';

const LatLng kigali = LatLng(-1.9441, 30.0619);

/// Each place sits due north of [kigali] at a known distance.
List<Map<String, dynamic>> fixtureElements() {
  final data = json.decode(
      File('test/fixtures/overpass_nearby.json').readAsStringSync());
  return List<Map<String, dynamic>>.from(
      (data['elements'] as List).map((e) => Map<String, dynamic>.from(e)));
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

    test('a road further than 50 m is not the flag\'s road', () {
      final farRoadOnly = fixtureElements()
          .where((e) => e['geometry'] == null || e['id'] == 398)
          .toList();
      expect(NearbyPlaces.fromElements(farRoadOnly, kigali).roadType,
          'unclassified');
    });

    test('a market area tagged as a road does not set the road type', () {
      final marketOnly =
          fixtureElements().where((e) => e['id'] == 99).toList();
      final places = NearbyPlaces.fromElements(marketOnly, kigali);
      expect(places.roadType, 'unclassified');
      expect(places.marketDistance, closeTo(2500, 5));
    });

    test('ignores elements without tags or coordinates', () {
      // The untagged node 5 m away and the police relation without a
      // centre do not count.
      expect(places.buildingDistance, greaterThan(10));
      expect(places.policeDistance, greaterThan(250));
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

    test('markets and bus stations fall back to the Kigali lists', () {
      final places = NearbyPlaces.fromElements(const [], kigali);
      expect(places.marketDistance, lessThan(NearbyPlaces.noResult));
      expect(places.busStationDistance, lessThan(NearbyPlaces.noResult));
      expect(places.marketDistance, greaterThan(0));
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

  group('elementPoint', () {
    test('uses lat/lon for nodes and the centre for ways', () {
      expect(
          NearbyPlaces.elementPoint(
              {'type': 'node', 'lat': -1.9, 'lon': 30.1}),
          const LatLng(-1.9, 30.1));
      expect(
          NearbyPlaces.elementPoint({
            'type': 'way',
            'center': {'lat': -1.95, 'lon': 30},
          }),
          const LatLng(-1.95, 30.0));
      expect(NearbyPlaces.elementPoint({'type': 'relation'}), isNull);
    });
  });
}

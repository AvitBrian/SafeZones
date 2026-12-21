import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/nearby_places.dart';
import 'package:safezones/services/google_places_source.dart';
import 'package:safezones/services/nearby_places_source.dart';

const LatLng kigali = LatLng(-1.9441, 30.0619);

String policeFixture() =>
    File('test/fixtures/google_nearby_police.json').readAsStringSync();

class FakeOsm implements NearbyPlacesSource {
  @override
  Future<NearbyPlaces> getNearbyPlaces({
    required double latitude,
    required double longitude,
  }) async {
    return const NearbyPlaces(
      policeDistance: 111,
      hospitalDistance: 222,
      buildingDistance: 15,
      marketDistance: 2000,
      busStationDistance: 400,
      roadType: 'residential',
    );
  }
}

const Map<String, dynamic> builtInPolice = {
  'type': 'node',
  'lat': -1.9500,
  'lon': 30.0619,
  'tags': {'amenity': 'police', 'name': 'Built-in police'},
};
const Map<String, dynamic> builtInCamera = {
  'type': 'node',
  'lat': -1.9450,
  'lon': 30.0619,
  'tags': {'highway': 'speed_camera'},
};

void main() {
  group('parse', () {
    test('reads places as police nodes, skipping those without a location', () {
      final places = GooglePlacesSource.parse(
        json.decode(policeFixture()),
        'police',
      )!;
      expect(places, hasLength(2));
      expect(places.first['tags'], {
        'amenity': 'police',
        'name': 'Station de Police Kimihurura',
      });
      expect(
        NearbyPlaces.fromElements(places, kigali).policeDistance,
        closeTo(352, 2),
      );
    });
  });

  group('getNearbyPlaces', () {
    late int requests;
    late List<http.Request> sent;

    GooglePlacesSource source(String apiKey, int status) {
      requests = 0;
      sent = [];
      final client = MockClient((request) async {
        requests++;
        sent.add(request);
        if (status != 200) return http.Response('', status);
        final type = (json.decode(request.body)['includedTypes'] as List).first;
        return http.Response(type == 'police' ? policeFixture() : '{}', 200);
      });
      return GooglePlacesSource(
        apiKey: apiKey,
        client: client,
        osm: FakeOsm(),
        builtIn: (_) async => [builtInPolice, builtInCamera],
      );
    }

    test(
      'police and hospital from Google, the rest from OpenStreetMap',
      () async {
        final places = await source('test-key', 200).getNearbyPlaces(
          latitude: kigali.latitude,
          longitude: kigali.longitude,
        );
        expect(places.policeDistance, closeTo(352, 2));
        expect(places.hospitalDistance, NearbyPlaces.noResult);
        expect(places.buildingDistance, 15);
        expect(places.roadType, 'residential');
        expect(requests, 2);
        final request = sent.first;
        expect(request.url.toString(), GooglePlacesSource.url);
        expect(request.headers['X-Goog-Api-Key'], 'test-key');
        expect(
          request.headers['X-Goog-FieldMask'],
          'places.displayName,places.location',
        );
        expect(json.decode(request.body)['rankPreference'], 'DISTANCE');
      },
    );

    test('a failed request falls back to the built-in list', () async {
      final places = await source(
        'test-key',
        403,
      ).getNearbyPlaces(latitude: kigali.latitude, longitude: kigali.longitude);
      expect(places.policeDistance, closeTo(656, 3));
      expect(places.hospitalDistance, NearbyPlaces.noResult);
      expect(places.buildingDistance, 15);
    });
  });
}

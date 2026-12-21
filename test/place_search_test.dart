import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/map/zone_map_items.dart';
import 'package:safezones/models/place.dart';
import 'package:safezones/services/place_search.dart';

/// A Nominatim result shaped like a search for "Kimihurura".
Map<String, dynamic> kimihurura({Object? geojson}) => {
  'lat': '-1.9536',
  'lon': '30.0927',
  'name': 'Kimihurura',
  'display_name': 'Kimihurura, Gasabo, Kigali, Rwanda',
  'boundingbox': ['-1.9660', '-1.9420', '30.0800', '30.1050'],
  'geojson':
      geojson ??
      {
        'type': 'Polygon',
        'coordinates': [
          [
            [30.08, -1.966],
            [30.105, -1.966],
            [30.105, -1.942],
            [30.08, -1.966],
          ],
        ],
      },
};

void main() {
  group('Place', () {
    test('reads the centre, box and outline of a Nominatim result', () {
      final place = Place.fromNominatim(kimihurura());
      expect(place.name, 'Kimihurura');
      expect(place.center, const LatLng(-1.9536, 30.0927));
      expect(place.southWest, const LatLng(-1.966, 30.08));
      expect(place.northEast, const LatLng(-1.942, 30.105));
      expect(place.outlines.single.first, const LatLng(-1.966, 30.08));
      expect(ZoneMapItems.placeOutlines(place), hasLength(1));
    });

    test('a multipolygon gives one outline per part; a point gives none', () {
      final ring = [
        [30.0, -1.9],
        [30.1, -1.9],
        [30.1, -1.8],
        [30.0, -1.9],
      ];
      final multi = Place.fromNominatim(
        kimihurura(
          geojson: {
            'type': 'MultiPolygon',
            'coordinates': [
              [ring],
              [ring],
            ],
          },
        ),
      );
      expect(multi.outlines, hasLength(2));
      final point = Place.fromNominatim(
        kimihurura(
          geojson: {
            'type': 'Point',
            'coordinates': [30.09, -1.95],
          },
        ),
      );
      expect(point.outlines, isEmpty);
    });

    test('the zoom fits a neighbourhood and stays within 11 to 17', () {
      final place = Place.fromNominatim(kimihurura());
      expect(place.zoom, inInclusiveRange(13.5, 15));
      const tiny = Place(
        name: 'x',
        address: 'x',
        center: LatLng(-1.95, 30.09),
        southWest: LatLng(-1.95, 30.09),
        northEast: LatLng(-1.95, 30.09),
      );
      expect(tiny.zoom, 17);
    });
  });

  group('PlaceSearch', () {
    const photon = {
      'features': [
        {
          'geometry': {
            'coordinates': [30.0927, -1.9536],
          },
          'properties': {
            'name': 'Kimihurura',
            'osm_type': 'R',
            'osm_id': 123,
            'city': 'Kigali',
            'country': 'Rwanda',
            'countrycode': 'RW',
            'extent': [30.08, -1.942, 30.105, -1.966],
          },
        },
        {'geometry': null, 'properties': {}},
        // Outside Rwanda: dropped.
        {
          'geometry': {
            'coordinates': [29.23, -1.68],
          },
          'properties': {'name': 'Goma', 'countrycode': 'CD'},
        },
      ],
    };

    test('suggests places as the user types, near the user first', () async {
      late http.Request sent;
      final search = PlaceSearch(
        client: MockClient((request) async {
          sent = request;
          return http.Response(jsonEncode(photon), 200);
        }),
      );
      final found = await search.suggest(
        'Kimihu',
        near: const LatLng(-1.95, 30.06),
      );
      expect(found!.single.name, 'Kimihurura');
      expect(found.single.detail, 'Kigali, Rwanda');
      expect(sent.url.host, 'photon.komoot.io');
      expect(sent.url.queryParameters['lat'], '-1.9500');
      // Rwanda only, for now.
      expect(sent.url.queryParameters['bbox'], PlaceSearch.rwandaBox);
      expect(sent.headers['User-Agent'], contains('SafeZones'));
    });

    test('a picked place gets its outline from Nominatim', () async {
      final requests = <Uri>[];
      final search = PlaceSearch(
        client: MockClient((request) async {
          requests.add(request.url);
          return request.url.host == 'photon.komoot.io'
              ? http.Response(jsonEncode(photon), 200)
              : http.Response(jsonEncode([kimihurura()]), 200);
        }),
      );
      final suggestion = (await search.suggest('Kimihurura'))!.single;
      final place = (await search.details(suggestion))!;
      expect(requests.last.queryParameters['osm_ids'], 'R123');
      expect(place.outlines, hasLength(1));
    });

    test('without the outline the place keeps its box', () async {
      final search = PlaceSearch(
        client: MockClient(
          (request) async => request.url.host == 'photon.komoot.io'
              ? http.Response(jsonEncode(photon), 200)
              : http.Response('', 503),
        ),
      );
      final place = (await search.details(
        (await search.suggest('Kimihurura'))!.single,
      ))!;
      expect(place.outlines, isEmpty);
      expect(place.southWest, const LatLng(-1.966, 30.08));
      expect(place.northEast, const LatLng(-1.942, 30.105));
    });

    test('a failed search is null', () async {
      final search = PlaceSearch(
        client: MockClient((_) async => http.Response('', 503)),
      );
      expect(await search.suggest('x'), isNull);
    });

    test(
      'when Photon stops answering, a submitted search asks Nominatim',
      () async {
        final hosts = <String>[];
        final search = PlaceSearch(
          client: MockClient((request) async {
            hosts.add(request.url.host);
            return request.url.host == 'photon.komoot.io'
                ? http.Response('', 503)
                : http.Response(
                    jsonEncode([
                      {...kimihurura(), 'osm_type': 'relation', 'osm_id': 123},
                    ]),
                    200,
                  );
          }),
        );
        // Typing never reaches Nominatim, as its policy asks.
        expect(await search.suggest('Kimihu'), isNull);
        expect(search.typingPaused, isTrue);
        final found = (await search.suggest(
          'Kimihurura',
          typed: false,
        ))!.single;
        expect(found.name, 'Kimihurura');
        expect(found.detail, 'Gasabo, Kigali, Rwanda');
        expect(found.osmType, 'R');
        expect(found.toPlace().southWest, const LatLng(-1.966, 30.08));
        // Photon is skipped while paused.
        expect(hosts, ['photon.komoot.io', 'nominatim.openstreetmap.org']);
      },
    );

    test('Geoapify answers first, so Google is not asked', () async {
      final hosts = <String>[];
      final search = PlaceSearch(
        googleKey: 'g',
        geoapifyKey: 'a',
        client: MockClient((request) async {
          hosts.add(request.url.host);
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'name': 'Kimironko',
                  'address_line2': 'Kigali, Rwanda',
                  'lat': -1.9426,
                  'lon': 30.1382,
                  'bbox': {
                    'lon1': 30.13,
                    'lat1': -1.95,
                    'lon2': 30.15,
                    'lat2': -1.93,
                  },
                  'datasource': {
                    'raw': {'osm_type': 'n', 'osm_id': 317754058},
                  },
                },
              ],
            }),
            200,
          );
        }),
      );
      final found = (await search.suggest('Kimir'))!.single;
      expect(found.source, 'geoapify');
      expect(found.osmType, 'N');
      expect(found.osmId, 317754058);
      expect(found.toPlace().southWest, const LatLng(-1.95, 30.13));
      expect(hosts, ['api.geoapify.com']);
    });

    test(
      'Google is the last resort; its pick gets a location and box',
      () async {
        final sent = <http.Request>[];
        final search = PlaceSearch(
          googleKey: 'g',
          client: MockClient((request) async {
            sent.add(request);
            if (request.url.host == 'photon.komoot.io') {
              return http.Response('', 503);
            }
            if (request.url.path.endsWith(':autocomplete')) {
              return http.Response(
                jsonEncode({
                  'suggestions': [
                    {
                      'placePrediction': {
                        'placeId': 'abc',
                        'text': {'text': 'Kimironko, Kigali, Rwanda'},
                        'structuredFormat': {
                          'mainText': {'text': 'Kimironko'},
                          'secondaryText': {'text': 'Kigali, Rwanda'},
                        },
                      },
                    },
                  ],
                }),
                200,
              );
            }
            return http.Response(
              jsonEncode({
                'location': {'latitude': -1.9426, 'longitude': 30.1382},
                'viewport': {
                  'low': {'latitude': -1.95, 'longitude': 30.13},
                  'high': {'latitude': -1.93, 'longitude': 30.15},
                },
              }),
              200,
            );
          }),
        );
        final found = (await search.suggest(
          'Kimir',
          near: const LatLng(-1.95, 30.06),
        ))!.single;
        expect(found.name, 'Kimironko');
        expect(found.source, 'google');
        final autocomplete = sent.firstWhere(
          (r) => r.url.path.endsWith(':autocomplete'),
        );
        final body = jsonDecode(autocomplete.body) as Map;
        expect(body['includedRegionCodes'], ['rw']);
        final place = (await search.details(found))!;
        expect(place.center, const LatLng(-1.9426, 30.1382));
        expect(place.northEast, const LatLng(-1.93, 30.15));
        // The pick ends the search's billing session.
        expect(sent.last.url.path, '/v1/places/abc');
        expect(
          sent.last.url.queryParameters['sessionToken'],
          body['sessionToken'],
        );
        expect(sent.last.headers['X-Goog-FieldMask'], 'location,viewport');
      },
    );
  });
}

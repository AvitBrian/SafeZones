import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/services/route_service.dart';

const from = LatLng(-1.9441, 30.0619);
const to = LatLng(-1.9500, 30.0700);

void main() {
  test('decodes the encoded polyline format', () {
    final points = RouteService.decode('_p~iF~ps|U_ulLnnqC_mqNvxq`@');
    expect(points.map((p) => [p.latitude, p.longitude]), [
      [38.5, -120.2],
      [40.7, -120.95],
      [43.252, -126.453],
    ]);
  });

  test('uses Google when it answers', () async {
    final hosts = <String>[];
    final route = await RouteService(
        apiKey: 'k',
        client: MockClient((request) async {
          hosts.add(request.url.host);
          expect(json.decode(request.body)['travelMode'], 'WALK');
          return http.Response(
              json.encode({
                'routes': [
                  {
                    'distanceMeters': 1200,
                    'duration': '900s',
                    'polyline': {'encodedPolyline': '_p~iF~ps|U_ulLnnqC'}
                  }
                ]
              }),
              200);
        })).walk(from, to);
    expect(hosts, ['routes.googleapis.com']);
    expect(route!.points, hasLength(2));
    expect(route.metres, 1200);
    expect(route.minutes, 15);
  });

  test('falls back to the OpenStreetMap foot router', () async {
    final hosts = <String>[];
    final route = await RouteService(
        apiKey: 'k',
        client: MockClient((request) async {
          hosts.add(request.url.host);
          if (request.url.host == 'routes.googleapis.com') {
            return http.Response('', 403);
          }
          return http.Response(
              json.encode({
                'routes': [
                  {'geometry': '_p~iF~ps|U', 'distance': 640.5, 'duration': 470.2}
                ]
              }),
              200);
        })).walk(from, to);
    expect(hosts, ['routes.googleapis.com', 'routing.openstreetmap.de']);
    expect(route!.metres, 640.5);
    expect(route.seconds, 470);
  });

  test('null when neither answers', () async {
    final route = await RouteService(
            apiKey: '',
            client: MockClient((_) async => http.Response('', 500)))
        .walk(from, to);
    expect(route, isNull);
  });
}

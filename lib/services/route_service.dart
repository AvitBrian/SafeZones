import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' show LatLng;

import '../utils/app_config.dart';

class WalkingRoute {
  final List<LatLng> points;
  final double metres;
  final int seconds;

  const WalkingRoute(this.points, this.metres, this.seconds);

  int get minutes => (seconds / 60).ceil();
}

/// Walking directions from Google's Routes API, or the OpenStreetMap foot
/// router when Google fails.
class RouteService {
  static const String googleUrl =
      'https://routes.googleapis.com/directions/v2:computeRoutes';
  static const String osmUrl =
      'https://routing.openstreetmap.de/routed-foot/route/v1/foot';

  final http.Client _client;
  final String apiKey;

  RouteService({http.Client? client, String? apiKey})
    : _client = client ?? http.Client(),
      apiKey = apiKey ?? AppConfig.googlePlacesApiKey;

  Future<WalkingRoute?> walk(LatLng from, LatLng to) async =>
      await _google(from, to) ?? await _osm(from, to);

  Future<WalkingRoute?> _google(LatLng from, LatLng to) async {
    if (apiKey.isEmpty) return null;
    Map<String, dynamic> spot(LatLng p) => {
      'location': {
        'latLng': {'latitude': p.latitude, 'longitude': p.longitude},
      },
    };
    try {
      final response = await _client
          .post(
            Uri.parse(googleUrl),
            headers: {
              ...AppConfig.googleHeaders(apiKey),
              'Content-Type': 'application/json',
              'X-Goog-FieldMask':
                  'routes.distanceMeters,routes.duration,'
                  'routes.polyline.encodedPolyline',
            },
            body: json.encode({
              'origin': spot(from),
              'destination': spot(to),
              'travelMode': 'WALK',
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        debugPrint('Google route ${response.statusCode}: ${response.body}');
        return null;
      }
      final route = (json.decode(response.body)['routes'] as List?)?.first;
      final line = route?['polyline']?['encodedPolyline'];
      if (line is! String) return null;
      return WalkingRoute(
        decode(line),
        (route['distanceMeters'] as num? ?? 0).toDouble(),
        int.tryParse('${route['duration']}'.replaceAll('s', '')) ?? 0,
      );
    } catch (e) {
      debugPrint('Google route failed: $e');
      return null;
    }
  }

  Future<WalkingRoute?> _osm(LatLng from, LatLng to) async {
    final url =
        '$osmUrl/${from.longitude},${from.latitude};'
        '${to.longitude},${to.latitude}?overview=full&geometries=polyline';
    try {
      final response = await _client
          .get(Uri.parse(url), headers: AppConfig.identifyHeaders)
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final route = (json.decode(response.body)['routes'] as List?)?.first;
      if (route?['geometry'] is! String) return null;
      return WalkingRoute(
        decode(route['geometry']),
        (route['distance'] as num).toDouble(),
        (route['duration'] as num).round(),
      );
    } catch (e) {
      debugPrint('OpenStreetMap route failed: $e');
      return null;
    }
  }

  /// Google's encoded polyline format, which OSRM also uses.
  static List<LatLng> decode(String encoded) {
    final points = <LatLng>[];
    var index = 0, lat = 0, lng = 0;
    int next() {
      var shift = 0, result = 0, byte = 0;
      do {
        byte = encoded.codeUnitAt(index++) - 63;
        result |= (byte & 0x1f) << shift;
        shift += 5;
      } while (byte >= 0x20);
      // Not ~(result >> 1): on the web, bitwise results are unsigned, so
      // negative steps would come out as huge numbers.
      return (result & 1) != 0 ? -(result >> 1) - 1 : result >> 1;
    }

    while (index < encoded.length) {
      lat += next();
      lng += next();
      points.add(LatLng(lat / 1e5, lng / 1e5));
    }
    return points;
  }
}

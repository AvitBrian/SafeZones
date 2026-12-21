import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' show LatLng;

import '../models/nearby_places.dart';
import '../utils/app_config.dart';
import 'hazard_source.dart';
import 'nearby_places_source.dart';
import 'overpass_places_source.dart';
import 'places_cache.dart';

/// Police and hospitals from Google Places, or the built-in list when Google
/// fails; buildings, roads and markets from OpenStreetMap.
class GooglePlacesSource implements NearbyPlacesSource {
  static const String url =
      'https://places.googleapis.com/v1/places:searchNearby';
  static const double radiusMeters = 5000;

  final String apiKey;
  final http.Client _client;
  final NearbyPlacesSource _osm;
  final SafePlacesLoad _builtIn;
  final PlacesCache<List<Map<String, dynamic>>> _cache;

  GooglePlacesSource({
    String? apiKey,
    http.Client? client,
    NearbyPlacesSource? osm,
    SafePlacesLoad? builtIn,
    DateTime Function()? now,
  }) : apiKey = apiKey ?? AppConfig.googlePlacesApiKey,
       _client = client ?? http.Client(),
       _osm = osm ?? OverpassPlacesSource(now: now),
       _builtIn = builtIn ?? HazardSource.bundledSafePlaces,
       _cache = PlacesCache(
         lifetime: const Duration(hours: 12),
         maxEntries: 40,
         now: now,
       );

  @override
  Future<NearbyPlaces> getNearbyPlaces({
    required double latitude,
    required double longitude,
  }) async {
    final at = LatLng(latitude, longitude);
    final (osm, safe) = await (
      _osm.getNearbyPlaces(latitude: latitude, longitude: longitude),
      safePlaces(at),
    ).wait;
    if (safe == null) return osm;
    final near = NearbyPlaces.fromElements(safe, at);
    return osm.withFacilities(
      policeDistance: near.policeDistance,
      hospitalDistance: near.hospitalDistance,
    );
  }

  /// Google's police and hospitals, each replaced by the built-in ones when
  /// its lookup fails, plus the built-in cameras and fire stations.
  Future<List<Map<String, dynamic>>?> safePlaces(LatLng at) async {
    final (police, hospitals, builtIn) = await (
      _nearby('police', at),
      _nearby('hospital', at),
      _builtIn(at),
    ).wait;
    if (builtIn == null) {
      if (police == null || hospitals == null) return null;
      return [...police, ...hospitals];
    }
    // A built-in place is dropped when Google answered for its kind.
    bool replaced(Map<String, dynamic> e) {
      final tags = e['tags'] as Map? ?? const {};
      final kind = tags['amenity'] ?? tags['healthcare'];
      if (kind == 'police') return police != null;
      if (kind == 'hospital' || kind == 'clinic') return hospitals != null;
      return false;
    }

    return [...?police, ...?hospitals, ...builtIn.where((e) => !replaced(e))];
  }

  /// Cached per 0.01° cell (about 1 km) for 12 hours to spare the quota.
  Future<List<Map<String, dynamic>>?> _nearby(String type, LatLng at) async {
    if (apiKey.isEmpty) return null;
    final cell =
        '${at.latitude.toStringAsFixed(2)},${at.longitude.toStringAsFixed(2)}';
    final cached = _cache.get('$type@$cell');
    if (cached != null) return cached;
    final center = PlacesCache.cellCenter(cell);
    try {
      final response = await _client
          .post(
            Uri.parse(url),
            headers: {
              ...AppConfig.googleHeaders(apiKey),
              'Content-Type': 'application/json',
              'X-Goog-FieldMask': 'places.displayName,places.location',
            },
            body: json.encode({
              'includedTypes': [type],
              'maxResultCount': 20,
              'rankPreference': 'DISTANCE',
              'locationRestriction': {
                'circle': {
                  'center': {'latitude': center[0], 'longitude': center[1]},
                  'radius': radiusMeters,
                },
              },
            }),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        debugPrint(
          'Google Places ${response.statusCode} for $type: '
          '${response.body}',
        );
        return null;
      }
      final places = parse(json.decode(response.body), type);
      if (places != null) _cache.put('$type@$cell', places);
      return places;
    } catch (e) {
      debugPrint('Google Places failed for $type: $e');
      return null;
    }
  }

  /// As OpenStreetMap nodes tagged `amenity=<type>`, so the map and the
  /// distances read both sources the same way.
  static List<Map<String, dynamic>>? parse(dynamic data, String type) {
    if (data is! Map) return null;
    final places = data['places'];
    return [
      for (final p in places is List ? places : const [])
        if (p is Map &&
            p['location'] is Map &&
            p['location']['latitude'] is num &&
            p['location']['longitude'] is num)
          {
            'type': 'node',
            'lat': (p['location']['latitude'] as num).toDouble(),
            'lon': (p['location']['longitude'] as num).toDouble(),
            'tags': {
              'amenity': type,
              if (p['displayName'] is Map && p['displayName']['text'] != null)
                'name': p['displayName']['text'].toString(),
            },
          },
    ];
  }
}

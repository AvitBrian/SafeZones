import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../models/nearby_places.dart';
import 'nearby_places_source.dart';
import 'osm_service.dart';
import 'places_cache.dart';

/// The elements, or null when the request failed.
typedef OverpassFetch = Future<List<Map<String, dynamic>>?> Function(
  String query,
);

/// One Overpass query per 0.001° cell (about 110 m) per 30 minutes.
class OverpassPlacesSource implements NearbyPlacesSource {
  static const int placeRadiusMeters = 5000;

  /// Smaller, as buildings are numerous.
  static const int buildingRadiusMeters = 250;

  /// The 50 m road limit plus up to 80 m from a flag to its cell centre.
  static const int roadSearchRadiusMeters = 130;

  final OverpassFetch _fetch;
  final PlacesCache<List<Map<String, dynamic>>> _cache;

  OverpassPlacesSource({
    OsmService? osmService,
    OverpassFetch? fetch,
    DateTime Function()? now,
  }) : _fetch = fetch ?? (osmService ?? OsmService()).queryOverpass,
       _cache = PlacesCache(now: now);

  static String buildQuery(double latitude, double longitude) {
    final at = '${latitude.toStringAsFixed(6)},${longitude.toStringAsFixed(6)}';
    const places = placeRadiusMeters;
    return """
      [out:json][timeout:25];
      (
        nwr["amenity"="police"](around:$places,$at);
        nwr["amenity"~"^(hospital|clinic)\$"](around:$places,$at);
        nwr["healthcare"~"^(hospital|clinic)\$"](around:$places,$at);
        nwr["amenity"="marketplace"](around:$places,$at);
        nwr["shop"="supermarket"](around:$places,$at);
        nwr["amenity"="bus_station"](around:$places,$at);
        node["highway"="bus_stop"](around:$places,$at);
        nwr["building"](around:$buildingRadiusMeters,$at);
      );
      out center;
      way["highway"](around:$roadSearchRadiusMeters,$at);
      out tags geom;
    """;
  }

  @override
  Future<NearbyPlaces> getNearbyPlaces({
    required double latitude,
    required double longitude,
  }) async {
    final key = PlacesCache.keyFor(latitude, longitude);
    var elements = _cache.get(key);

    if (elements == null) {
      // Query around the cell centre so every point in the cell is covered
      // the same way; distances are still measured from the real point.
      final center = PlacesCache.cellCenter(key);
      elements = await _fetch(buildQuery(center[0], center[1]));
      if (elements == null) {
        debugPrint('Nearby places unavailable');
        return NearbyPlaces.failed();
      }
      _cache.put(key, elements);
    }

    return NearbyPlaces.fromElements(elements, LatLng(latitude, longitude));
  }
}

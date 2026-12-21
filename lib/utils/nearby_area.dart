import 'package:latlong2/latlong.dart' show LatLng;

import '../models/zone_model.dart';

class NearbyArea {
  /// The latitude band around [center]: Firestore can only bound latitude.
  static ({double minLat, double maxLat}) latitudeBand(
    LatLng center,
    double radiusKm,
  ) {
    const kmPerDegreeLat = 111.32;
    final dLat = radiusKm / kmPerDegreeLat;
    return (minLat: center.latitude - dLat, maxLat: center.latitude + dLat);
  }

  /// Great-circle distance, so the box's corners are excluded.
  static bool isWithinRadius(Zone zone, LatLng center, double radiusKm) {
    return Zone.calculateDistance(center, zone.center) <= radiusKm * 1000;
  }
}

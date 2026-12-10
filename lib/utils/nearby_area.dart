import 'dart:math';
import 'package:latlong2/latlong.dart' show LatLng;
import '../models/zone_model.dart';

typedef GeoBox = ({
  double minLat,
  double maxLat,
  double minLng,
  double maxLng,
});

class NearbyArea {
  static GeoBox boundingBox(LatLng center, double radiusKm) {
    const kmPerDegreeLat = 111.32;
    final dLat = radiusKm / kmPerDegreeLat;
    final cosLat = cos(center.latitude * pi / 180).abs();
    // Near the poles a degree of longitude is tiny; cover all longitudes.
    final dLng = cosLat < 0.01 ? 180.0 : radiusKm / (kmPerDegreeLat * cosLat);
    return (
      minLat: max(-90.0, center.latitude - dLat),
      maxLat: min(90.0, center.latitude + dLat),
      minLng: center.longitude - dLng,
      maxLng: center.longitude + dLng,
    );
  }

  /// Great-circle distance, so the box's corners are excluded.
  static bool isWithinRadius(Zone zone, LatLng center, double radiusKm) {
    return Zone.calculateDistance(center, zone.center) <= radiusKm * 1000;
  }
}

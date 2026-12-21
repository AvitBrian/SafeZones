import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/utils/nearby_area.dart';

// The search area used by FirestoreService.fetchFlaggedZones.
void main() {
  const kigali = LatLng(-1.9441, 30.0619);

  group('boundingBox', () {
    test('covers the radius in both directions', () {
      final box = NearbyArea.boundingBox(kigali, 5);
      // 5 km is about 0.0449 degrees of latitude.
      expect(box.maxLat - kigali.latitude, closeTo(0.0449, 0.0005));
      expect(kigali.latitude - box.minLat, closeTo(0.0449, 0.0005));
      // Near the equator a degree of longitude is almost as long.
      expect(box.maxLng - kigali.longitude, closeTo(0.0450, 0.0005));
    });

    test('widens the longitude range away from the equator', () {
      final box = NearbyArea.boundingBox(const LatLng(60, 10), 5);
      expect(box.maxLng - 10, closeTo(0.0898, 0.001));
    });

    test('clamps latitude at the poles', () {
      final box = NearbyArea.boundingBox(const LatLng(89.99, 0), 50);
      expect(box.maxLat, 90);
    });
  });

  group('isWithinRadius', () {
    Zone at(double lat, double lng) =>
        Zone(id: 'z', center: LatLng(lat, lng), type: ZoneType.flag);

    test('keeps zones inside the circle', () {
      expect(
        NearbyArea.isWithinRadius(
          at(kigali.latitude + 0.03, kigali.longitude),
          kigali,
          5,
        ),
        isTrue,
      );
    });

    test('drops the corners of the box and far-away longitudes', () {
      final box = NearbyArea.boundingBox(kigali, 5);
      // The corner of the box is about 7 km away.
      expect(
        NearbyArea.isWithinRadius(at(box.maxLat, box.maxLng), kigali, 5),
        isFalse,
      );
      // Same latitude, other side of the world: inside the latitude band
      // the query reads, but must not be shown as nearby.
      expect(
        NearbyArea.isWithinRadius(
          at(kigali.latitude, kigali.longitude - 100),
          kigali,
          5,
        ),
        isFalse,
      );
    });
  });
}

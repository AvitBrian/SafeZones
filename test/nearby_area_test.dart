import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/utils/nearby_area.dart';

// The search area used by FirestoreService.fetchFlaggedZones.
void main() {
  const kigali = LatLng(-1.9441, 30.0619);

  group('isWithinRadius', () {
    Zone at(double lat, double lng) =>
        Zone(id: 'z', center: LatLng(lat, lng), type: ZoneType.flag);

    test('drops the corners of the box and far-away longitudes', () {
      final band = NearbyArea.latitudeBand(kigali, 5);
      // The corner of the 5 km box is about 7 km away.
      expect(
        NearbyArea.isWithinRadius(
          at(band.maxLat, kigali.longitude + 0.045),
          kigali,
          5,
        ),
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

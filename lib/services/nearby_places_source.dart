import '../models/nearby_places.dart';

/// Distances in metres: 5000 means none in range, 0.0 that the lookup failed.
abstract class NearbyPlacesSource {
  /// Never throws: a failed lookup gives [NearbyPlaces.failed] values.
  Future<NearbyPlaces> getNearbyPlaces({
    required double latitude,
    required double longitude,
  });
}

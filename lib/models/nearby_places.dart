import 'package:latlong2/latlong.dart' show LatLng, Distance, LengthUnit;

import '../utils/line_distance.dart';
import '../utils/locations.dart';

/// Metres. The prediction service reads [noResult] as "nothing in range"
/// and [failedValue] as "lookup failed".
class NearbyPlaces {
  static const double noResult = 5000.0;
  static const double failedValue = 0.0;

  static const double roadMaxDistance = 50;

  static const Distance _distance = Distance(roundResult: false);

  final double policeDistance;
  final double hospitalDistance;
  final double buildingDistance;
  final double marketDistance;
  final double busStationDistance;

  /// OSM `highway` value; 'unclassified' when none is near, null on failure.
  final String? roadType;

  /// OSM lookup failed; buildings only come from OSM, so their check is
  /// skipped.
  final bool failed;

  const NearbyPlaces({
    required this.policeDistance,
    required this.hospitalDistance,
    required this.buildingDistance,
    required this.marketDistance,
    required this.busStationDistance,
    this.roadType,
    this.failed = false,
  });

  factory NearbyPlaces.failed() {
    return const NearbyPlaces(
      policeDistance: failedValue,
      hospitalDistance: failedValue,
      buildingDistance: failedValue,
      marketDistance: failedValue,
      busStationDistance: failedValue,
      failed: true,
    );
  }

  NearbyPlaces withFacilities({
    required double policeDistance,
    required double hospitalDistance,
  }) {
    return NearbyPlaces(
      policeDistance: policeDistance,
      hospitalDistance: hospitalDistance,
      buildingDistance: buildingDistance,
      marketDistance: marketDistance,
      busStationDistance: busStationDistance,
      roadType: roadType,
      failed: failed,
    );
  }

  /// Roads (`out tags geom`) are measured to the line itself. Markets and
  /// bus stations fall back to the Kigali lists in `utils/locations.dart`.
  factory NearbyPlaces.fromElements(
    List<Map<String, dynamic>> elements,
    LatLng origin,
  ) {
    double? police, hospital, building, market, busStation;
    String? roadType;
    double roadDistance = double.infinity;

    double? closer(double? current, double distance) =>
        current == null || distance < current ? distance : current;

    for (final element in elements) {
      final tags = element['tags'];
      if (tags is! Map) continue;

      final geometry = element['geometry'];
      if (geometry is List) {
        if (element['type'] == 'way' && tags['highway'] != null) {
          final distance = distanceToPolyline(origin, geometry);
          if (distance <= roadMaxDistance && distance < roadDistance) {
            roadDistance = distance;
            roadType = tags['highway'].toString();
          }
        }
        continue;
      }

      final point = elementPoint(element);
      if (point == null) continue;
      final distance = _distance.as(LengthUnit.Meter, origin, point);

      final amenity = tags['amenity'];
      final healthcare = tags['healthcare'];
      if (amenity == 'police') police = closer(police, distance);
      if (amenity == 'hospital' ||
          amenity == 'clinic' ||
          healthcare == 'hospital' ||
          healthcare == 'clinic') {
        hospital = closer(hospital, distance);
      }
      if (amenity == 'marketplace' || tags['shop'] == 'supermarket') {
        market = closer(market, distance);
      }
      if (amenity == 'bus_station' || tags['highway'] == 'bus_stop') {
        busStation = closer(busStation, distance);
      }
      if (tags['building'] != null) building = closer(building, distance);
    }

    return NearbyPlaces(
      policeDistance: police ?? noResult,
      hospitalDistance: hospital ?? noResult,
      buildingDistance: building ?? noResult,
      marketDistance: market ?? fallbackDistance(Locations.markets, origin),
      busStationDistance:
          busStation ?? fallbackDistance(Locations.busStations, origin),
      roadType: roadType ?? 'unclassified',
    );
  }

  static LatLng? elementPoint(Map<String, dynamic> element) {
    final center = element['center'];
    final source = center is Map ? center : element;
    final lat = source['lat'];
    final lon = source['lon'];
    if (lat is num && lon is num) return LatLng(lat.toDouble(), lon.toDouble());
    return null;
  }

  static double fallbackDistance(List<List<double>> places, LatLng origin) {
    double? nearest;
    for (final coords in places) {
      final distance = _distance.as(
        LengthUnit.Meter,
        origin,
        LatLng(coords[0], coords[1]),
      );
      if (nearest == null || distance < nearest) nearest = distance;
    }
    return nearest ?? noResult;
  }
}

import 'package:latlong2/latlong.dart' show LatLng;

import 'zone_model.dart';

class ZoneQueries {
  /// A just-raised flag has no server time yet and counts as new.
  static bool isRecentFlag(Zone zone, DateTime now, int maxAgeDays) {
    final created = zone.createdAt;
    return created == null ||
        now.difference(created) <= Duration(days: maxAgeDays);
  }

  static List<Zone> visibleZones(
    List<Zone> zones, {
    required bool showAiPredictions,
    DateTime? now,
  }) {
    final time = now ?? DateTime.now();
    return zones.where((zone) {
      if (!zone.isAiPrediction) return true;
      if (!showAiPredictions) return false;
      return zone.isValidAt(time);
    }).toList();
  }

  static List<Zone> rankByDistance(List<Zone> zones, LatLng position) {
    final ranked = List<Zone>.from(zones);
    ranked.sort(
      (a, b) =>
          a.edgeDistanceFrom(position).compareTo(b.edgeDistanceFrom(position)),
    );
    return ranked;
  }

  /// The one rule for the alert badge, the alert list and the carousel.
  static List<Zone> zonesWithinAlertRadius(
    List<Zone> zones,
    LatLng position,
    double alertRadius,
  ) {
    return rankByDistance(
      zones.where((z) => z.edgeDistanceFrom(position) <= alertRadius).toList(),
      position,
    );
  }

  /// Measured to the zone's edge, so a large zone is close once its border is.
  static ({Zone zone, double edgeDistance, bool inside})? closestZone(
    List<Zone> zones,
    LatLng position,
  ) {
    Zone? closest;
    double closestEdge = double.infinity;
    bool inside = false;
    for (final zone in zones) {
      final distance = Zone.calculateDistance(position, zone.center);
      final edge = distance - zone.radius;
      if (zone.radius > 0 && distance < zone.radius) inside = true;
      if (edge < closestEdge) {
        closestEdge = edge;
        closest = zone;
      }
    }
    if (closest == null) return null;
    return (zone: closest, edgeDistance: closestEdge, inside: inside);
  }
}

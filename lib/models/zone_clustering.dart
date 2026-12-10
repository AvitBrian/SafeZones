import 'dart:math';
import 'package:latlong2/latlong.dart' show LatLng;
import 'zone_model.dart';

class ZoneClustering {
  /// Every group of at least 5 flags within 150 m becomes one zone. A flag
  /// joins at most one group, so `count` is distinct flags.
  static List<Zone> perform(List<Zone> zones) {
    final clusters = <Zone>[];
    final flaggedLocations = zones.map((zone) => zone.center).toList();
    final assigned = <int>{};

    for (var i = 0; i < flaggedLocations.length; i++) {
      if (assigned.contains(i)) continue;
      final nearbyFlags = <Zone>[];
      final nearbyIndexes = <int>[];

      for (var j = 0; j < zones.length; j++) {
        if (assigned.contains(j)) continue;
        if (Zone.calculateDistance(flaggedLocations[i], zones[j].center) <=
            150) {
          nearbyFlags.add(zones[j]);
          nearbyIndexes.add(j);
        }
      }

      if (nearbyFlags.length >= 5) {
        assigned.addAll(nearbyIndexes);
        double maxDistance = 0;
        for (var j = 0; j < nearbyFlags.length; j++) {
          for (var k = j + 1; k < nearbyFlags.length; k++) {
            maxDistance = max(
                maxDistance,
                Zone.calculateDistance(
                    nearbyFlags[j].center, nearbyFlags[k].center));
          }
        }

        double radius = (maxDistance / 2).clamp(40.0, 500.0);

        Zone dangerZone = Zone.dangerZone(
          'danger_${DateTime.now().millisecondsSinceEpoch}_$i',
          Zone.calculateCenter(nearbyFlags.map((z) => z.center).toList()),
          nearbyFlags,
        );

        dangerZone = Zone(
          id: dangerZone.id,
          center: dangerZone.center,
          type: ZoneType.dangerZone,
          radius: radius,
          dangerLevel: dangerZone.dangerLevel,
          count: nearbyFlags.length,
        );

        for (var existingZone in clusters) {
          if (existingZone.overlapsWith(dangerZone)) {
            dangerZone = combineZones(existingZone, dangerZone);
            clusters.remove(existingZone);
            break;
          }
        }
        clusters.add(dangerZone);
      }
    }

    return clusters;
  }

  static Zone combineZones(Zone a, Zone b) {
    return Zone(
      id: 'merged_${a.id}_${b.id}',
      center: LatLng(
        (a.center.latitude * a.count + b.center.latitude * b.count) /
            (a.count + b.count),
        (a.center.longitude * a.count + b.center.longitude * b.count) /
            (a.count + b.count),
      ),
      radius: max(a.radius, b.radius),
      dangerLevel: (a.dangerLevel + b.dangerLevel).toDouble().clamp(0.1, 1.0),
      type: ZoneType.dangerZone,
      count: a.count + b.count,
      upVotes: 0,
      downVotes: 0,
      voteIds: {},
    );
  }
}

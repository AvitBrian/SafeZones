import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:latlong2/latlong.dart' show LatLng;

/// Metres from [origin] to an Overpass `geometry` polyline. The flat
/// projection is accurate to under a metre at the 50-150 m used here.
double distanceToPolyline(LatLng origin, List geometry) {
  const metersPerDegreeLat = 110574.0;
  final metersPerDegreeLon =
      111320.0 * math.cos(origin.latitude * math.pi / 180);

  final points = <Offset>[];
  for (final point in geometry) {
    if (point is! Map) continue;
    final lat = point['lat'];
    final lon = point['lon'];
    if (lat is! num || lon is! num) continue;
    points.add(
      Offset(
        (lon.toDouble() - origin.longitude) * metersPerDegreeLon,
        (lat.toDouble() - origin.latitude) * metersPerDegreeLat,
      ),
    );
  }
  if (points.isEmpty) return double.infinity;
  if (points.length == 1) return points.first.distance;

  var best = double.infinity;
  for (var i = 0; i + 1 < points.length; i++) {
    final a = points[i];
    final ab = points[i + 1] - a;
    final lengthSquared = ab.dx * ab.dx + ab.dy * ab.dy;
    final double t = lengthSquared == 0
        ? 0.0
        : (-(a.dx * ab.dx + a.dy * ab.dy) / lengthSquared)
              .clamp(0.0, 1.0)
              .toDouble();
    best = math.min(best, (a + ab * t).distance);
  }
  return best;
}

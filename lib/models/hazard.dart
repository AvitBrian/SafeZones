import 'dart:collection';
import 'dart:math' as math;

import 'package:latlong2/latlong.dart' show LatLng;

import 'zone_model.dart';

/// Hazards first, then safety places; [isSafetyPlace] relies on this order.
enum HazardKind {
  road,
  bus,
  steep,
  water,
  wild,
  camera,
  police,
  cctv,
  health,
  fire;

  bool get isSafetyPlace => index >= camera.index;
}

/// Worked out from map data rather than user reports.
class Hazard {
  final HazardKind kind;
  final LatLng center;

  /// Metres; 0 draws only the marker.
  final double radius;
  final String title;
  final String reason;

  /// Crash likelihood of a road spot; 0 for other kinds.
  final double score;

  const Hazard(
    this.kind,
    this.center,
    this.radius,
    this.title,
    this.reason, {
    this.score = 0,
  });

  String get id =>
      'hazard_${kind.name}_${center.latitude.toStringAsFixed(5)}'
      '_${center.longitude.toStringAsFixed(5)}';
}

class HazardRules {
  /// Metres.
  static const double searchRadius = 5000;

  /// Caps per kind so the map stays calm.
  static const Map<HazardKind, int> maxPerKind = {
    HazardKind.road: 5,
    HazardKind.bus: 3,
    HazardKind.steep: 4,
    HazardKind.water: 4,
    HazardKind.wild: 3,
    HazardKind.camera: 8,
    HazardKind.police: 6,
    HazardKind.cctv: 10,
    HazardKind.health: 6,
    HazardKind.fire: 3,
  };

  static const double mergeDistance = 250;

  /// Drops controlled junctions so only busy, uncontrolled ones are shown.
  static const double roadMinScore = 2.5;

  /// Averaged over [gridSpacing] x 2.
  static const double steepDegrees = 15;

  /// Metres between elevation samples.
  static const double gridSpacing = 250;

  static const _majorRoads = {'motorway', 'trunk', 'primary', 'secondary'};

  /// [clinicsKnown] false skips the "no clinic" note when clinics weren't
  /// queried.
  static List<Hazard> fromElements(
    List<Map<String, dynamic>> elements,
    LatLng at, {
    bool clinicsKnown = true,
  }) {
    final nodes = <int, LatLng>{};
    final roadsAtNode = <int, Set<String>>{};
    final fastAtNode = <int>{};
    final features = _RoadFeatures();
    final found = <Hazard>[];
    var clinics = 0;

    for (final e in elements) {
      if (e['type'] == 'node' && e['lat'] is num && e['lon'] is num) {
        final point = LatLng(
          (e['lat'] as num).toDouble(),
          (e['lon'] as num).toDouble(),
        );
        if (e['id'] is num) nodes[(e['id'] as num).toInt()] = point;
        final highway = (e['tags'] as Map?)?['highway'];
        if (highway == 'crossing') features.crossings.add(point);
        if (highway == 'traffic_signals') features.signals.add(point);
        if ((e['tags'] as Map?)?['man_made'] == 'surveillance') {
          found.add(
            Hazard(
              HazardKind.cctv,
              point,
              0,
              'CCTV camera',
              'A security camera watches this spot.',
            ),
          );
        }
        if (highway == 'speed_camera') {
          features.cameras.add(point);
          final limit = (e['tags'] as Map?)?['maxspeed'];
          found.add(
            Hazard(
              HazardKind.camera,
              point,
              0,
              'Speed camera',
              limit == null
                  ? 'Speed is checked here. Keep to the limit.'
                  : 'Speed is checked here: the limit is $limit km/h.',
            ),
          );
        }
      }
    }
    for (final e in elements) {
      final tags = Map<String, dynamic>.from(e['tags'] as Map? ?? const {});
      final name = (tags['name:en'] ?? tags['name'])?.toString();
      final highway = tags['highway']?.toString();

      if (e['type'] == 'way' && _majorRoads.contains(highway)) {
        final ids = [
          for (final n in (e['nodes'] as List? ?? const []))
            if (n is num) n.toInt(),
        ];
        if (tags['junction'] == 'roundabout') {
          final points = [
            for (final id in ids)
              if (nodes[id] != null) nodes[id]!,
          ];
          if (points.isNotEmpty) {
            found.add(
              features.spot(
                _mean(points),
                50,
                2.0,
                name == null ? 'Roundabout' : 'Roundabout: $name',
                'Busy roundabout: watch for cars and motos merging',
                lightsMatter: false,
              ),
            );
          }
        }
        // Consecutive pieces of one road share a key, so only a node where
        // different roads meet becomes a junction.
        final key = name ?? tags['ref']?.toString() ?? highway!;
        for (final id in ids) {
          (roadsAtNode[id] ??= SplayTreeSet<String>()).add(key);
          if (highway != 'secondary') fastAtNode.add(id);
        }
        continue;
      }

      final point = _point(e);
      final amenity = tags['amenity'] ?? tags['healthcare'];
      if (amenity == 'hospital' || amenity == 'clinic') {
        clinics++;
        if (point != null) {
          found.add(
            Hazard(
              HazardKind.health,
              point,
              0,
              name ?? (amenity == 'hospital' ? 'Hospital' : 'Clinic'),
              'Medical help: go here if you or someone with you is hurt.',
            ),
          );
        }
        continue;
      }
      if (point == null) continue;
      final bounds = _bounds(e);
      final area = bounds == null ? 0.0 : _halfDiagonal(bounds);
      // A large area is marked where it comes closest to the user.
      final near = bounds == null ? point : _clamp(at, bounds);
      double ring(double min, double max) => area.clamp(min, max).toDouble();

      if (tags['amenity'] == 'police') {
        found.add(
          Hazard(
            HazardKind.police,
            point,
            0,
            name ?? 'Police station',
            'Police station: somewhere to go for help.',
          ),
        );
      } else if (tags['amenity'] == 'fire_station') {
        found.add(
          Hazard(
            HazardKind.fire,
            point,
            0,
            name ?? 'Fire station',
            'Fire and rescue station: help in a fire or a crash.',
          ),
        );
      } else if (tags['amenity'] == 'bus_station') {
        found.add(
          features.spot(
            point,
            70,
            2.5,
            name ?? 'Bus park',
            'Bus park: heavy traffic, motos and crowds',
            lightsMatter: false,
            kind: HazardKind.bus,
          ),
        );
      } else if (tags['natural'] == 'cliff') {
        found.add(
          Hazard(
            HazardKind.steep,
            point,
            100,
            'Cliff',
            'Sudden drop: keep away from the edge, especially in the dark.',
          ),
        );
      } else if (tags['natural'] == 'wetland' && area >= 100) {
        found.add(
          Hazard(
            HazardKind.water,
            near,
            ring(150, 600),
            name ?? 'Wetland',
            'Wetland: floods in the rainy season and the ground can be soft.',
          ),
        );
      } else if ((tags['natural'] == 'water' ||
              tags['landuse'] == 'reservoir') &&
          area >= 80) {
        found.add(
          Hazard(
            HazardKind.water,
            near,
            ring(100, 600),
            name ?? 'Open water',
            'Open water: take care near the shore, especially with children.',
          ),
        );
      } else if (tags['waterway'] == 'river') {
        final line = _geometry(e);
        if (line.isEmpty) continue;
        found.add(
          Hazard(
            HazardKind.water,
            _nearest(at, line),
            200,
            name ?? 'River',
            'River: rises fast after heavy rain. Don\'t cross when the water '
            'is high.',
          ),
        );
      } else if (tags['boundary'] == 'national_park' ||
          tags['boundary'] == 'protected_area' ||
          tags['leisure'] == 'nature_reserve') {
        found.add(
          Hazard(
            HazardKind.wild,
            near,
            ring(300, 800),
            name ?? 'Protected area',
            'Protected area with wildlife; help can be far away.',
          ),
        );
      } else if ((tags['landuse'] == 'forest' || tags['natural'] == 'wood') &&
          area >= 300) {
        found.add(
          Hazard(
            HazardKind.wild,
            near,
            ring(300, 800),
            name ?? 'Forest',
            'Forest: few people around and help can be far away, especially '
            'after dark.',
          ),
        );
      }
    }

    roadsAtNode.forEach((id, roads) {
      final point = nodes[id];
      if (roads.length < 2 || point == null) return;
      // More roads, and trunk or primary roads, make a busier junction.
      final base =
          1.0 + 0.5 * (roads.length - 2) + (fastAtNode.contains(id) ? 0.5 : 0);
      found.add(
        features.spot(
          point,
          40,
          base,
          'Junction: ${roads.take(2).join(' and ')}',
          'Main roads meet here',
        ),
      );
    });
    found.removeWhere(
      (h) =>
          (h.kind == HazardKind.road || h.kind == HazardKind.bus) &&
          h.score < roadMinScore,
    );
    if (clinicsKnown && clinics == 0) {
      found.add(
        Hazard(
          HazardKind.wild,
          at,
          0,
          'No clinic within 5 km',
          'The nearest hospital or clinic is more than 5 km away. Know how '
              'you would get help.',
        ),
      );
    }
    return nearestFirst(found, at);
  }

  /// Row by row from south to north, each row west to east.
  static List<LatLng> grid(LatLng at) {
    final n = (searchRadius / gridSpacing).ceil();
    const dLat = gridSpacing / 111195.0;
    final dLon = dLat / math.cos(at.latitude * math.pi / 180);
    return [
      for (var i = -n; i <= n; i++)
        for (var j = -n; j <= n; j++)
          LatLng(at.latitude + i * dLat, at.longitude + j * dLon),
    ];
  }

  /// One hazard per group of touching steep points, placed at the point
  /// nearest the user. [elevations] follow [grid], null where unknown.
  static List<Hazard> steepGround(LatLng at, List<double?> elevations) {
    final points = grid(at);
    // Points per row and per column; cell i * width + j is row i, column j.
    final width = 2 * (searchRadius / gridSpacing).ceil() + 1;
    if (elevations.length != points.length) return const [];
    double? heightAt(int i, int j) => i < 0 || j < 0 || i >= width || j >= width
        ? null
        : elevations[i * width + j];

    final slope = <int, double>{};
    for (var i = 0; i < width; i++) {
      for (var j = 0; j < width; j++) {
        final east = heightAt(i, j + 1), west = heightAt(i, j - 1);
        final north = heightAt(i + 1, j), south = heightAt(i - 1, j);
        if (east == null || west == null || north == null || south == null) {
          continue;
        }
        final gx = (east - west) / (2 * gridSpacing);
        final gy = (north - south) / (2 * gridSpacing);
        final degrees = math.atan(math.sqrt(gx * gx + gy * gy)) * 180 / math.pi;
        if (degrees >= steepDegrees) slope[i * width + j] = degrees;
      }
    }

    // Squared grid steps from the user, who is at the middle point.
    int away(int cell) =>
        math.pow(cell ~/ width - width ~/ 2, 2).toInt() +
        math.pow(cell % width - width ~/ 2, 2).toInt();

    final found = <Hazard>[];
    final seen = <int>{};
    for (final start in slope.keys) {
      if (!seen.add(start)) continue;
      var steepest = slope[start]!, nearest = start, size = 0;
      final queue = [start];
      while (queue.isNotEmpty) {
        final cell = queue.removeLast();
        size++;
        steepest = math.max(steepest, slope[cell]!);
        if (away(cell) < away(nearest)) nearest = cell;
        final j = cell % width;
        for (final next in [
          if (j + 1 < width) cell + 1,
          if (j > 0) cell - 1,
          cell + width,
          cell - width,
        ]) {
          if (slope.containsKey(next) && seen.add(next)) queue.add(next);
        }
      }
      found.add(
        Hazard(
          HazardKind.steep,
          points[nearest],
          (gridSpacing * math.sqrt(size) / 2)
              .clamp(gridSpacing, 800)
              .toDouble(),
          'Steep ground',
          'Slopes up to about ${steepest.round()}°: landslides and falls are '
              'more likely after heavy rain.',
        ),
      );
    }
    return nearestFirst(found, at);
  }

  /// Highest score first, then nearest; near duplicates of a kind merged.
  static List<Hazard> nearestFirst(List<Hazard> hazards, LatLng at) {
    double away(Hazard h) => Zone.calculateDistance(at, h.center);
    final sorted = hazards.where((h) => away(h) <= searchRadius).toList()
      ..sort(
        (a, b) => a.score != b.score
            ? b.score.compareTo(a.score)
            : away(a).compareTo(away(b)),
      );
    final kept = <Hazard>[];
    for (final hazard in sorted) {
      final same = kept.where((k) => k.kind == hazard.kind);
      if (same.length >= maxPerKind[hazard.kind]!) continue;
      if (same.any(
        (k) => Zone.calculateDistance(k.center, hazard.center) < mergeDistance,
      )) {
        continue;
      }
      kept.add(hazard);
    }
    return kept;
  }

  static LatLng _mean(List<LatLng> points) => LatLng(
    points.map((p) => p.latitude).reduce((a, b) => a + b) / points.length,
    points.map((p) => p.longitude).reduce((a, b) => a + b) / points.length,
  );

  static LatLng? _point(Map<String, dynamic> e) {
    final center = e['center'];
    if (e['lat'] is num && e['lon'] is num) {
      return LatLng((e['lat'] as num).toDouble(), (e['lon'] as num).toDouble());
    }
    if (center is Map && center['lat'] is num && center['lon'] is num) {
      return LatLng(
        (center['lat'] as num).toDouble(),
        (center['lon'] as num).toDouble(),
      );
    }
    final b = _bounds(e);
    if (b != null) return _mean(b);
    final line = _geometry(e);
    return line.isEmpty ? null : line.first;
  }

  /// South-west and north-east corners, from `out bb`.
  static List<LatLng>? _bounds(Map<String, dynamic> e) {
    final b = e['bounds'];
    if (b is! Map) return null;
    final values = [b['minlat'], b['minlon'], b['maxlat'], b['maxlon']];
    if (values.any((v) => v is! num)) return null;
    final v = values.map((x) => (x as num).toDouble()).toList();
    return [LatLng(v[0], v[1]), LatLng(v[2], v[3])];
  }

  static List<LatLng> _geometry(Map<String, dynamic> e) => [
    for (final p in (e['geometry'] as List? ?? const []))
      if (p is Map && p['lat'] is num && p['lon'] is num)
        LatLng((p['lat'] as num).toDouble(), (p['lon'] as num).toDouble()),
  ];

  static double _halfDiagonal(List<LatLng> b) =>
      Zone.calculateDistance(b[0], b[1]) / 2;

  static LatLng _clamp(LatLng at, List<LatLng> b) => LatLng(
    at.latitude.clamp(b[0].latitude, b[1].latitude).toDouble(),
    at.longitude.clamp(b[0].longitude, b[1].longitude).toDouble(),
  );

  static LatLng _nearest(LatLng at, List<LatLng> line) => line.reduce(
    (a, b) =>
        Zone.calculateDistance(at, a) <= Zone.calculateDistance(at, b) ? a : b,
  );
}

class _RoadFeatures {
  final crossings = <LatLng>[];
  final signals = <LatLng>[];
  final cameras = <LatLng>[];

  static bool _near(List<LatLng> points, LatLng at, double metres) =>
      points.any((p) => Zone.calculateDistance(p, at) <= metres);

  /// [lightsMatter] is false for roundabouts and bus parks.
  Hazard spot(
    LatLng point,
    double radius,
    double base,
    String title,
    String what, {
    bool lightsMatter = true,
    HazardKind kind = HazardKind.road,
  }) {
    final noLights = lightsMatter && !_near(signals, point, 40);
    final noCrossing = !_near(crossings, point, 60);
    final camera = _near(cameras, point, 300);
    final score =
        base + (noLights ? 1 : 0) + (noCrossing ? 0.5 : 0) - (camera ? 1 : 0);
    final missing = [
      if (noLights) 'no traffic lights',
      if (noCrossing) 'no marked pedestrian crossing',
    ];
    final reason = StringBuffer(what);
    if (missing.isNotEmpty) {
      reason.write(
        ', with ${missing.join(' and ')}. Crashes are more likely '
        'where traffic and people are not controlled',
      );
    }
    reason.write('.');
    if (camera) reason.write(' A speed camera nearby keeps speeds down.');
    return Hazard(kind, point, radius, title, reason.toString(), score: score);
  }
}

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/map/zone_map_items.dart';
import 'package:safezones/models/hazard.dart';
import 'package:safezones/services/hazard_source.dart';

const LatLng at = LatLng(-1.95, 30.06);

Map<String, dynamic> node(
  int id,
  double dLat,
  double dLon, [
  Map<String, String>? tags,
]) => {
  'type': 'node',
  'id': id,
  'lat': at.latitude + dLat,
  'lon': at.longitude + dLon,
  if (tags != null) 'tags': tags,
};

Map<String, dynamic> road(int id, List<int> nodes, Map<String, String> tags) =>
    {'type': 'way', 'id': id, 'nodes': nodes, 'tags': tags};

const clinic = {
  'type': 'node',
  'id': 99,
  'lat': -1.951,
  'lon': 30.061,
  'tags': {'amenity': 'clinic'},
};

List<Hazard> of(HazardKind kind, List<Hazard> hazards) =>
    hazards.where((h) => h.kind == kind).toList();

/// [HazardRules.grid] elevations of a plane rising northwards at [degrees].
List<double?> plane(double degrees) {
  final w = 2 * (HazardRules.searchRadius / HazardRules.gridSpacing).ceil() + 1;
  final rise = math.tan(degrees * math.pi / 180) * HazardRules.gridSpacing;
  return [for (var k = 0; k < w * w; k++) (k ~/ w) * rise];
}

void main() {
  group('Roads', () {
    /// Two named main roads meeting at node 2 (tagged [at2]), plus [extra].
    List<Hazard> junction(
      List<Map<String, dynamic>> extra, {
      Map<String, String>? at2,
    }) => HazardRules.fromElements([
      node(1, 0.001, 0),
      node(2, 0.002, 0, at2),
      node(3, 0.003, 0),
      node(4, 0.002, 0.001),
      road(10, [1, 2], {'highway': 'primary', 'name': 'KN 3 Rd'}),
      road(11, [2, 3], {'highway': 'primary', 'name': 'KN 3 Rd'}),
      road(12, [2, 4], {'highway': 'secondary', 'name': 'KG 7 Ave'}),
      clinic,
      ...extra,
    ], at);

    test('an uncontrolled junction of main roads is shown', () {
      final roads = of(HazardKind.road, junction(const []));
      expect(roads, hasLength(1));
      expect(roads.single.title, 'Junction: KG 7 Ave and KN 3 Rd');
      expect(roads.single.center, LatLng(at.latitude + 0.002, at.longitude));
      expect(roads.single.reason, contains('no traffic lights'));
      expect(roads.single.score, 3);
    });

    test('traffic lights and a crossing make it safe enough to leave out', () {
      final hazards = junction(
        [
          node(5, 0.0021, 0, {'highway': 'crossing'}),
        ],
        at2: {'highway': 'traffic_signals'},
      );
      expect(of(HazardKind.road, hazards), isEmpty);
    });

    test('pieces of one road are not a junction', () {
      final hazards = HazardRules.fromElements([
        node(1, 0.001, 0),
        node(2, 0.002, 0),
        node(3, 0.003, 0),
        road(10, [1, 2], {'highway': 'trunk'}),
        road(11, [2, 3], {'highway': 'trunk'}),
        clinic,
      ], at);
      expect(of(HazardKind.road, hazards), isEmpty);
    });
  });

  group('Water and wild places', () {
    test('a wetland is marked where it comes closest', () {
      final hazards = HazardRules.fromElements([
        {
          'type': 'way',
          'id': 30,
          'bounds': {
            'minlat': -1.94,
            'minlon': 30.07,
            'maxlat': -1.93,
            'maxlon': 30.08,
          },
          'tags': {'natural': 'wetland'},
        },
        clinic,
      ], at);
      final water = of(HazardKind.water, hazards).single;
      expect(water.center, const LatLng(-1.94, 30.07));
      expect(water.reason, contains('floods'));
    });

    test('no clinic within 5 km is flagged at the user', () {
      final hazards = HazardRules.fromElements(const [], at);
      final wild = of(HazardKind.wild, hazards).single;
      expect(wild.title, 'No clinic within 5 km');
      expect(wild.radius, 0);
      expect(ZoneMapItems.hazardCircles(wild), isEmpty);
    });
  });

  group('Steep ground', () {
    test('a steep slope becomes one hazard with its angle', () {
      final steep = HazardRules.steepGround(at, plane(20));
      expect(steep, hasLength(1));
      expect(steep.single.reason, startsWith('Slopes up to about 20°'));
      expect(steep.single.center, at);
    });
  });

  test('each kind is capped and near duplicates merged', () {
    final many = [
      for (var i = 0; i < 30; i++)
        Hazard(
          HazardKind.road,
          LatLng(at.latitude + i * 0.003, at.longitude),
          100,
          'r$i',
          '',
        ),
      const Hazard(HazardKind.road, LatLng(-1.9501, 30.06), 100, 'dup', ''),
    ];
    final kept = HazardRules.nearestFirst(many, at);
    expect(kept, hasLength(HazardRules.maxPerKind[HazardKind.road]));
    expect(kept.first.title, 'r0');
    expect(kept.map((h) => h.title), isNot(contains('dup')));
  });

  group('HazardSource', () {
    test('steep ground is skipped when elevations fail', () async {
      final source = HazardSource(
        overpass: (_) async => [Map<String, dynamic>.from(clinic)],
        elevation: (_) async => null,
        safePlaces: (_) async => [],
      );
      final lookup = await source.around(at);
      // The clinic shows only as a safe place.
      expect(lookup.hazards.map((h) => h.kind), [HazardKind.health]);
      expect(lookup.failed, {HazardPart.elevation});
    });

    test('a failed map query is named, and no clinic is guessed', () async {
      final source = HazardSource(
        overpass: (_) async => null,
        elevation: (_) async => plane(25),
        safePlaces: (_) async => null,
      );
      final lookup = await source.around(at);
      expect(lookup.failed, {
        HazardPart.safety,
        HazardPart.roads,
        HazardPart.areas,
      });
      expect(lookup.hazards.single.kind, HazardKind.steep);
    });
  });
}

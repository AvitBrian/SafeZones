import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' show LatLng;

import '../models/hazard.dart';
import '../utils/geo.dart';
import 'osm_service.dart';
import 'overpass_places_source.dart' show OverpassFetch;

/// Metres per point (null where unknown), or null when the request failed.
typedef ElevationFetch = Future<List<double?>?> Function(List<LatLng> points);

/// Police, clinics, fire stations and cameras around a point, or null.
typedef SafePlacesLoad = Future<List<Map<String, dynamic>>?> Function(
  LatLng at,
);

enum HazardPart { safety, roads, areas, elevation }

class HazardLookup {
  final List<Hazard> hazards;
  final Set<HazardPart> failed;

  const HazardLookup(this.hazards, this.failed);
}

/// Map hazards from OpenStreetMap, steep ground from Open-Meteo elevations
/// (Copernicus DEM GLO-90).
class HazardSource {
  static const String elevationUrl = 'https://api.open-meteo.com/v1/elevation';

  /// Open-Meteo takes up to 100 points per request.
  static const int elevationBatch = 100;

  final OverpassFetch _overpass;
  final ElevationFetch _elevation;
  final SafePlacesLoad _safePlaces;

  HazardSource({
    OverpassFetch? overpass,
    ElevationFetch? elevation,
    SafePlacesLoad? safePlaces,
  }) : _overpass = overpass ?? OsmService().queryOverpass,
       _elevation = elevation ?? fetchElevations,
       _safePlaces = safePlaces ?? bundledSafePlaces;

  static Future<List<Map<String, dynamic>>>? _bundle;

  /// From assets/data/safe_places.json (built by tool/build_safe_places.py),
  /// as the public map servers are too often busy or down for these.
  static Future<List<Map<String, dynamic>>?> bundledSafePlaces(
    LatLng at,
  ) async {
    try {
      final all = await (_bundle ??= rootBundle
          .loadString('assets/data/safe_places.json')
          .then(
            (text) => [
              for (final e in (json.decode(text) as Map)['elements'] as List)
                Map<String, dynamic>.from(e as Map),
            ],
          ));
      final b = bounds(at);
      bool inside(Object? lat, Object? lon) =>
          lat is num &&
          lon is num &&
          lat >= b[0] &&
          lat <= b[2] &&
          lon >= b[1] &&
          lon <= b[3];
      return [
        for (final e in all)
          if (inside(e['lat'], e['lon']) ||
              inside(
                (e['center'] as Map?)?['lat'],
                (e['center'] as Map?)?['lon'],
              ))
            e,
      ];
    } catch (e) {
      debugPrint('Safe places unavailable: $e');
      return null;
    }
  }

  /// South, west, north and east, [HazardRules.searchRadius] around [at].
  static List<double> bounds(LatLng at) {
    const dLat = HazardRules.searchRadius / metresPerDegree;
    final dLon = dLat / math.cos(at.latitude * math.pi / 180);
    return [
      at.latitude - dLat,
      at.longitude - dLon,
      at.latitude + dLat,
      at.longitude + dLon,
    ];
  }

  /// South,west,north,east. Much cheaper for Overpass than `around`,
  /// especially for large parks and forests.
  static String box(LatLng at) =>
      bounds(at).map((v) => v.toStringAsFixed(5)).join(',');

  /// Road nodes are fetched for junctions, crossings and traffic lights.
  static String roadsQuery(LatLng at) =>
      """
      [out:json][timeout:25][bbox:${box(at)}];
      way["highway"~"^(motorway|trunk|primary|secondary)\$"]->.major;
      .major out body qt;
      node(w.major);
      out qt;
      nwr["natural"="cliff"];
      out tags center qt;
    """;

  static String areasQuery(LatLng at) =>
      """
      [out:json][timeout:25][bbox:${box(at)}];
      (
        nwr["natural"~"^(water|wetland|wood)\$"];
        nwr["landuse"~"^(reservoir|forest)\$"];
        nwr["boundary"~"^(national_park|protected_area)\$"];
        nwr["leisure"="nature_reserve"];
      );
      out tags bb qt;
      way["waterway"="river"];
      out tags geom qt;
    """;

  /// Nearest first. The map queries run one after the other (public Overpass
  /// servers allow few parallel requests); [onMapData] gets their hazards
  /// before the slower elevations.
  Future<HazardLookup> around(
    LatLng at, {
    void Function(List<Hazard>)? onMapData,
  }) async {
    final elevations = _elevation(HazardRules.grid(at));
    List<Hazard> fromMap(
      List<Map<String, dynamic>>? safety, [
      List<Map<String, dynamic>>? roads,
      List<Map<String, dynamic>>? areas,
    ]) => HazardRules.fromElements(
      [...?safety, ...?roads, ...?areas],
      at,
      clinicsKnown: safety != null,
    );
    final safety = await _safePlaces(at);
    if (onMapData != null && safety != null) {
      onMapData(HazardRules.nearestFirst(fromMap(safety), at));
    }
    final roads = await _overpass(roadsQuery(at));
    final areas = await _overpass(areasQuery(at));
    if (onMapData != null && (roads != null || areas != null)) {
      onMapData(HazardRules.nearestFirst(fromMap(safety, roads, areas), at));
    }
    final heights = await elevations;
    final failed = {
      if (safety == null) HazardPart.safety,
      if (roads == null) HazardPart.roads,
      if (areas == null) HazardPart.areas,
      if (heights == null) HazardPart.elevation,
    };
    // Without the safety query the clinics are unknown, so the "no clinic"
    // note is left out rather than guessed.
    final found = [
      ...fromMap(safety, roads, areas),
      if (heights != null) ...HazardRules.steepGround(at, heights),
    ];
    return HazardLookup(HazardRules.nearestFirst(found, at), failed);
  }

  static Future<List<double?>?> fetchElevations(
    List<LatLng> points, {
    http.Client? client,
  }) async {
    final http.Client web = client ?? http.Client();
    Future<List<double?>?> batch(List<LatLng> part) async {
      final uri = Uri.parse(elevationUrl).replace(
        queryParameters: {
          'latitude': part.map((p) => p.latitude.toStringAsFixed(5)).join(','),
          'longitude': part
              .map((p) => p.longitude.toStringAsFixed(5))
              .join(','),
        },
      );
      final response = await web.get(uri).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return null;
      final values = (json.decode(response.body) as Map)['elevation'];
      if (values is! List || values.length != part.length) return null;
      return [for (final v in values) v is num ? v.toDouble() : null];
    }

    try {
      final parts = [
        for (var i = 0; i < points.length; i += elevationBatch)
          points.sublist(i, math.min(i + elevationBatch, points.length)),
      ];
      final all = <double?>[];
      for (var i = 0; i < parts.length; i += 4) {
        final done = await Future.wait(parts.skip(i).take(4).map(batch));
        if (done.any((d) => d == null)) return null;
        for (final d in done) {
          all.addAll(d!);
        }
      }
      return all;
    } catch (e) {
      debugPrint('Elevations unavailable: $e');
      return null;
    } finally {
      if (client == null) web.close();
    }
  }
}

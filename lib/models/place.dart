import 'dart:math' as math;

import 'package:latlong2/latlong.dart' show LatLng;

import '../utils/geo.dart';

class Place {
  final String name;

  final String address;
  final LatLng center;
  final LatLng southWest;
  final LatLng northEast;

  /// Outer rings; empty for a point.
  final List<List<LatLng>> outlines;

  const Place({
    required this.name,
    required this.address,
    required this.center,
    required this.southWest,
    required this.northEast,
    this.outlines = const [],
  });

  /// Longer outlines are thinned evenly.
  static const int maxOutlinePoints = 400;

  factory Place.fromGoogle(PlaceSuggestion picked, Map<String, dynamic> json) {
    LatLng point(Object? p) => p is Map
        ? LatLng(
            (p['latitude'] as num?)?.toDouble() ?? 0,
            (p['longitude'] as num?)?.toDouble() ?? 0,
          )
        : const LatLng(0, 0);
    final center = point(json['location']);
    final view = json['viewport'] as Map?;
    return Place(
      name: picked.name,
      address: picked.detail.isEmpty
          ? picked.name
          : '${picked.name}, ${picked.detail}',
      center: center,
      southWest: view == null ? center : point(view['low']),
      northEast: view == null ? center : point(view['high']),
    );
  }

  /// Nominatim `/search` with `format=jsonv2&polygon_geojson=1`.
  factory Place.fromNominatim(Map<String, dynamic> json) {
    double number(Object? v) => double.parse(v.toString());
    final box = [for (final v in json['boundingbox'] as List) number(v)];
    final address = json['display_name']?.toString() ?? '';
    final name = json['name']?.toString() ?? '';

    List<LatLng> ring(Object? coordinates) {
      final points = [
        for (final p in coordinates is List ? coordinates : const [])
          if (p is List && p.length >= 2 && p[0] is num && p[1] is num)
            LatLng((p[1] as num).toDouble(), (p[0] as num).toDouble()),
      ];
      final step = (points.length / maxOutlinePoints).ceil();
      return step <= 1
          ? points
          : [for (var i = 0; i < points.length; i += step) points[i]];
    }

    final outlines = <List<LatLng>>[];
    final geometry = json['geojson'];
    if (geometry is Map && geometry['coordinates'] is List) {
      final coordinates = geometry['coordinates'] as List;
      if (geometry['type'] == 'Polygon' && coordinates.isNotEmpty) {
        outlines.add(ring(coordinates.first));
      } else if (geometry['type'] == 'MultiPolygon') {
        for (final polygon in coordinates) {
          if (polygon is List && polygon.isNotEmpty) {
            outlines.add(ring(polygon.first));
          }
        }
      }
    }

    return Place(
      name: name.isNotEmpty ? name : address.split(',').first,
      address: address,
      center: LatLng(number(json['lat']), number(json['lon'])),
      // Nominatim's box is [south, north, west, east].
      southWest: LatLng(box[0], box[2]),
      northEast: LatLng(box[1], box[3]),
      outlines: outlines.where((o) => o.length >= 3).toList(),
    );
  }

  /// Fits the place on a ~320 pt wide phone, from 11 (district) to 17
  /// (building).
  double get zoom {
    final cosLat = math.cos(center.latitude * math.pi / 180);
    final span = math.max(
      (northEast.latitude - southWest.latitude) * metresPerDegree,
      (northEast.longitude - southWest.longitude) * metresPerDegree * cosLat,
    );
    if (span < 50) return 17;
    final zoom =
        math.log(metresPerPixelAtZoom0 * cosLat * 320 / span) / math.ln2;
    return zoom.clamp(11, 17).toDouble();
  }
}

class PlaceSuggestion {
  final String name;

  final String detail;

  final LatLng center;

  final String source;

  final String? googleId;

  /// "N", "W" or "R".
  final String osmType;
  final int osmId;

  final List<double>? extent;

  const PlaceSuggestion({
    required this.name,
    required this.detail,
    required this.center,
    required this.osmType,
    required this.osmId,
    this.extent,
    this.source = 'osm',
    this.googleId,
  });

  static PlaceSuggestion? fromGoogle(Map<String, dynamic> suggestion) {
    final p = suggestion['placePrediction'];
    if (p is! Map || p['placeId'] == null) return null;
    String text(Object? part) => (part as Map?)?['text']?.toString() ?? '';
    final format = p['structuredFormat'] as Map?;
    final name = text(format?['mainText']);
    return PlaceSuggestion(
      name: name.isEmpty ? text(p['text']) : name,
      detail: text(format?['secondaryText']),
      center: const LatLng(0, 0),
      osmType: 'N',
      osmId: 0,
      source: 'google',
      googleId: p['placeId'].toString(),
    );
  }

  static PlaceSuggestion? fromGeoapify(Map<String, dynamic> r) {
    final lat = (r['lat'] as num?)?.toDouble();
    final lon = (r['lon'] as num?)?.toDouble();
    final name = (r['name'] ?? r['address_line1'])?.toString() ?? '';
    if (lat == null || lon == null || name.isEmpty) return null;
    final raw = (r['datasource'] as Map?)?['raw'] as Map?;
    final type = raw?['osm_type']?.toString() ?? '';
    final box = r['bbox'] as Map?;
    final e = [
      for (final key in ['lon1', 'lat1', 'lon2', 'lat2'])
        (box?[key] as num?)?.toDouble(),
    ].whereType<double>().toList();
    return PlaceSuggestion(
      name: name,
      detail: r['address_line2']?.toString() ?? '',
      center: LatLng(lat, lon),
      osmType: type.isEmpty ? 'N' : type[0].toUpperCase(),
      osmId: type.isEmpty ? 0 : (raw?['osm_id'] as num?)?.toInt() ?? 0,
      source: 'geoapify',
      extent: e.length < 4
          ? null
          : [
              math.min(e[0], e[2]),
              math.max(e[1], e[3]),
              math.max(e[0], e[2]),
              math.min(e[1], e[3]),
            ],
    );
  }

  static PlaceSuggestion? fromPhoton(Map<String, dynamic> feature) {
    final p = Map<String, dynamic>.from(feature['properties'] as Map? ?? {});
    final point = (feature['geometry'] as Map?)?['coordinates'];
    final name =
        p['name']?.toString() ??
        [p['street'], p['housenumber']].whereType<Object>().join(' ');
    if (name.isEmpty || point is! List || point.length < 2) return null;
    final parts = <String>[];
    for (final key in ['district', 'locality', 'city', 'county', 'country']) {
      final value = p[key]?.toString();
      if (value != null && value != name && !parts.contains(value)) {
        parts.add(value);
      }
    }
    final extent = p['extent'];
    return PlaceSuggestion(
      name: name,
      detail: parts.join(', '),
      center: LatLng(
        (point[1] as num).toDouble(),
        (point[0] as num).toDouble(),
      ),
      osmType: p['osm_type']?.toString() ?? 'N',
      osmId: (p['osm_id'] as num?)?.toInt() ?? 0,
      extent: extent is List && extent.length == 4
          ? [for (final v in extent) (v as num).toDouble()]
          : null,
    );
  }

  static PlaceSuggestion? fromNominatim(Map<String, dynamic> json) {
    final lat = double.tryParse('${json['lat']}');
    final lon = double.tryParse('${json['lon']}');
    final type = json['osm_type']?.toString() ?? '';
    final parts = (json['display_name']?.toString() ?? '').split(', ');
    final given = json['name']?.toString() ?? '';
    final name = given.isNotEmpty ? given : parts.first;
    if (lat == null || lon == null || type.isEmpty || name.isEmpty) return null;
    // Nominatim's box is [south, north, west, east].
    final box = [
      for (final v in json['boundingbox'] as List? ?? const [])
        double.tryParse('$v'),
    ].whereType<double>().toList();
    return PlaceSuggestion(
      name: name,
      detail: (parts.first == name ? parts.skip(1) : parts).join(', '),
      center: LatLng(lat, lon),
      osmType: type[0].toUpperCase(),
      osmId: (json['osm_id'] as num?)?.toInt() ?? 0,
      extent: box.length == 4 ? [box[2], box[1], box[3], box[0]] : null,
    );
  }

  Place toPlace() {
    final e = extent;
    return Place(
      name: name,
      address: detail.isEmpty ? name : '$name, $detail',
      center: center,
      southWest: e == null ? center : LatLng(e[3], e[0]),
      northEast: e == null ? center : LatLng(e[1], e[2]),
    );
  }
}

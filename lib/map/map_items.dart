import 'dart:ui' show Color;
import 'package:latlong2/latlong.dart' show LatLng;

class SafeMapMarker {
  final String id;
  final LatLng point;

  final String iconAsset;

  final double size;

  final String title;
  final String? snippet;

  /// Tap calls the map's `onMarkerTap` instead of showing the popup.
  final bool opensDetails;

  const SafeMapMarker({
    required this.id,
    required this.point,
    required this.iconAsset,
    required this.size,
    required this.title,
    this.snippet,
    this.opensDetails = false,
  });

  SafeMapMarker withDetailsTap() => SafeMapMarker(
        id: id,
        point: point,
        iconAsset: iconAsset,
        size: size,
        title: title,
        snippet: snippet,
        opensDetails: true,
      );

  String get popupText =>
      snippet == null || snippet!.isEmpty ? title : '$title\n$snippet';
}

class SafeMapCircle {
  final String id;
  final LatLng center;
  final double radiusMeters;
  final Color fillColor;
  final Color strokeColor;
  final double strokeWidth;

  const SafeMapCircle({
    required this.id,
    required this.center,
    required this.radiusMeters,
    required this.fillColor,
    required this.strokeColor,
    this.strokeWidth = 2,
  });
}

class SafeMapPolyline {
  final String id;
  final List<LatLng> points;
  final Color color;
  final double width;

  const SafeMapPolyline(
      {required this.id,
      required this.points,
      required this.color,
      this.width = 6});
}

class SafeMapPolygon {
  final String id;
  final List<LatLng> points;
  final Color fillColor;
  final Color strokeColor;
  final double strokeWidth;

  const SafeMapPolygon({
    required this.id,
    required this.points,
    required this.fillColor,
    required this.strokeColor,
    this.strokeWidth = 3,
  });
}

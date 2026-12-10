import 'dart:math' as math;
import 'package:flutter/painting.dart' show Color;
import 'package:latlong2/latlong.dart' show LatLng;
import '../models/hazard.dart';
import '../models/place.dart';
import '../models/zone_model.dart';
import '../services/route_service.dart';
import '../theme/app_colors.dart';
import 'hazard_badges.dart';
import 'map_items.dart';

class ZoneMapItems {
  static const double markerSize = 48;

  static const double userMarkerSize = 56;

  static const Map<String, String> dangerTagToAvatar = {
    'Theft': 'assets/avatars/theft.png',
    'Theft_Near': 'assets/avatars/theft_near.png',
    'Assault': 'assets/avatars/assault.png',
    'Assault_Near': 'assets/avatars/assault_near.png',
    'Accident': 'assets/avatars/accident.png',
    'Accident_Near': 'assets/avatars/accident_near.png',
    'Natural Hazard': 'assets/avatars/hazard.png',
    'Natural Hazard_Near': 'assets/avatars/hazard_near.png',
    'Other': 'assets/avatars/other.png',
    'Other_Near': 'assets/avatars/other_near.png',
    'Prediction': 'assets/avatars/prediction.png',
  };

  static String avatarPathFor(Zone zone, {required bool near}) {
    if (zone.isAiPrediction) {
      return dangerTagToAvatar['Prediction'] ?? 'assets/avatars/prediction.png';
    }
    final key = near ? '${zone.dangerTag}_Near' : '${zone.dangerTag}';
    return dangerTagToAvatar[key] ?? 'assets/avatars/default.png';
  }

  static String markerTitle(Zone zone) {
    if (zone.isAiPrediction) return 'Predicted danger';
    return zone.dangerTag == null ? 'Danger' : 'Danger: ${zone.dangerTag}';
  }

  /// e.g. "62% likelihood, most likely Theft"; null for flags.
  static String? markerSnippet(Zone zone) {
    if (!zone.isAiPrediction) return null;
    final parts = <String>[
      if (zone.zoneScore != null)
        '${(zone.zoneScore! * 100).toStringAsFixed(0)}% likelihood',
      if (zone.dangerTag != null) 'most likely ${zone.dangerTag}',
    ];
    return parts.isEmpty ? null : parts.join(', ');
  }

  static SafeMapMarker markerFor(Zone zone, {required bool near}) {
    return SafeMapMarker(
      id: zone.id,
      point: zone.center,
      iconAsset: avatarPathFor(zone, near: near),
      size: markerSize,
      title: markerTitle(zone),
      snippet: markerSnippet(zone),
    );
  }

  /// More rings look smoother but cost more to draw.
  static const int heatRings = 8;

  /// Fractions of the radius; the glow runs past the edge so it stays tinted.
  static const double heatCore = 0.35;
  static const double heatReach = 1.2;

  /// Below 1 so the streets stay readable underneath.
  static const double heatMaxOpacity = 0.75;

  /// Hazards are many and only likely, so they are fainter than reports.
  static const double hazardMaxOpacity = 0.4;

  static List<SafeMapCircle> circlesFor(Zone zone) => heat(zone.id,
      zone.center, zone.radius, AppColors.zoneFill,
      zone.dangerLevel.clamp(0.0, 1.0) * heatMaxOpacity);

  /// Stacked rings fading outwards. Each ring overlaps those inside it, so
  /// its alpha is 1 - (1 - inner) / (1 - outer) to hit [_heatOpacity].
  static List<SafeMapCircle> heat(
          String id, LatLng center, double radius, Color color, double peak) =>
      [
        for (var ring = 0; ring < heatRings; ring++)
          SafeMapCircle(
            id: '${id}_heat$ring',
            center: center,
            radiusMeters: radius *
                (heatCore + (heatReach - heatCore) * ring / (heatRings - 1)),
            fillColor: color.withValues(
                alpha: 1 -
                    (1 - _heatOpacity(peak, ring)) /
                        (1 - _heatOpacity(peak, ring + 1))),
            strokeColor: const Color(0x00000000),
            strokeWidth: 0,
          ),
      ];

  /// Target opacity of the band just inside [ring].
  static double _heatOpacity(double peak, int ring) => ring >= heatRings
      ? 0
      : peak * math.pow(1 - ring / heatRings, 2).toDouble();

  static const double hazardMarkerSize = 36;

  static SafeMapMarker hazardMarker(Hazard hazard) => SafeMapMarker(
        id: hazard.id,
        point: hazard.center,
        iconAsset: HazardBadges.asset(hazard.kind),
        size: hazardMarkerSize,
        title: hazard.title,
        snippet: hazard.reason,
      );

  static List<SafeMapCircle> hazardCircles(Hazard hazard) => hazard.radius <= 0
      ? const []
      : heat('${hazard.id}_area', hazard.center, hazard.radius,
          AppColors.hazard, hazardMaxOpacity);

  static SafeMapPolyline routeLine(WalkingRoute route) => SafeMapPolyline(
      id: 'route', points: route.points, color: AppColors.route);

  static List<SafeMapPolygon> placeOutlines(Place place) => [
        for (var i = 0; i < place.outlines.length; i++)
          SafeMapPolygon(
            id: 'place_$i',
            points: place.outlines[i],
            fillColor: AppColors.primaryActive.withValues(alpha: 0.06),
            strokeColor: AppColors.primaryActive,
          ),
      ];

  static SafeMapMarker userMarker(LatLng point) {
    return SafeMapMarker(
      id: 'user_location',
      point: point,
      iconAsset: 'assets/avatars/user.png',
      size: userMarkerSize,
      title: 'You are here',
    );
  }
}

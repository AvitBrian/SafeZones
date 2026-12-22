import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import 'google_safe_map.dart';
import 'map_backend.dart';
import 'map_items.dart';
import 'osm_safe_map.dart';
import 'safe_map_controller.dart';

/// The rest of the app only sees the neutral types in `map_items.dart` and
/// [SafeMapController], never the provider's own.
class SafeMap extends StatelessWidget {
  static const double userZoom = 19;
  static const double flagZoom = 19;
  static const double dangerZoneZoom = 17;
  static const double areaZoom = 15;

  final MapBackend backend;
  final LatLng initialCenter;
  final double initialZoom;
  final List<SafeMapMarker> markers;
  final List<SafeMapCircle> circles;

  /// Drawn under the circles and markers.
  final List<SafeMapPolygon> polygons;
  final List<SafeMapPolyline> polylines;
  final bool darkMode;

  /// Google Maps only: keep the tilted 3D view (see [GoogleSafeMap]).
  final bool locked3d;

  /// Google Maps only: false keeps the map still while the website covers
  /// it (the landing page, a sheet, a dialog), since its web element gets
  /// pointer events even under Flutter's.
  final bool interactive;

  final ValueChanged<SafeMapController> onMapReady;
  final ValueChanged<LatLng> onLongPress;
  final void Function(LatLng center, double zoom)? onCameraMove;

  /// Only for markers with [SafeMapMarker.opensDetails].
  final ValueChanged<String>? onMarkerTap;

  const SafeMap({
    super.key,
    required this.backend,
    required this.initialCenter,
    this.initialZoom = userZoom,
    required this.markers,
    required this.circles,
    this.polygons = const [],
    this.polylines = const [],
    required this.darkMode,
    this.locked3d = false,
    this.interactive = true,
    required this.onMapReady,
    required this.onLongPress,
    this.onCameraMove,
    this.onMarkerTap,
  });

  @override
  Widget build(BuildContext context) {
    // The key makes Flutter build a fresh map when the provider changes.
    if (backend == MapBackend.google) {
      return GoogleSafeMap(
        key: const ValueKey(MapBackend.google),
        initialCenter: initialCenter,
        initialZoom: initialZoom,
        markers: markers,
        circles: circles,
        polygons: polygons,
        polylines: polylines,
        darkMode: darkMode,
        locked3d: locked3d,
        interactive: interactive,
        onMapReady: onMapReady,
        onLongPress: onLongPress,
        onCameraMove: onCameraMove,
        onMarkerTap: onMarkerTap,
      );
    }
    return OsmSafeMap(
      key: const ValueKey(MapBackend.openStreetMap),
      initialCenter: initialCenter,
      initialZoom: initialZoom,
      markers: markers,
      circles: circles,
      polygons: polygons,
      polylines: polylines,
      darkMode: darkMode,
      onMapReady: onMapReady,
      onLongPress: onLongPress,
      onCameraMove: onCameraMove,
      onMarkerTap: onMarkerTap,
    );
  }
}

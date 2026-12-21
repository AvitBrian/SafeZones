import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;
import 'package:latlong2/latlong.dart' show LatLng;

import '../utils/app_config.dart';
import '../utils/map_config.dart';
import 'map_items.dart';
import 'safe_map.dart';
import 'safe_map_controller.dart';
import 'hazard_badges.dart';
import 'zone_map_items.dart';

/// With [locked3d] the camera stays at [maxTilt], so it can't zoom out past
/// [zoom3d], the widest view at which Google allows that tilt.
class GoogleSafeMap extends StatefulWidget {
  static const double tilt = 60;
  static const double bearing = 30;

  /// iOS allows 65 from zoom 16, Android 67.5 from 15.5; these suit both.
  static const double maxTilt = 65;

  /// The website's buildings only rise clearly from 17.
  static const double zoom3d = kIsWeb ? 17 : 16;
  static const double userZoom3d = 19.5;

  static double zoomFor(double zoom, {required bool locked3d}) {
    if (!locked3d) return zoom;
    if (zoom == SafeMap.userZoom) return userZoom3d;
    return zoom < zoom3d ? zoom3d : zoom;
  }

  final LatLng initialCenter;
  final double initialZoom;
  final List<SafeMapMarker> markers;
  final List<SafeMapCircle> circles;
  final List<SafeMapPolygon> polygons;
  final List<SafeMapPolyline> polylines;
  final bool darkMode;
  final bool locked3d;
  final ValueChanged<SafeMapController> onMapReady;
  final ValueChanged<LatLng> onLongPress;
  final void Function(LatLng center, double zoom)? onCameraMove;
  final ValueChanged<String>? onMarkerTap;

  const GoogleSafeMap({
    super.key,
    required this.initialCenter,
    required this.initialZoom,
    required this.markers,
    required this.circles,
    this.polygons = const [],
    this.polylines = const [],
    required this.darkMode,
    this.locked3d = false,
    required this.onMapReady,
    required this.onLongPress,
    this.onCameraMove,
    this.onMarkerTap,
  });

  static gm.LatLng toGoogleLatLng(LatLng point) =>
      gm.LatLng(point.latitude, point.longitude);

  static LatLng fromGoogleLatLng(gm.LatLng point) =>
      LatLng(point.latitude, point.longitude);

  static gm.Marker toMarker(
    SafeMapMarker marker,
    gm.BitmapDescriptor icon, {
    ValueChanged<String>? onTap,
  }) {
    final opensDetails = marker.opensDetails && onTap != null;
    return gm.Marker(
      markerId: gm.MarkerId(marker.id),
      position: toGoogleLatLng(marker.point),
      icon: icon,
      anchor: const Offset(0.5, 1.0),
      consumeTapEvents: opensDetails,
      onTap: opensDetails ? () => onTap(marker.id) : null,
      infoWindow: opensDetails
          ? gm.InfoWindow.noText
          : gm.InfoWindow(title: marker.title, snippet: marker.snippet),
    );
  }

  static gm.Circle toCircle(SafeMapCircle circle) {
    return gm.Circle(
      circleId: gm.CircleId(circle.id),
      center: toGoogleLatLng(circle.center),
      radius: circle.radiusMeters,
      fillColor: circle.fillColor,
      strokeColor: circle.strokeColor,
      strokeWidth: circle.strokeWidth.round(),
    );
  }

  static gm.Polygon toPolygon(SafeMapPolygon polygon) => gm.Polygon(
    polygonId: gm.PolygonId(polygon.id),
    points: polygon.points.map(toGoogleLatLng).toList(),
    fillColor: polygon.fillColor,
    strokeColor: polygon.strokeColor,
    strokeWidth: polygon.strokeWidth.round(),
  );

  static gm.Polyline toPolyline(SafeMapPolyline line) => gm.Polyline(
    polylineId: gm.PolylineId(line.id),
    points: line.points.map(toGoogleLatLng).toList(),
    color: line.color,
    width: line.width.round(),
    jointType: gm.JointType.round,
    startCap: gm.Cap.roundCap,
    endCap: gm.Cap.roundCap,
  );

  static String iconKey(SafeMapMarker marker) =>
      '${marker.iconAsset}@${iconSize(marker)}';

  static double iconSize(SafeMapMarker marker) =>
      marker.size == ZoneMapItems.userMarkerSize
      ? 88
      : 100 * marker.size / ZoneMapItems.markerSize;

  @override
  State<GoogleSafeMap> createState() => _GoogleSafeMapState();
}

class _GoogleSafeMapState extends State<GoogleSafeMap> {
  final Map<String, gm.BitmapDescriptor> _icons = {};
  _GoogleMapController? _controller;

  @override
  void initState() {
    super.initState();
    _loadIcons();
  }

  @override
  void didUpdateWidget(GoogleSafeMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadIcons();
    final controller = _controller;
    final center = controller?.lastCenter;
    if (oldWidget.locked3d != widget.locked3d && center != null) {
      controller!.moveTo(center, controller.lastZoom);
    }
  }

  /// Markers use Google's default pin until their bitmaps load.
  Future<void> _loadIcons() async {
    var loaded = false;
    for (final marker in widget.markers) {
      final key = GoogleSafeMap.iconKey(marker);
      if (_icons.containsKey(key)) continue;
      final size = GoogleSafeMap.iconSize(marker);
      final kind = HazardBadges.kindOf(marker.iconAsset);
      final drawn = kind == null ? null : await HazardBadges.drawn(kind, size);
      _icons[key] = drawn != null
          ? gm.BitmapDescriptor.bytes(drawn, width: size, height: size)
          : await gm.BitmapDescriptor.asset(
              const ImageConfiguration(),
              marker.iconAsset,
              width: size,
              height: size,
            );
      loaded = true;
    }
    if (loaded && mounted) setState(() {});
  }

  Future<void> _logStyleError(gm.GoogleMapController controller) async {
    if (!kDebugMode) return;
    final error = await controller.getStyleError();
    if (error != null) debugPrint('Google map style refused: $error');
  }

  bool _tiltRestored = false;

  /// The browser map can lose its tilt when zoomed out to the limit, leaving
  /// a flat view; put it back once after each move.
  void _keepTilt() {
    final controller = _controller;
    final center = controller?.lastCenter;
    if (_tiltRestored || controller == null || center == null) {
      _tiltRestored = false;
      return;
    }
    if (widget.locked3d && controller.lastTilt < GoogleSafeMap.maxTilt - 1) {
      _tiltRestored = true;
      controller.moveTo(center, controller.lastZoom);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mapId = kIsWeb && AppConfig.googleMapsWebMapId.isNotEmpty
        ? AppConfig.googleMapsWebMapId
        : null;
    return gm.GoogleMap(
      mapId: mapId,
      style: mapId != null
          ? null
          : widget.darkMode
          ? MapConfig.mapStyleDark
          : MapConfig.mapStyle,
      initialCameraPosition: gm.CameraPosition(
        target: GoogleSafeMap.toGoogleLatLng(widget.initialCenter),
        zoom: GoogleSafeMap.zoomFor(
          widget.initialZoom,
          locked3d: widget.locked3d,
        ),
        tilt: widget.locked3d ? GoogleSafeMap.maxTilt : GoogleSafeMap.tilt,
        bearing: GoogleSafeMap.bearing,
      ),
      tiltGesturesEnabled: !widget.locked3d,
      buildingsEnabled: true,
      minMaxZoomPreference: widget.locked3d
          ? const gm.MinMaxZoomPreference(GoogleSafeMap.zoom3d, null)
          : gm.MinMaxZoomPreference.unbounded,
      onMapCreated: (controller) {
        _controller = _GoogleMapController(controller, () => widget.locked3d);
        widget.onMapReady(_controller!);
        _logStyleError(controller);
      },
      onCameraMove: (position) {
        final center = GoogleSafeMap.fromGoogleLatLng(position.target);
        _controller
          ?..lastCenter = center
          ..lastZoom = position.zoom
          ..lastTilt = position.tilt
          ..lastBearing = position.bearing;
        widget.onCameraMove?.call(center, position.zoom);
      },
      onCameraIdle: _keepTilt,
      markers: {
        for (final marker in widget.markers)
          GoogleSafeMap.toMarker(
            marker,
            _icons[GoogleSafeMap.iconKey(marker)] ??
                gm.BitmapDescriptor.defaultMarker,
            onTap: widget.onMarkerTap,
          ),
      },
      circles: widget.circles.map(GoogleSafeMap.toCircle).toSet(),
      polygons: widget.polygons.map(GoogleSafeMap.toPolygon).toSet(),
      polylines: widget.polylines.map(GoogleSafeMap.toPolyline).toSet(),
      myLocationEnabled: false,
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      onLongPress: (point) =>
          widget.onLongPress(GoogleSafeMap.fromGoogleLatLng(point)),
    );
  }
}

class _GoogleMapController implements SafeMapController {
  final gm.GoogleMapController _controller;
  final bool Function() _locked3d;
  LatLng? lastCenter;
  double lastZoom = SafeMap.userZoom;
  double lastTilt = GoogleSafeMap.tilt;
  double lastBearing = GoogleSafeMap.bearing;

  _GoogleMapController(this._controller, this._locked3d);

  /// Keeps the current bearing, and the tilt unless the 3D view is on.
  @override
  Future<void> moveTo(LatLng target, double zoom, {double? bearing}) {
    final locked = _locked3d();
    return _controller.animateCamera(
      gm.CameraUpdate.newCameraPosition(
        gm.CameraPosition(
          target: GoogleSafeMap.toGoogleLatLng(target),
          zoom: GoogleSafeMap.zoomFor(zoom, locked3d: locked),
          tilt: locked ? GoogleSafeMap.maxTilt : lastTilt,
          bearing: bearing ?? lastBearing,
        ),
      ),
    );
  }

  @override
  LatLng? get center => lastCenter;
}

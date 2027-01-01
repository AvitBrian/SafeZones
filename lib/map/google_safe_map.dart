import 'dart:async';

import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;
import 'package:latlong2/latlong.dart' show LatLng;

import '../utils/app_config.dart';
import 'map_items.dart';
import 'safe_map.dart';
import 'safe_map_controller.dart';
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
  final bool interactive;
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
    this.interactive = true,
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
  /// Light and dark. Only businesses are hidden, so police, hospitals and
  /// bus stops keep their icons without crowding the app's markers.
  static final Future<(String, String)> _styles = (
    rootBundle.loadString('assets/map_styles/light.json'),
    rootBundle.loadString('assets/map_styles/dark.json'),
  ).wait;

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
    if (oldWidget.locked3d != widget.locked3d && controller != null) {
      controller.moveTo(controller.lastCenter, controller.lastZoom);
    }
  }

  /// Markers use Google's default pin until their bitmaps load.
  Future<void> _loadIcons() async {
    var loaded = false;
    for (final marker in widget.markers) {
      final key = GoogleSafeMap.iconKey(marker);
      if (_icons.containsKey(key)) continue;
      final size = GoogleSafeMap.iconSize(marker);
      _icons[key] = await gm.BitmapDescriptor.asset(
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

  @override
  Widget build(BuildContext context) {
    final mapId = kIsWeb && AppConfig.googleMapsWebMapId.isNotEmpty
        ? AppConfig.googleMapsWebMapId
        : null;
    return FutureBuilder<(String, String)>(
      future: _styles,
      builder: (context, styles) {
        if (!styles.hasData) return const SizedBox.expand();
        final (light, dark) = styles.data!;
        // A map ID's colour scheme is read only when the map is made, so
        // switching dark mode makes a new map where the old one was looking.
        final shown = _controller;
        return gm.GoogleMap(
          key: mapId == null ? null : ValueKey(widget.darkMode),
          mapId: mapId,
          colorScheme: widget.darkMode
              ? gm.MapColorScheme.dark
              : gm.MapColorScheme.light,
          style: mapId != null ? null : (widget.darkMode ? dark : light),
          initialCameraPosition: shown != null && mapId != null
              ? gm.CameraPosition(
                  target: GoogleSafeMap.toGoogleLatLng(shown.lastCenter),
                  zoom: shown.lastZoom,
                  tilt: shown.lastTilt,
                  bearing: shown.lastBearing,
                )
              : gm.CameraPosition(
                  target: GoogleSafeMap.toGoogleLatLng(widget.initialCenter),
                  zoom: GoogleSafeMap.zoomFor(
                    widget.initialZoom,
                    locked3d: widget.locked3d,
                  ),
                  tilt: widget.locked3d
                      ? GoogleSafeMap.maxTilt
                      : GoogleSafeMap.tilt,
                  bearing: GoogleSafeMap.bearing,
                ),
          tiltGesturesEnabled: !widget.locked3d,
          scrollGesturesEnabled: widget.interactive,
          zoomGesturesEnabled: widget.interactive,
          webCameraControlEnabled: false,
          minMaxZoomPreference: widget.locked3d
              ? const gm.MinMaxZoomPreference(GoogleSafeMap.zoom3d, null)
              : gm.MinMaxZoomPreference.unbounded,
          onMapCreated: (controller) {
            _controller = _GoogleMapController(
              controller,
              shown?.lastCenter ?? widget.initialCenter,
              () => widget.locked3d,
            );
            if (shown != null) {
              _controller!
                ..lastZoom = shown.lastZoom
                ..lastTilt = shown.lastTilt
                ..lastBearing = shown.lastBearing;
            }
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
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
          onLongPress: (point) =>
              widget.onLongPress(GoogleSafeMap.fromGoogleLatLng(point)),
        );
      },
    );
  }
}

class _GoogleMapController implements SafeMapController {
  final gm.GoogleMapController _controller;
  final bool Function() _locked3d;
  LatLng lastCenter;
  double lastZoom = SafeMap.userZoom;
  double lastTilt = GoogleSafeMap.tilt;
  double lastBearing = GoogleSafeMap.bearing;

  gm.CameraPosition? _before;

  _GoogleMapController(this._controller, this.lastCenter, this._locked3d);

  /// The map must not be locked in 3D meanwhile: that keeps the zoom in.
  @override
  Future<void> lookDown(LatLng target, double zoom) {
    _before = gm.CameraPosition(
      target: GoogleSafeMap.toGoogleLatLng(lastCenter),
      zoom: lastZoom,
      tilt: lastTilt,
      bearing: lastBearing,
    );
    return _controller.moveCamera(
      gm.CameraUpdate.newCameraPosition(
        gm.CameraPosition(
          target: GoogleSafeMap.toGoogleLatLng(target),
          zoom: zoom,
        ),
      ),
    );
  }

  /// Sets the last tilt and bearing at once, so a [moveTo] right after
  /// keeps them.
  @override
  Future<void> lookBack() {
    final before = _before!;
    lastTilt = before.tilt;
    lastBearing = before.bearing;
    return _controller.moveCamera(gm.CameraUpdate.newCameraPosition(before));
  }

  @override
  double get tilt => lastTilt;

  /// The 3D view keeps its own tilt.
  @override
  Future<void> moveTo(
    LatLng target,
    double zoom, {
    double? bearing,
    double? tilt,
  }) {
    final locked = _locked3d();
    return _controller.animateCamera(
      gm.CameraUpdate.newCameraPosition(
        gm.CameraPosition(
          target: GoogleSafeMap.toGoogleLatLng(target),
          zoom: GoogleSafeMap.zoomFor(zoom, locked3d: locked),
          tilt: locked ? GoogleSafeMap.maxTilt : tilt ?? lastTilt,
          bearing: bearing ?? lastBearing,
        ),
      ),
    );
  }
}

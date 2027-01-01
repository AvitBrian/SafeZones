import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../utils/app_config.dart';
import 'map_items.dart';
import 'safe_map_controller.dart';
import 'tile_colors.dart';

class OsmSafeMap extends StatefulWidget {
  /// Below zoom 3 the world is narrower than a phone and flutter_map draws
  /// every marker twice.
  static const double minZoom = 3;
  static const double maxZoom = 19;

  final LatLng initialCenter;
  final double initialZoom;
  final List<SafeMapMarker> markers;
  final List<SafeMapCircle> circles;
  final List<SafeMapPolygon> polygons;
  final List<SafeMapPolyline> polylines;
  final bool darkMode;
  final ValueChanged<SafeMapController> onMapReady;
  final ValueChanged<LatLng> onLongPress;
  final void Function(LatLng center, double zoom)? onCameraMove;
  final ValueChanged<String>? onMarkerTap;

  const OsmSafeMap({
    super.key,
    required this.initialCenter,
    required this.initialZoom,
    required this.markers,
    required this.circles,
    this.polygons = const [],
    this.polylines = const [],
    required this.darkMode,
    required this.onMapReady,
    required this.onLongPress,
    this.onCameraMove,
    this.onMarkerTap,
  });

  static Marker toMarker(SafeMapMarker marker, {ValueChanged<String>? onTap}) {
    final icon = Image.asset(
      marker.iconAsset,
      width: marker.size,
      height: marker.size,
    );
    return Marker(
      point: marker.point,
      width: marker.size,
      height: marker.size,
      alignment: Alignment.topCenter,
      child: marker.opensDetails && onTap != null
          ? Semantics(
              button: true,
              label: marker.popupText,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(marker.id),
                child: icon,
              ),
            )
          : Tooltip(
              message: marker.popupText,
              triggerMode: TooltipTriggerMode.tap,
              showDuration: const Duration(seconds: 4),
              child: icon,
            ),
    );
  }

  static Polygon toPolygon(SafeMapPolygon polygon) => Polygon(
    points: polygon.points,
    color: polygon.fillColor,
    borderColor: polygon.strokeColor,
    borderStrokeWidth: polygon.strokeWidth,
  );

  static CircleMarker toCircle(SafeMapCircle circle) {
    return CircleMarker(
      point: circle.center,
      radius: circle.radiusMeters,
      useRadiusInMeter: true,
      color: circle.fillColor,
      borderColor: circle.strokeColor,
      borderStrokeWidth: circle.strokeWidth,
    );
  }

  @override
  State<OsmSafeMap> createState() => _OsmSafeMapState();
}

class _OsmSafeMapState extends State<OsmSafeMap> {
  final MapController _controller = MapController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FlutterMap(
      mapController: _controller,
      options: MapOptions(
        initialCenter: widget.initialCenter,
        initialZoom: widget.initialZoom,
        minZoom: OsmSafeMap.minZoom,
        maxZoom: OsmSafeMap.maxZoom,
        // No rotation: there is no compass to reset north.
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onMapReady: () => widget.onMapReady(_OsmMapController(_controller)),
        onPositionChanged: (camera, hasGesture) =>
            widget.onCameraMove?.call(camera.center, camera.zoom),
        onLongPress: (tapPosition, point) => widget.onLongPress(point),
      ),
      children: [
        TileLayer(
          urlTemplate: AppConfig.mapTileUrl,
          userAgentPackageName: AppConfig.userAgentPackageName,
          tileBuilder: (context, tile, _) => ColorFiltered(
            colorFilter: ColorFilter.matrix(
              widget.darkMode ? TileColors.dark : TileColors.light,
            ),
            child: tile,
          ),
        ),
        PolygonLayer(
          polygons: widget.polygons.map(OsmSafeMap.toPolygon).toList(),
        ),
        CircleLayer(circles: widget.circles.map(OsmSafeMap.toCircle).toList()),
        PolylineLayer(
          polylines: [
            for (final line in widget.polylines)
              Polyline(
                points: line.points,
                color: line.color,
                strokeWidth: line.width,
              ),
          ],
        ),
        MarkerLayer(
          markers: widget.markers
              .map(
                (marker) =>
                    OsmSafeMap.toMarker(marker, onTap: widget.onMarkerTap),
              )
              .toList(),
        ),
      ],
    );
  }
}

class _OsmMapController implements SafeMapController {
  final MapController _controller;

  MapCamera? _before;

  _OsmMapController(this._controller);

  @override
  Future<void> lookDown(LatLng target, double zoom) async {
    _before = _controller.camera;
    _controller.moveAndRotate(target, zoom, 0);
  }

  @override
  Future<void> lookBack() async {
    final before = _before!;
    _controller.moveAndRotate(before.center, before.zoom, before.rotation);
  }

  @override
  double get tilt => 0;

  @override
  Future<void> moveTo(
    LatLng target,
    double zoom, {
    double? bearing,
    double? tilt,
  }) async {
    if (bearing == null) {
      _controller.move(target, zoom);
    } else {
      // flutter_map turns the map the other way round from a compass.
      _controller.moveAndRotate(target, zoom, -bearing);
    }
  }
}

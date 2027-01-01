part of 'map_provider.dart';

extension MapProviderCamera on MapProvider {
  void setMapController(SafeMapController controller) {
    _mapController = controller;
  }

  void clearMapController() {
    _mapController = null;
  }

  void updateCameraPosition(LatLng center, double zoom) {
    _cameraCenter = center;
    _cameraZoom = zoom;
  }

  Future<void> _moveCamera(
    LatLng target,
    double zoom, {
    double? bearing,
    double? tilt,
  }) async {
    await _mapController?.moveTo(target, zoom, bearing: bearing, tilt: tilt);
  }

  /// [bearing] null keeps the current one.
  Future<void> centerOnUser({double? bearing}) async {
    final position = _currentPosition;
    if (position == null) return;
    await _moveCamera(
      LatLng(position.latitude, position.longitude),
      SafeMap.userZoom,
      bearing: bearing,
    );
  }

  /// The website's landing page calls it on every frame to turn the map
  /// slowly round [center].
  Future<void> orbit(LatLng center, double bearing) =>
      _moveCamera(center, SafeMap.areaZoom, bearing: bearing);

  /// The logo: in close on the user, then out to see the area around.
  Future<void> toggleZoom() async {
    final position = _currentPosition;
    if (position == null) return;
    await _moveCamera(
      LatLng(position.latitude, position.longitude),
      (_cameraZoom ?? 0) > 17 ? SafeMap.areaZoom : SafeMap.userZoom,
    );
  }

  Future<void> centerOnZone(Zone zone, ZoneType zonetype) async {
    await _moveCamera(
      zone.center,
      zonetype == ZoneType.flag ? SafeMap.flagZoom : SafeMap.dangerZoneZoom,
    );
  }

  Future<void> lookDown(LatLng target, double zoom) async =>
      _mapController?.lookDown(target, zoom);

  Future<void> lookBack() async => _mapController?.lookBack();

  Future<void> centerOnPoint(LatLng point) =>
      _moveCamera(point, SafeMap.dangerZoneZoom);

  /// False when no prediction is visible.
  bool centerOnClosestPrediction() {
    final position = _currentPosition;
    if (position == null) return false;

    final aiZones = ZoneQueries.visibleZones(
      _zones,
      showAiPredictions: _settings.showAiPredictions,
    ).where((z) => z.isAiPrediction).toList();
    if (aiZones.isEmpty) return false;

    final closest = ZoneQueries.rankByDistance(
      aiZones,
      LatLng(position.latitude, position.longitude),
    ).first;
    centerOnZone(closest, closest.type);
    return true;
  }

  /// Whatever their time of day.
  bool get hasUnexpiredPredictions => _zones.any(
    (zone) =>
        zone.isAiPrediction &&
        zone.source == Zone.modelSource &&
        !zone.isExpired(),
  );
}

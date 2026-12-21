part of 'map_provider.dart';

/// Walking directions to a safe place, redrawn from the user as they walk.
extension MapProviderRoute on MapProvider {
  /// False when no route could be found.
  Future<bool> routeTo(Hazard place) async {
    _routeTo = place;
    _route = null;
    _routeFrom = null;
    _notify();
    final found = await _reroute();
    if (_route != null) _faceAhead();
    return found;
  }

  void clearRoute() {
    _compass?.cancel();
    _compass = null;
    if (_heading != null) _turnTo(0);
    _heading = null;
    _routeTo = null;
    _route = null;
    _routeFrom = null;
    _notify();
  }

  /// Starts at the user, with the map turned the way the phone faces.
  /// Browsers have no compass, so the map stays north-up there.
  void _faceAhead() {
    _compass?.cancel();
    _turnTo(null);
    if (kIsWeb) return;
    _compass = FlutterCompass.events?.listen((event) {
      final heading = event.heading;
      if (heading == null) return;
      final last = _heading;
      if (last != null) {
        // The smaller angle between the two headings, 0 to 180 degrees.
        final turned = ((heading - last + 540) % 360 - 180).abs();
        if (turned < MapProvider.turnBy) return;
      }
      _heading = heading;
      _turnTo(heading);
    });
  }

  void _turnTo(double? bearing) {
    final position = _currentPosition;
    if (position == null) return;
    _moveCamera(
      LatLng(position.latitude, position.longitude),
      MapProvider.walkZoom,
      bearing: bearing,
    );
  }

  Future<bool> _reroute() async {
    final to = _routeTo;
    final position = _currentPosition;
    if (to == null || position == null) return false;
    final here = LatLng(position.latitude, position.longitude);
    if (Zone.calculateDistance(here, to.center) <= MapProvider.arrivedWithin) {
      clearRoute();
      return true;
    }
    _routeFrom = here;
    final route = await _routes.walk(here, to.center);
    if (_routeTo != to) return false;
    if (route != null) _route = route;
    _notify();
    return route != null;
  }

  void _followRoute(Position position) {
    final from = _routeFrom;
    if (_routeTo == null || from == null) return;
    if (Zone.calculateDistance(
          LatLng(position.latitude, position.longitude),
          from,
        ) >
        MapProvider.rerouteAfter) {
      _reroute();
      _turnTo(_heading);
    }
  }
}

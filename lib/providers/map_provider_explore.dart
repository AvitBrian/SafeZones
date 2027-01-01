part of 'map_provider.dart';

/// Alerts keep using the user's real position while exploring a place.
extension MapProviderExplore on MapProvider {
  Future<void> explore(Place place) async {
    _explore = place;
    _exploreTilt = _mapController?.tilt;
    _notify();
    await _moveCamera(place.center, place.zoom);
    // Hazards straight away, even while a zone load is still running.
    await updateMap();
    await Future.wait([
      _loadZones(place.center, keepLoaded: true),
      loadHiddenHazards(),
    ]);
  }

  /// Back to the explored place as it was first shown.
  Future<void> showExplored() async {
    final place = _explore;
    if (place == null) return;
    await _moveCamera(place.center, place.zoom, tilt: _exploreTilt);
  }

  Future<void> stopExploring() async {
    _explore = null;
    _notify();
    await updateMap();
    await refreshZones();
    await centerOnUser();
  }
}

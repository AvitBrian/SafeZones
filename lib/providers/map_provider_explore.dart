part of 'map_provider.dart';

/// Alerts keep using the user's real position while exploring a place.
extension MapProviderExplore on MapProvider {
  Future<void> explore(Place place) async {
    _explore = place;
    _notify();
    await _moveCamera(place.center, place.zoom);
    // Hazards straight away, even while a zone load is still running.
    await updateMap(_activeSettings);
    await _loadZones(place.center, keepLoaded: true);
  }

  Future<void> stopExploring() async {
    _explore = null;
    _notify();
    await updateMap(_activeSettings);
    await refreshZones();
    await centerOnUser();
  }
}

part of 'map_provider.dart';

extension MapProviderHazards on MapProvider {
  /// In metres.
  static const double reloadDistance = 1000;

  /// A lookup is redone after moving [reloadDistance]. One that missed the
  /// safe places is tried again a minute later, as the public map servers
  /// are often busy.
  void _refreshHazards(SettingsProvider settings, LatLng? at) {
    final last = _hazardsAt;
    if (!settings.showHazards || at == null || _loadingHazards) return;
    if (last != null && Zone.calculateDistance(last, at) < reloadDistance) {
      return;
    }
    _hazardsAt = at;
    _loadingHazards = true;
    _notify();
    _loadHazards(at);
  }

  Future<void> _loadHazards(LatLng at) async {
    try {
      final lookup = await _hazardSource.around(
        at,
        onMapData: (early) {
          _hazards = early;
          updateMap(_activeSettings);
        },
      );
      _hazardProblems = lookup.failed;
      if (lookup.failed.contains(HazardPart.safety)) {
        Future.delayed(const Duration(minutes: 1), () => _hazardsAt = null);
      }
      // Keep the previous hazards when nothing at all could be read.
      if (lookup.failed.length < HazardPart.values.length) {
        _hazards = lookup.hazards;
      }
    } catch (e) {
      debugPrint('Hazards unavailable: $e');
      _hazardProblems = HazardPart.values.toSet();
    } finally {
      _loadingHazards = false;
    }
    await updateMap(_activeSettings);
  }
}

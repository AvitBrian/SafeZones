part of 'map_provider.dart';

extension MapProviderHazards on MapProvider {
  /// In metres.
  static const double reloadDistance = 1000;

  /// A lookup is redone after moving [reloadDistance]. One that missed the
  /// safe places is tried again a minute later, as the public map servers
  /// are often busy.
  void _refreshHazards(LatLng? at) {
    final last = _hazardsAt;
    if (!_settings.showHazards || at == null || _loadingHazards) return;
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
          _hazards = _shown(early);
          updateMap();
        },
      );
      _hazardProblems = lookup.failed;
      if (lookup.failed.contains(HazardPart.safety)) {
        Future.delayed(const Duration(minutes: 1), () => _hazardsAt = null);
      }
      // Keep the previous hazards when nothing at all could be read.
      if (lookup.failed.length < HazardPart.values.length) {
        _hazards = _shown(lookup.hazards);
      }
    } catch (e) {
      debugPrint('Hazards unavailable: $e');
      _hazardProblems = HazardPart.values.toSet();
    } finally {
      _loadingHazards = false;
    }
    await updateMap();
  }

  List<Hazard> _shown(List<Hazard> hazards) => [
    for (final hazard in hazards)
      if (!_hiddenHazards.contains(hazard.id)) hazard,
  ];

  /// Hazards hidden for everyone and, with [uid], the ones that user
  /// reported.
  Future<void> loadHiddenHazards({String? uid}) async {
    final session = _session;
    try {
      final hidden = await _firestoreService.hiddenHazards();
      final reported = uid == null
          ? const <String>{}
          : await _firestoreService.reportedHazards(uid);
      if (session != _session) return;
      _hiddenHazards.addAll({...hidden, ...reported});
    } catch (e) {
      debugPrint('Hidden hazards unavailable: $e');
      return;
    }
    _hazards = _shown(_hazards);
    await updateMap();
  }

  /// Hidden for this user once the report is saved.
  Future<void> reportHazard(
    Hazard hazard,
    String uid,
    String reason,
    String note,
  ) async {
    await _firestoreService.reportHazard(hazard, uid, reason, note);
    _hiddenHazards.add(hazard.id);
    _hazards = _shown(_hazards);
    await updateMap();
  }
}

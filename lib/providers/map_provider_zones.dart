part of 'map_provider.dart';

extension MapProviderZones on MapProvider {
  /// With [keepLoaded] (exploring a place) the zones already loaded stay, so
  /// alerts near the user go on. False when Firestore could not be read, or
  /// the user signed out meanwhile.
  Future<bool> _loadZones(
    LatLng userLocation, {
    bool keepLoaded = false,
  }) async {
    if (_isLoadingZones) return true;
    _isLoadingZones = true;
    final session = _session;
    bool success = true;
    try {
      final fetchedZones = await _firestoreService.fetchAllFlaggedZones(
        userLocation,
        MapProvider.zoneLoadRadiusKm,
      );
      // Signed out meanwhile: the zones belong to no one now.
      if (session != _session) return false;
      final now = DateTime.now();

      if (!keepLoaded) _flaggedZones.clear();
      for (var zone in fetchedZones) {
        if (zone.isExpired(now)) continue;
        _flaggedZones[zone.id] = zone;
      }
    } catch (e) {
      debugPrint('Error loading zones: $e');
      success = false;
    } finally {
      _isLoadingZones = false;
      if (session == _session) {
        // Set even after a failure, so the next attempt waits for the user
        // to move instead of retrying on every GPS update.
        _lastZoneLoadPosition = userLocation;
        // Always leave the loading screen, even when Firestore failed.
        _firebaseDataLoaded = true;
      }
    }

    await _reclusterZones();
    debugPrint('Zones loaded: ${_flaggedZones.length}');
    return success;
  }

  Future<bool> refreshZones() async {
    final place = _explore;
    if (place != null) return _loadZones(place.center, keepLoaded: true);
    final position = _currentPosition;
    if (position == null) return false;
    return _loadZones(LatLng(position.latitude, position.longitude));
  }

  void _refreshZonesIfMoved(Position position) {
    final last = _lastZoneLoadPosition;
    // While exploring, the explored place's zones stay until the user goes
    // back to their own location.
    if (last == null || _explore != null) return;
    final moved = Zone.calculateDistance(
      last,
      LatLng(position.latitude, position.longitude),
    );
    if (moved >= MapProvider.zoneRefreshDistanceMeters) {
      _loadZones(LatLng(position.latitude, position.longitude));
    }
  }

  Future<void> applyFlagAge() => _reclusterZones();

  Future<void> _reclusterZones() async {
    // Only flags from the chosen period are shown, clustered and used for
    // alerts; older ones stay in Firestore for the prediction model.
    final now = DateTime.now();
    final predictions = _flaggedZones.values
        .where((zone) => zone.isAiPrediction)
        .toList();
    final allFlags = _flaggedZones.values
        .where((zone) => !zone.isAiPrediction)
        .toList();
    final userFlags = allFlags
        .where(
          (zone) =>
              ZoneQueries.isRecentFlag(zone, now, _settings.flagMaxAgeDays),
        )
        .toList();
    _hiddenOldFlags = allFlags.length - userFlags.length;

    // Only user reports are clustered: a prediction already summarises
    // several reports, so counting it again would inflate the danger zone.
    final clusters = await compute(ZoneClustering.perform, userFlags);
    _zones = [...predictions, ...userFlags, ...clusters];
    await updateMap();
  }

  Future<void> updateMap() async {
    final markers = <SafeMapMarker>[];
    final circles = <SafeMapCircle>[];
    final position = _currentPosition;

    // Possible hazards first, so reports and predictions draw on top.
    final here =
        _explore?.center ??
        (position == null
            ? null
            : LatLng(position.latitude, position.longitude));
    _refreshHazards(here);
    if (_settings.showHazards) {
      for (final hazard in _hazards) {
        markers.add(ZoneMapItems.hazardMarker(hazard));
        circles.addAll(ZoneMapItems.hazardCircles(hazard));
      }
    }

    for (var zone in ZoneQueries.visibleZones(
      _zones,
      showAiPredictions: _settings.showAiPredictions,
    )) {
      if (zone.type == ZoneType.flag) {
        final double distance = position == null
            ? double.infinity
            : Zone.calculateDistance(
                LatLng(position.latitude, position.longitude),
                zone.center,
              );
        markers.add(
          ZoneMapItems.markerFor(zone, near: distance < _settings.alertRadius),
        );
      } else {
        circles.addAll(ZoneMapItems.circlesFor(zone));
      }
    }

    _markers = markers;
    _circles = circles;
    _notify();
  }
}

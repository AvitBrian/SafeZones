part of 'map_provider.dart';

extension MapProviderZones on MapProvider {
  /// With [keepLoaded] (exploring a place) the zones already loaded stay, so
  /// alerts near the user go on. False when Firestore could not be read.
  Future<bool> _loadZones(
    LatLng userLocation, {
    bool keepLoaded = false,
  }) async {
    if (_isLoadingZones) return true;
    _isLoadingZones = true;
    bool success = true;
    try {
      final fetchedZones = await _firestoreService.fetchAllFlaggedZones(
        userLocation,
        MapProvider.zoneLoadRadiusKm,
      );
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
      // Set even after a failure, so the next attempt waits for the user to
      // move instead of retrying on every GPS update.
      _lastZoneLoadPosition = userLocation;
      // Always leave the loading screen, even when Firestore failed.
      _firebaseDataLoaded = true;
      _isLoadingZones = false;
    }

    await _reclusterZones(_activeSettings);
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

  Future<void> applyFlagAge(SettingsProvider settings) =>
      _reclusterZones(settings);

  Future<void> _reclusterZones(SettingsProvider settings) async {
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
              ZoneQueries.isRecentFlag(zone, now, settings.flagMaxAgeDays),
        )
        .toList();
    _hiddenOldFlags = allFlags.length - userFlags.length;

    // Only user reports are clustered: a prediction already summarises
    // several reports, so counting it again would inflate the danger zone.
    final clusters = await compute(ZoneClustering.perform, userFlags);
    _zones = [...predictions, ...userFlags, ...clusters];
    await updateMap(settings);
  }

  Future<void> updateMap(SettingsProvider settings) async {
    final markers = <SafeMapMarker>[];
    final circles = <SafeMapCircle>[];
    final position = _currentPosition;

    // Possible hazards first, so reports and predictions draw on top.
    final here =
        _explore?.center ??
        (position == null
            ? null
            : LatLng(position.latitude, position.longitude));
    _refreshHazards(settings, here);
    if (settings.showHazards) {
      for (final hazard in _hazards) {
        markers.add(ZoneMapItems.hazardMarker(hazard));
        circles.addAll(ZoneMapItems.hazardCircles(hazard));
      }
    }

    for (var zone in ZoneQueries.visibleZones(
      _zones,
      showAiPredictions: settings.showAiPredictions,
    )) {
      if (zone.type == ZoneType.flag) {
        final double distance = position == null
            ? double.infinity
            : Geolocator.distanceBetween(
                position.latitude,
                position.longitude,
                zone.center.latitude,
                zone.center.longitude,
              );
        markers.add(
          ZoneMapItems.markerFor(zone, near: distance < settings.alertRadius),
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

part of 'map_provider.dart';

extension MapProviderLocation on MapProvider {
  /// When the position cannot be read, [locationProblem] says why and the map
  /// screen shows what to do instead of the map.
  Future<void> checkLocationPermissions(BuildContext context) async {
    if (_checkingLocation) return;
    _checkingLocation = true;
    _isLoading = true;
    _notify();
    final session = _session;
    try {
      await _settings.loaded;
      final problem = _settings.locationTracking
          ? await LocationService.checkAccess()
          : LocationProblem.trackingOff;
      if (session != _session) return;
      if (problem != null) {
        await _stopFollowing(problem);
        return;
      }

      final position = await LocationService.currentPosition();
      if (session != _session) return;
      if (position == null) {
        await _stopFollowing(LocationProblem.noFix);
        return;
      }
      _locationProblem = null;
      _currentPosition = position;
      final found = LatLng(position.latitude, position.longitude);
      _settings.setLastPosition(found);

      final loaded = await _loadZones(found);
      if (session != _session) return;
      if (!loaded && context.mounted) {
        openSnackBar(
          context,
          'Could not load flagged zones. Check your connection.',
          ToastificationType.error,
        );
      }

      await _positionSubscription?.cancel();
      _positionSubscription = LocationService.positionStream().listen(
        (position) {
          _currentPosition = position;
          _refreshZonesIfMoved(position);
          _followRoute(position);
          _checkProximityToDangerZones(position);
          _notify();
        },
        // Keep the last position; the stream resumes when the fix returns.
        onError: (Object e) => debugPrint('Position stream error: $e'),
      );
    } catch (e) {
      debugPrint('Error in checkLocationPermissions: $e');
      if (_currentPosition == null) {
        _locationProblem = await LocationService.problemFor(e);
      }
    } finally {
      _checkingLocation = false;
      _isLoading = false;
      _notify();
    }
  }

  /// Forgets the signed-in session: no more location, alerts or loaded zones.
  void signOut() {
    _session++;
    _settings.setLastPosition(null);
    _positionSubscription?.cancel();
    _positionSubscription = null;
    _compass?.cancel();
    _compass = null;
    _heading = null;
    NotificationManager.hide();
    _currentPosition = null;
    _flaggedZones.clear();
    _zones = [];
    _markers = [];
    _circles = [];
    _hazards = [];
    _hiddenHazards.clear();
    _hazardsAt = null;
    _explore = null;
    _routeTo = null;
    _route = null;
    _routeFrom = null;
    _isWarningActive = false;
    _isInDangerZone = false;
    _notifiedZones.clear();
    _firebaseDataLoaded = false;
    _lastZoneLoadPosition = null;
    _isLoading = true;
    _notify();
  }

  Future<void> _stopFollowing(LocationProblem problem) async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _currentPosition = null;
    _locationProblem = problem;
  }

  Future<void> _checkProximityToDangerZones(Position position) async {
    await updateMap();

    final visible = ZoneQueries.visibleZones(
      _zones,
      showAiPredictions: _settings.showAiPredictions,
    );
    final closest = ZoneQueries.closestZone(
      visible,
      LatLng(position.latitude, position.longitude),
    );
    final inDangerZone = closest?.inside ?? false;

    if (closest != null && closest.edgeDistance <= _settings.alertRadius) {
      final closestZone = closest.zone;
      if (!_notifiedZones.contains(closestZone.id)) {
        if (!_isWarningActive) {
          NotificationManager.show(
            zoneId: closestZone.id,
            sound: _settings.soundAlertsEnabled,
            onSnooze: snoozeAlert,
          );
          _isWarningActive = true;
        }
        _notifiedZones.add(closestZone.id);
      }
    }

    _isInDangerZone = inDangerZone;
    _notify();
  }
}

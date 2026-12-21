part of 'map_provider.dart';

extension MapProviderLocation on MapProvider {
  /// When the position cannot be read, [locationProblem] says why and the map
  /// screen shows what to do instead of the map.
  Future<void> checkLocationPermissions(
    SettingsProvider settings,
    BuildContext context,
  ) async {
    _settings = settings;
    if (_checkingLocation) return;
    _checkingLocation = true;
    _isLoading = true;
    _notify();
    try {
      await settings.loaded;
      final problem = settings.locationTracking
          ? await LocationService.checkAccess()
          : LocationProblem.trackingOff;
      if (problem != null) {
        await _stopFollowing(problem);
        return;
      }

      final position = await LocationService.currentPosition();
      if (position == null) {
        await _stopFollowing(LocationProblem.noFix);
        return;
      }
      _locationProblem = null;
      _currentPosition = position;

      final loaded = await _loadZones(
        LatLng(position.latitude, position.longitude),
      );
      if (!loaded && context.mounted) {
        openSnackBar(
          context,
          'Could not load flagged zones. Check your connection.',
          Colors.red,
        );
      }

      await _positionSubscription?.cancel();
      _positionSubscription = LocationService.positionStream().listen(
        (position) {
          _currentPosition = position;
          _refreshZonesIfMoved(position);
          _followRoute(position);
          if (settings.soundAlertsEnabled && context.mounted) {
            _checkProximityToDangerZones(position, settings, context);
          } else if (_isWarningActive) {
            snoozeAlert();
          }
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

  Future<void> _stopFollowing(LocationProblem problem) async {
    await _positionSubscription?.cancel();
    _positionSubscription = null;
    _currentPosition = null;
    _locationProblem = problem;
  }

  void _checkProximityToDangerZones(
    Position position,
    SettingsProvider settings,
    BuildContext context,
  ) async {
    await updateMap(settings);

    final visible = ZoneQueries.visibleZones(
      _zones,
      showAiPredictions: settings.showAiPredictions,
    );
    final closest = ZoneQueries.closestZone(
      visible,
      LatLng(position.latitude, position.longitude),
    );
    final inDangerZone = closest?.inside ?? false;

    if (closest != null && closest.edgeDistance <= settings.alertRadius) {
      final closestZone = closest.zone;
      if (!_notifiedZones.contains(closestZone.id)) {
        if (context.mounted) {
          if (settings.soundAlertsEnabled && !_isWarningActive) {
            NotificationManager.show(
              context,
              message: closestZone.isAiPrediction
                  ? "You are near a predicted danger zone"
                  : "You are near a flagged zone!",
              color: Colors.red,
              zoneId: closestZone.id,
              onSnooze: snoozeAlert,
            );
            _isWarningActive = true;
          }
        }
        _notifiedZones.add(closestZone.id);
      }
      _notifiedZoneId = closestZone.id;
    }

    _isInDangerZone = inDangerZone;
    _notify();
  }
}

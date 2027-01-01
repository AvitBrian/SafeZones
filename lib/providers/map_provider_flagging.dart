part of 'map_provider.dart';

extension MapProviderFlagging on MapProvider {
  Future<void> handleMapLongPress(LatLng position, BuildContext context) async {
    final user = _currentPosition;
    if (user == null) {
      openSnackBar(
        context,
        'Waiting for your location',
        ToastificationType.error,
      );
      return;
    }
    if (Zone.calculateDistance(
          position,
          LatLng(user.latitude, user.longitude),
        ) >
        MapProvider.flagReach) {
      openSnackBar(
        context,
        'Can only flag zones within 1km of your location',
        ToastificationType.error,
      );
      return;
    }

    final zoom = _cameraZoom ?? 0;
    await _moveCamera(
      position,
      zoom > SafeMap.flagZoom ? zoom : SafeMap.flagZoom,
    );
    if (!context.mounted) return;
    await showFlagDialog(
      context,
      dangerTypes: dangerTypes,
      onConfirm: (dangerTag, dialogContext) => _addFlaggedZone(
        position: position,
        dangerTag: dangerTag,
        context: dialogContext,
      ),
    );
  }

  Future<void> _addFlaggedZone({
    required LatLng position,
    required String dangerTag,
    required BuildContext context,
  }) async {
    final authProvider = Provider.of<AuthService>(context, listen: false);
    String userId = authProvider.currentUser?.uid ?? '';

    final places = await _places.getNearbyPlaces(
      latitude: position.latitude,
      longitude: position.longitude,
    );
    final buildingDistance = places.buildingDistance;

    // A failed lookup leaves the distance unknown, so the flag is allowed.
    if (!places.failed && buildingDistance < 20) {
      if (context.mounted) await showInvalidLocationDialog(context);
      return;
    }

    final exists = _flaggedZones.values.any(
      (zone) => Zone.calculateDistance(zone.center, position) <= 5,
    );
    if (exists) {
      debugPrint("Zone already exists at this location!");
      if (context.mounted) await showZoneExistsDialog(context);
      return;
    }

    // 5000 m means none in range and 0.0 means the lookup failed; the
    // prediction service treats both as missing.
    debugPrint(
      "Police distance: ${places.policeDistance}, "
      "hospital distance: ${places.hospitalDistance}, "
      "road type: ${places.roadType}",
    );

    // A network error must not stop the save.
    Map<String, dynamic>? weatherData;
    try {
      weatherData = await _weatherService.fetchWeather(
        position.latitude,
        position.longitude,
      );
    } catch (e) {
      debugPrint("Weather unavailable: $e");
    }

    String zoneId;
    try {
      zoneId = await _firestoreService.addFlaggedZone(
        position,
        dangerTag,
        userId,
        policeDistance: places.policeDistance,
        hospitalDistance: places.hospitalDistance,
        buildingDistance: buildingDistance,
        weatherData: weatherData,
        roadType: places.roadType,
      );
    } catch (e) {
      debugPrint('Error saving flag: $e');
      if (context.mounted) {
        openSnackBar(
          context,
          'Could not save the flag. Check your connection and try again.',
          ToastificationType.error,
        );
      }
      return;
    }

    // Use the Firestore id so votes and reloads refer to the same zone.
    _flaggedZones[zoneId] = Zone(
      id: zoneId,
      center: position,
      type: ZoneType.flag,
      dangerTag: dangerTag,
      timeOfDay: timeOfDayFor(kigaliTime()),
      policeDistance: places.policeDistance,
      hospitalDistance: places.hospitalDistance,
      buildingDistance: buildingDistance,
      weatherData: weatherData,
      userId: userId,
    );

    // Draws the new flag with the same icons as the loaded ones.
    await _reclusterZones();
  }

  Zone? zoneById(String id) => _flaggedZones[id];

  /// Throws when Firestore refuses, leaving the flag in place.
  Future<void> removeFlag(String zoneId) async {
    await _firestoreService.hideFlag(zoneId);
    _flaggedZones.remove(zoneId);
    await _reclusterZones();
  }

  Future<int> removeAllFlagsOf(String userId) async {
    final removed = await _firestoreService.hideUserFlags(userId);
    _flaggedZones.removeWhere((_, zone) => zone.isOwnFlag(userId));
    await _reclusterZones();
    return removed;
  }

  /// After the vote is saved, so the card shows the new count and the user
  /// is not asked again.
  void applyVote(String zoneId, String userId, bool isUpvote) {
    final zone = _flaggedZones[zoneId];
    if (zone == null) return;
    final updated = zone.copyWith(
      voteIds: {...?zone.voteIds, userId: isUpvote ? 'yes' : 'no'},
      upVotes: (zone.upVotes ?? 0) + (isUpvote ? 1 : 0),
      downVotes: (zone.downVotes ?? 0) + (isUpvote ? 0 : 1),
    );
    _flaggedZones[zoneId] = updated;
    final index = _zones.indexWhere((z) => z.id == zoneId);
    if (index != -1) _zones[index] = updated;
    _notify();
  }
}

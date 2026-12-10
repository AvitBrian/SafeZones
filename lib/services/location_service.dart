import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' show LatLng;

enum LocationProblem {
  servicesOff,
  denied,

  /// Only fixable in the phone's Settings; on iOS every refusal ends up here.
  deniedForever,

  /// Off in SafeZones' own settings.
  trackingOff,
  noFix,
}

class LocationService {
  /// Settings → Developer. While set it replaces the GPS, with no permission
  /// check.
  static LatLng? testLocation;

  static Position _testPosition(LatLng point) => Position(
        latitude: point.latitude,
        longitude: point.longitude,
        timestamp: DateTime.now(),
        accuracy: 5,
        altitude: 0,
        altitudeAccuracy: 0,
        heading: 0,
        headingAccuracy: 0,
        speed: 0,
        speedAccuracy: 0,
        isMocked: true,
      );

  /// Asks for permission if not answered yet; null when the position can be
  /// read.
  static Future<LocationProblem?> checkAccess() async {
    if (testLocation != null) return null;
    if (!await Geolocator.isLocationServiceEnabled()) {
      return LocationProblem.servicesOff;
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    return switch (permission) {
      LocationPermission.denied => LocationProblem.denied,
      LocationPermission.deniedForever => LocationProblem.deniedForever,
      _ => null,
    };
  }

  /// Falls back to the last known position when no fix arrives (indoors).
  static Future<Position?> currentPosition() async {
    final test = testLocation;
    if (test != null) return _testPosition(test);
    try {
      return await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
        timeLimit: const Duration(seconds: 15),
      );
    } on TimeoutException {
      return Geolocator.getLastKnownPosition();
    }
  }

  /// iOS reports a refused location as kCLErrorDomain error 1 even after the
  /// permission check passed, e.g. when "Allow Once" has expired.
  static Future<LocationProblem> problemFor(Object error) async {
    final refused = error is PermissionDeniedException ||
        error.toString().contains('kCLErrorDomain error 1');
    if (!refused) return LocationProblem.noFix;
    final permission = await Geolocator.checkPermission();
    return permission == LocationPermission.denied
        ? LocationProblem.denied
        : LocationProblem.deniedForever;
  }

  static Stream<Position> positionStream() {
    final test = testLocation;
    if (test != null) return Stream.value(_testPosition(test));
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 1,
      ),
    );
  }

  /// False when [problem] has no Settings page or it could not be opened.
  static Future<bool> openSettingsFor(LocationProblem problem) {
    return switch (problem) {
      LocationProblem.servicesOff => Geolocator.openLocationSettings(),
      LocationProblem.deniedForever => Geolocator.openAppSettings(),
      _ => Future.value(false),
    };
  }
}

import 'package:latlong2/latlong.dart' show LatLng;

abstract class SafeMapController {
  /// Google Maps animates the move; OpenStreetMap jumps. [bearing] is the
  /// compass direction at the top of the screen; null keeps the current one.
  Future<void> moveTo(LatLng target, double zoom, {double? bearing});

  /// Null before the first frame.
  LatLng? get center;
}

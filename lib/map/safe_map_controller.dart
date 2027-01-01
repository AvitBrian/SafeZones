import 'package:latlong2/latlong.dart' show LatLng;

abstract class SafeMapController {
  /// Google Maps animates the move; OpenStreetMap jumps. [bearing] is the
  /// compass direction at the top of the screen; null keeps the current one,
  /// and so does a null [tilt].
  Future<void> moveTo(
    LatLng target,
    double zoom, {
    double? bearing,
    double? tilt,
  });

  /// Degrees from looking straight down; OpenStreetMap doesn't tilt.
  double get tilt;

  /// Straight down with north up, as the flag selection measures the screen.
  /// [lookBack] returns to the view before.
  Future<void> lookDown(LatLng target, double zoom);

  Future<void> lookBack();
}

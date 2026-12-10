import 'package:flutter_test/flutter_test.dart';
import 'package:safezones/map/google_safe_map.dart';
import 'package:safezones/map/safe_map.dart';

void main() {
  group('3D view zoom', () {
    double zoom(double z, bool locked) =>
        GoogleSafeMap.zoomFor(z, locked3d: locked);

    test('showing the user goes to the street-level 3D zoom', () {
      expect(zoom(SafeMap.userZoom, true), GoogleSafeMap.userZoom3d);
      expect(GoogleSafeMap.userZoom3d, greaterThan(GoogleSafeMap.zoom3d));
    });

    test('closer moves are kept, wider ones are pulled in', () {
      expect(zoom(SafeMap.dangerZoneZoom, true), SafeMap.dangerZoneZoom);
      expect(zoom(13, true), GoogleSafeMap.zoom3d);
    });

    test('without the 3D view zooms are unchanged', () {
      expect(zoom(SafeMap.userZoom, false), SafeMap.userZoom);
      expect(zoom(13, false), 13);
    });
  });
}

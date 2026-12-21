import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/location_service.dart';
import '../utils/dev_tools.dart';

/// A test location replacing the GPS, so features can be tried anywhere in
/// the city. Saved on this device only.
class DevSettings extends ChangeNotifier {
  static const String _latitudeKey = 'dev_test_latitude';
  static const String _longitudeKey = 'dev_test_longitude';

  LatLng? _testLocation;
  late final Future<void> loaded;

  DevSettings({bool enabled = devToolsEnabled}) {
    loaded = enabled ? _load() : Future<void>.value();
  }

  LatLng? get testLocation => _testLocation;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final latitude = prefs.getDouble(_latitudeKey);
    final longitude = prefs.getDouble(_longitudeKey);
    if (latitude != null && longitude != null) {
      _apply(LatLng(latitude, longitude));
    }
  }

  /// Null goes back to the GPS.
  Future<void> setTestLocation(LatLng? point) async {
    final prefs = await SharedPreferences.getInstance();
    if (point == null) {
      await prefs.remove(_latitudeKey);
      await prefs.remove(_longitudeKey);
    } else {
      await prefs.setDouble(_latitudeKey, point.latitude);
      await prefs.setDouble(_longitudeKey, point.longitude);
    }
    _apply(point);
  }

  void _apply(LatLng? point) {
    _testLocation = point;
    LocationService.testLocation = point;
    notifyListeners();
  }
}

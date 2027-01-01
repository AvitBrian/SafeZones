import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../map/map_backend.dart';
import '../utils/app_config.dart';
import '../widgets/notification_manager.dart';

class SettingsProvider extends ChangeNotifier {
  static const String _alertRadiusKey = 'alert_radius';
  static const String _soundAlertsKey = 'sound_alerts';
  static const String _emergencyContactKey = 'emergency_contact';
  static const String _contactOnWhatsAppKey = 'contact_on_whatsapp';
  static const String _darkModeKey = 'dark_mode';
  static const String _showAiPredictionsKey = 'show_ai_predictions';
  static const String _flagMaxAgeDaysKey = 'flag_max_age_days';
  static const String _showHazardsKey = 'show_hazards';
  static const String _map3dKey = 'map_3d';
  static const String _mapBackendKey = 'map_backend';
  static const String _locationTrackingKey = 'location_tracking';
  static const String _lastLatitudeKey = 'last_latitude';
  static const String _lastLongitudeKey = 'last_longitude';

  /// Days. Older flags stay in Firestore for the prediction model.
  static const List<int> flagAgeChoices = [7, 30];

  bool _darkMode = true;
  bool _locationTracking = true;
  double _alertRadius = 300;
  bool _soundAlertsEnabled = true;
  String _emergencyContact = '';
  bool _contactOnWhatsApp = true;
  bool _showAiPredictions = true;
  bool _showHazards = true;
  bool _map3d = true;
  int _flagMaxAgeDays = 30;
  LatLng? _lastPosition;

  /// The website opens on Google's 3D map when it has a key.
  MapBackend _mapBackend = kIsWeb
      ? MapBackend.google
      : MapBackend.openStreetMap;
  final bool _googleMapsAvailable;

  bool get locationTracking => _locationTracking;

  double get alertRadius => _alertRadius;

  bool get soundAlertsEnabled => _soundAlertsEnabled;

  String get emergencyContact => _emergencyContact;

  /// As the user says: no app can check another person's WhatsApp. When off,
  /// SOS sends the location by text message.
  bool get contactOnWhatsApp => _contactOnWhatsApp;

  bool get darkMode => _darkMode;

  bool get showAiPredictions => _showAiPredictions;

  bool get showHazards => _showHazards;

  /// Google Maps only: the camera stays at Google's maximum tilt, with 3D
  /// buildings, and never zooms out past where that tilt is possible.
  bool get map3d => _map3d;

  int get flagMaxAgeDays => _flagMaxAgeDays;

  /// Where the app last found the user, kept on this device (the browser's
  /// storage on the website) for the landing map to turn round.
  LatLng? get lastPosition => _lastPosition;

  MapBackend get mapBackend => _mapBackend;

  bool get googleMapsAvailable => _googleMapsAvailable;

  MapBackend get effectiveMapBackend =>
      _mapBackend == MapBackend.google && _googleMapsAvailable
      ? MapBackend.google
      : MapBackend.openStreetMap;

  late final Future<void> _loaded;

  Future<void> get loaded => _loaded;

  /// Tests pass [googleMapsAvailable]; otherwise it follows the Google keys
  /// in `config/keys.json`.
  SettingsProvider({bool? googleMapsAvailable})
    : _googleMapsAvailable = googleMapsAvailable ?? AppConfig.hasGoogleKeys {
    _loaded = _loadSettings();
  }

  /// Fields keep their defaults where nothing is saved.
  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _alertRadius = prefs.getDouble(_alertRadiusKey) ?? _alertRadius;
    _soundAlertsEnabled = prefs.getBool(_soundAlertsKey) ?? _soundAlertsEnabled;
    _emergencyContact =
        prefs.getString(_emergencyContactKey) ?? _emergencyContact;
    _contactOnWhatsApp =
        prefs.getBool(_contactOnWhatsAppKey) ?? _contactOnWhatsApp;
    _darkMode = prefs.getBool(_darkModeKey) ?? _darkMode;
    _locationTracking =
        prefs.getBool(_locationTrackingKey) ?? _locationTracking;
    _showAiPredictions =
        prefs.getBool(_showAiPredictionsKey) ?? _showAiPredictions;
    _showHazards = prefs.getBool(_showHazardsKey) ?? _showHazards;
    _map3d = prefs.getBool(_map3dKey) ?? _map3d;
    final age = prefs.getInt(_flagMaxAgeDaysKey);
    _flagMaxAgeDays = flagAgeChoices.contains(age) ? age! : _flagMaxAgeDays;
    _mapBackend = MapBackend.fromName(
      prefs.getString(_mapBackendKey) ?? _mapBackend.name,
    );
    if ((prefs.getDouble(_lastLatitudeKey), prefs.getDouble(_lastLongitudeKey))
        case (final latitude?, final longitude?)) {
      _lastPosition = LatLng(latitude, longitude);
    }
    notifyListeners();
  }

  Future<void> _save(String key, Object value) async {
    final prefs = await SharedPreferences.getInstance();
    switch (value) {
      case bool v:
        await prefs.setBool(key, v);
      case int v:
        await prefs.setInt(key, v);
      case double v:
        await prefs.setDouble(key, v);
      case String v:
        await prefs.setString(key, v);
    }
    notifyListeners();
  }

  /// Nothing on screen follows it until the next visit, so it notifies no
  /// one. Null forgets it, so the next person on a shared computer doesn't
  /// see where the last one was.
  Future<void> setLastPosition(LatLng? position) async {
    _lastPosition = position;
    final prefs = await SharedPreferences.getInstance();
    if (position == null) {
      await prefs.remove(_lastLatitudeKey);
      await prefs.remove(_lastLongitudeKey);
      return;
    }
    await prefs.setDouble(_lastLatitudeKey, position.latitude);
    await prefs.setDouble(_lastLongitudeKey, position.longitude);
  }

  Future<void> setDarkMode(bool value) {
    _darkMode = value;
    return _save(_darkModeKey, value);
  }

  /// The map screen listens and checks access again, asking for permission
  /// when turned on.
  Future<void> setLocationTracking(bool value) {
    _locationTracking = value;
    return _save(_locationTrackingKey, value);
  }

  Future<void> setAlertRadius(double value) {
    _alertRadius = value;
    return _save(_alertRadiusKey, value);
  }

  /// Only the alarm sound: the alert cards still light up near danger.
  Future<void> setSoundAlertsEnabled(bool value) {
    if (!value) NotificationManager.stopSound();
    _soundAlertsEnabled = value;
    return _save(_soundAlertsKey, value);
  }

  Future<void> setEmergencyContact(
    String contact, {
    bool onWhatsApp = true,
  }) async {
    _emergencyContact = contact;
    _contactOnWhatsApp = onWhatsApp;
    await _save(_emergencyContactKey, contact);
    await _save(_contactOnWhatsAppKey, onWhatsApp);
  }

  Future<void> setShowHazards(bool value) {
    _showHazards = value;
    return _save(_showHazardsKey, value);
  }

  Future<void> setMap3d(bool value) {
    _map3d = value;
    return _save(_map3dKey, value);
  }

  Future<void> setFlagMaxAgeDays(int days) {
    _flagMaxAgeDays = days;
    return _save(_flagMaxAgeDaysKey, days);
  }

  Future<void> setShowAiPredictions(bool value) {
    _showAiPredictions = value;
    return _save(_showAiPredictionsKey, value);
  }

  Future<void> setMapBackend(MapBackend value) {
    _mapBackend = value;
    return _save(_mapBackendKey, value.name);
  }
}

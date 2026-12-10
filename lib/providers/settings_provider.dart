import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../map/map_backend.dart';
import '../utils/app_config.dart';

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

  /// Days. Older flags stay in Firestore for the prediction model.
  static const List<int> flagAgeChoices = [7, 30];
  static const String _userConsentKey = 'user_consent';
  static const String _mapBackendKey = 'map_backend';
  static const String _locationTrackingKey = 'location_tracking';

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
  bool _userConsent = false;
  MapBackend _mapBackend = MapBackend.openStreetMap;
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

  bool get userConsent => _userConsent;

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

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _userConsent = prefs.getBool(_userConsentKey) ?? false;
    _alertRadius = prefs.getDouble(_alertRadiusKey) ?? 300;
    _soundAlertsEnabled = prefs.getBool(_soundAlertsKey) ?? true;
    _emergencyContact = prefs.getString(_emergencyContactKey) ?? '';
    _contactOnWhatsApp = prefs.getBool(_contactOnWhatsAppKey) ?? true;
    _darkMode = prefs.getBool(_darkModeKey) ?? true;
    _locationTracking = prefs.getBool(_locationTrackingKey) ?? true;
    _showAiPredictions = prefs.getBool(_showAiPredictionsKey) ?? true;
    _showHazards = prefs.getBool(_showHazardsKey) ?? true;
    _map3d = prefs.getBool(_map3dKey) ?? true;
    final age = prefs.getInt(_flagMaxAgeDaysKey);
    _flagMaxAgeDays = flagAgeChoices.contains(age) ? age! : 30;
    _mapBackend = MapBackend.fromName(prefs.getString(_mapBackendKey));
    notifyListeners();
  }

  Future<void> setDarkMode(bool value) async {
    _darkMode = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_darkModeKey, value);
    notifyListeners();
  }

  /// The map screen listens and checks access again, asking for permission
  /// when turned on.
  Future<void> setLocationTracking(bool value) async {
    _locationTracking = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_locationTrackingKey, value);
    notifyListeners();
  }

  Future<void> setAlertRadius(double value) async {
    _alertRadius = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_alertRadiusKey, value);
    notifyListeners();
  }

  Future<void> setSoundAlertsEnabled(bool value) async {
    _soundAlertsEnabled = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_soundAlertsKey, value);
    notifyListeners();
  }

  Future<void> setEmergencyContact(String contact,
      {bool onWhatsApp = true}) async {
    _emergencyContact = contact;
    _contactOnWhatsApp = onWhatsApp;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_emergencyContactKey, contact);
    await prefs.setBool(_contactOnWhatsAppKey, onWhatsApp);
    notifyListeners();
  }

  Future<void> toggleAiPredictions() async {
    _showAiPredictions = !_showAiPredictions;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showAiPredictionsKey, _showAiPredictions);
    notifyListeners();
  }

  Future<void> setShowHazards(bool value) async {
    _showHazards = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showHazardsKey, value);
    notifyListeners();
  }

  Future<void> setMap3d(bool value) async {
    _map3d = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_map3dKey, value);
    notifyListeners();
  }

  Future<void> setFlagMaxAgeDays(int days) async {
    _flagMaxAgeDays = days;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_flagMaxAgeDaysKey, days);
    notifyListeners();
  }

  Future<void> setShowAiPredictions(bool value) async {
    _showAiPredictions = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showAiPredictionsKey, value);
    notifyListeners();
  }

  Future<void> setMapBackend(MapBackend value) async {
    _mapBackend = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_mapBackendKey, value.name);
    notifyListeners();
  }

  Future<void> setUserConsent(bool value) async {
    _userConsent = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_userConsentKey, value);
    notifyListeners();
  }
}

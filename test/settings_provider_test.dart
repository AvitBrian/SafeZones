import 'package:flutter_test/flutter_test.dart';
import 'package:safezones/map/map_backend.dart';
import 'package:safezones/providers/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('starts with the defaults when nothing is saved', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsProvider();
    await settings.loaded;
    expect(settings.alertRadius, 300);
    expect(settings.showAiPredictions, isTrue);
    expect(settings.soundAlertsEnabled, isTrue);
    expect(settings.darkMode, isTrue);
    expect(settings.emergencyContact, isEmpty);
  });

  test('loads saved values', () async {
    SharedPreferences.setMockInitialValues({
      'alert_radius': 120.0,
      'show_ai_predictions': false,
      'sound_alerts': false,
      'emergency_contact': '0788000000',
    });
    final settings = SettingsProvider();
    await settings.loaded;
    expect(settings.alertRadius, 120);
    expect(settings.showAiPredictions, isFalse);
    expect(settings.soundAlertsEnabled, isFalse);
    expect(settings.emergencyContact, '0788000000');
  });

  test('saves changes and notifies listeners', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsProvider();
    await settings.loaded;
    var notified = 0;
    settings.addListener(() => notified++);

    await settings.setAlertRadius(500);
    await settings.setShowAiPredictions(false);
    await settings.setEmergencyContact('0788111111');

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getDouble('alert_radius'), 500);
    expect(prefs.getBool('show_ai_predictions'), isFalse);
    expect(prefs.getString('emergency_contact'), '0788111111');
    expect(settings.alertRadius, 500);
    expect(notified, greaterThanOrEqualTo(3));
  });

  test('toggleAiPredictions flips and persists the setting', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsProvider();
    await settings.loaded;
    await settings.toggleAiPredictions();
    expect(settings.showAiPredictions, isFalse);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('show_ai_predictions'), isFalse);
    await settings.toggleAiPredictions();
    expect(settings.showAiPredictions, isTrue);
  });

  group('map provider', () {
    test('defaults to OpenStreetMap', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider(googleMapsAvailable: true);
      await settings.loaded;
      expect(settings.mapBackend, MapBackend.openStreetMap);
      expect(settings.effectiveMapBackend, MapBackend.openStreetMap);
    });

    test('the choice is saved and read back', () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider(googleMapsAvailable: true);
      await settings.loaded;
      await settings.setMapBackend(MapBackend.google);
      expect(settings.effectiveMapBackend, MapBackend.google);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('map_backend'), 'google');
      final reopened = SettingsProvider(googleMapsAvailable: true);
      await reopened.loaded;
      expect(reopened.mapBackend, MapBackend.google);
    });

    test('falls back to OpenStreetMap without Google keys', () async {
      SharedPreferences.setMockInitialValues({'map_backend': 'google'});
      final settings = SettingsProvider(googleMapsAvailable: false);
      await settings.loaded;
      expect(settings.mapBackend, MapBackend.google);
      expect(settings.googleMapsAvailable, isFalse);
      expect(settings.effectiveMapBackend, MapBackend.openStreetMap);
    });

    test('unknown saved values read as OpenStreetMap', () {
      expect(MapBackend.fromName('bing'), MapBackend.openStreetMap);
      expect(MapBackend.fromName(null), MapBackend.openStreetMap);
      expect(MapBackend.fromName('google'), MapBackend.google);
    });
  });

  test('real-time tracking is on by default and remembered', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = SettingsProvider();
    await settings.loaded;
    expect(settings.locationTracking, isTrue);

    await settings.setLocationTracking(false);
    final reopened = SettingsProvider();
    await reopened.loaded;
    expect(reopened.locationTracking, isFalse);
  });

  test(
    'flags from the past month by default; past week is remembered',
    () async {
      SharedPreferences.setMockInitialValues({});
      final settings = SettingsProvider();
      await settings.loaded;
      expect(settings.flagMaxAgeDays, 30);

      await settings.setFlagMaxAgeDays(7);
      final reopened = SettingsProvider();
      await reopened.loaded;
      expect(reopened.flagMaxAgeDays, 7);
    },
  );

  test('an unknown saved flag age reads as a month', () async {
    SharedPreferences.setMockInitialValues({'flag_max_age_days': 12});
    final settings = SettingsProvider();
    await settings.loaded;
    expect(settings.flagMaxAgeDays, 30);
  });
}

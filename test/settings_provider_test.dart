import 'package:flutter_test/flutter_test.dart';
import 'package:safezones/map/map_backend.dart';
import 'package:safezones/providers/settings_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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

  group('map provider', () {
    test('falls back to OpenStreetMap without Google keys', () async {
      SharedPreferences.setMockInitialValues({'map_backend': 'google'});
      final settings = SettingsProvider(googleMapsAvailable: false);
      await settings.loaded;
      expect(settings.mapBackend, MapBackend.google);
      expect(settings.googleMapsAvailable, isFalse);
      expect(settings.effectiveMapBackend, MapBackend.openStreetMap);
    });
  });
}

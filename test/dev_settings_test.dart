import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/providers/dev_settings.dart';
import 'package:safezones/services/location_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => LocationService.testLocation = null);

  test('a test location replaces the GPS and is remembered', () async {
    SharedPreferences.setMockInitialValues({});
    final dev = DevSettings();
    await dev.loaded;
    expect(dev.testLocation, isNull);

    const nyabugogo = LatLng(-1.9390, 30.0450);
    await dev.setTestLocation(nyabugogo);
    expect(LocationService.testLocation, nyabugogo);
    expect(await LocationService.checkAccess(), isNull);
    final position = await LocationService.currentPosition();
    expect(position?.latitude, nyabugogo.latitude);
    expect(position?.isMocked, isTrue);

    final reopened = DevSettings();
    await reopened.loaded;
    expect(reopened.testLocation, nyabugogo);

    await reopened.setTestLocation(null);
    expect(LocationService.testLocation, isNull);
  });
}

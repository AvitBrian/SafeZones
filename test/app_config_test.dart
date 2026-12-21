import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safezones/utils/app_config.dart';

void main() {
  test('tiles default to OpenStreetMap', () {
    expect(
      AppConfig.defaultTileUrl,
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    );
    // No MAP_TILE_URL (or an empty one, as in keys.example.json) in tests.
    expect(AppConfig.mapTileUrl, AppConfig.defaultTileUrl);
    expect(AppConfig.overpassUrl, AppConfig.defaultOverpassUrl);
  });

  test('an empty or blank value means the default', () {
    expect(AppConfig.valueOrDefault('', 'fallback'), 'fallback');
    expect(AppConfig.valueOrDefault('   ', 'fallback'), 'fallback');
    expect(
      AppConfig.valueOrDefault(
        ' https://tiles.example.com/{z}/{x}/{y}.png ',
        'fallback',
      ),
      'https://tiles.example.com/{z}/{x}/{y}.png',
    );
  });

  test('the user agent names the app', () {
    expect(AppConfig.userAgentPackageName, 'com.alu.safezones');
  });

  test('flags record which app they came from', () {
    expect(AppConfig.platformName, 'android');
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(AppConfig.platformName, 'ios');
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(AppConfig.platformName, isNull);
    debugDefaultTargetPlatformOverride = null;
  });

  test('the website uses the SafeZones Firebase project by default', () {
    final options = AppConfig.firebaseWebOptions;
    expect(options.projectId, 'safezones-dc681');
    expect(options.authDomain, 'safezones-dc681.firebaseapp.com');
  });
}

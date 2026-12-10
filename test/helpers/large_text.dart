import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';
import 'package:safezones/providers/settings_provider.dart';
import 'package:safezones/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

const double largeText = 1.3;
const LatLng kigali = LatLng(-1.9441, 30.0619);

LatLng north(double metres) =>
    LatLng(kigali.latitude + metres / 111195.0, kigali.longitude);

Position userAt(LatLng point) => Position.fromMap({
      'latitude': point.latitude,
      'longitude': point.longitude,
      'timestamp': DateTime(2025, 1, 1).millisecondsSinceEpoch,
      'accuracy': 5.0,
      'altitude': 0.0,
      'altitude_accuracy': 0.0,
      'heading': 0.0,
      'heading_accuracy': 0.0,
      'speed': 0.0,
      'speed_accuracy': 0.0,
    });

/// A 360-wide phone with system text at [largeText].
void usePhoneWithLargeText(WidgetTester tester, {double height = 800}) {
  tester.view.physicalSize = Size(1080, height * 3);
  tester.view.devicePixelRatio = 3.0;
  tester.platformDispatcher.textScaleFactorTestValue = largeText;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

const themes = {'dark': true, 'light': false};

Future<SettingsProvider> loadSettings({bool darkMode = true}) async {
  SharedPreferences.setMockInitialValues({'dark_mode': darkMode});
  final settings = SettingsProvider();
  await settings.loaded;
  return settings;
}

/// Themed as `main.dart` does, in the test font.
Widget app(SettingsProvider settings, Widget child) {
  return ChangeNotifierProvider<SettingsProvider>.value(
    value: settings,
    child: Consumer<SettingsProvider>(
      builder: (context, settings, _) => MaterialApp(
        theme: AppTheme.build(Brightness.light, appFont: false),
        darkTheme: AppTheme.build(Brightness.dark, appFont: false),
        themeMode: AppTheme.modeFor(settings.darkMode),
        home: child,
      ),
    ),
  );
}

/// Tap targets: 48 x 48 on Android, 44 x 44 on iOS.
Future<void> expectAccessibleLayout(WidgetTester tester) async {
  expect(tester.takeException(), isNull,
      reason: 'no overflow at ${largeText}x text');
  await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
  await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
}

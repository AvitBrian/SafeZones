// No Firebase needed: the bar only reads settings and the zones it is given.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';
import 'package:safezones/models/hazard.dart';
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/providers/settings_provider.dart';
import 'package:safezones/widgets/map_bottom_bar.dart';
import 'package:safezones/widgets/place_search_panel.dart';
import 'package:safezones/widgets/sos_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

final zones = [
  Zone(
    id: 'flag-near',
    center: north(100),
    type: ZoneType.flag,
    userId: 'user-1',
    dangerTag: 'Theft',
  ),
  Zone(
    id: 'ai-near',
    center: north(200),
    type: ZoneType.flag,
    userId: Zone.aiUserId,
    source: Zone.modelSource,
    dangerTag: 'Assault',
    confidence: 0.8,
  ),
  Zone(
    id: 'flag-far',
    center: north(3000),
    type: ZoneType.flag,
    userId: 'user-2',
    dangerTag: 'Accident',
  ),
];

Future<SettingsProvider> loadSettings(Map<String, Object> saved) async {
  SharedPreferences.setMockInitialValues(saved);
  final settings = SettingsProvider();
  await settings.loaded;
  return settings;
}

/// 360 x 800: the default 800 x 600 test surface is too short for the sheet.
void usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.reset);
}

Widget panel(
  SettingsProvider settings,
  List<Zone> zones, {
  List<Hazard> hazards = const [],
}) {
  return ChangeNotifierProvider<SettingsProvider>.value(
    value: settings,
    child: MaterialApp(
      home: MapBottomBar(
        userLocation: userAt(kigali),
        dangerZones: zones,
        onSearch: () {},
        onFlag: () {},
        onSafePlaces: () {},
        onProfile: () {},
        hazards: hazards,
        body: const Scaffold(),
      ),
    ),
  );
}

void main() {
  testWidgets('badge counts flags and predictions inside the alert radius', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final semantics = tester.ensureSemantics();
    final settings = await loadSettings({});
    await tester.pumpWidget(panel(settings, zones));
    await tester.pumpAndSettle();

    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('Search'), findsOneWidget);
    expect(find.bySemanticsLabel('Flag a place where you are'), findsOneWidget);
    // flag at 100 m and prediction at 200 m are within the default 300 m.
    expect(
      find.bySemanticsLabel(RegExp('Alerts: 2 nearby zones')),
      findsOneWidget,
    );

    // The sheet lists only the zones within the alert radius, so the flag
    // 3 km away is not in it.
    await tester.tap(find.text('Alerts'));
    await tester.pumpAndSettle();
    expect(find.text('Nearby Alerts'), findsOneWidget);
    expect(find.text('2 active zones'), findsOneWidget);
    expect(find.text('Predicted: Assault'), findsOneWidget);
    expect(find.textContaining('AI prediction'), findsOneWidget);
    expect(find.text('Flagged Zone'), findsOneWidget);
    expect(find.text('3.0 km away'), findsNothing);
    semantics.dispose();
  });

  testWidgets('hidden predictions are not counted', (tester) async {
    usePhoneScreen(tester);
    final semantics = tester.ensureSemantics();
    final settings = await loadSettings({'show_ai_predictions': false});
    await tester.pumpWidget(panel(settings, zones));
    await tester.pumpAndSettle();

    expect(
      find.bySemanticsLabel(RegExp('Alerts: 1 nearby zone')),
      findsOneWidget,
    );
    expect(find.text('Predicted: Assault'), findsNothing);
    semantics.dispose();
  });

  testWidgets('with nothing nearby there is no badge and Alerts says so', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final semantics = tester.ensureSemantics();
    final settings = await loadSettings({});
    await tester.pumpWidget(panel(settings, [zones.last]));
    await tester.pumpAndSettle();

    expect(find.text('Profile'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Alerts: none nearby')),
      findsOneWidget,
    );
    await tester.tap(find.text('Alerts'));
    await tester.pump();
    expect(find.text('No alerts within 300 m of you'), findsOneWidget);
    expect(find.text('Nearby Alerts'), findsNothing);
    semantics.dispose();
  });

  testWidgets('SOS opens three choices and asks for a contact first', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final settings = await loadSettings({});
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settings,
        child: MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomRight,
              child: SosButton(userLocation: userAt(kigali)),
            ),
          ),
        ),
      ),
    );

    expect(find.text('Call my contact'), findsNothing);
    await tester.tap(find.text('SOS'));
    await tester.pumpAndSettle();
    expect(find.text('Call my contact'), findsOneWidget);
    expect(find.text('WhatsApp my location'), findsOneWidget);
    expect(find.text('Call 112'), findsOneWidget);

    // No contact saved yet: no call, a note instead.
    await tester.tap(find.text('Call my contact'));
    await tester.pump();
    expect(
      find.text('Set an emergency contact in Settings first'),
      findsOneWidget,
    );
  });

  testWidgets('a contact without WhatsApp gets a text message instead', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final settings = await loadSettings({
      'emergency_contact': '0788123456',
      'contact_on_whatsapp': false,
    });
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: settings,
        child: MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.bottomRight,
              child: SosButton(userLocation: userAt(kigali)),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('SOS'));
    await tester.pumpAndSettle();
    expect(find.text('Text my location'), findsOneWidget);
    expect(find.text('WhatsApp my location'), findsNothing);
  });

  test('contacts become international Rwandan numbers', () {
    expect(rwandaNumber('0788 123 456'), '250788123456');
    expect(rwandaNumber('+250 788 123 456'), '250788123456');
    expect(rwandaNumber('788123456'), '250788123456');
  });

  testWidgets('with no reported danger, Alerts lists possible hazards', (
    tester,
  ) async {
    usePhoneScreen(tester);
    final settings = await loadSettings({});
    final junction = Hazard(
      HazardKind.road,
      north(400),
      60,
      'Junction: KN 3 Rd and KG 7 Ave',
      'Busy junction with no lights',
    );
    await tester.pumpWidget(panel(settings, [zones.last], hazards: [junction]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Alerts'));
    await tester.pumpAndSettle();
    expect(find.text('No reported danger'), findsOneWidget);
    expect(find.text('Junction: KN 3 Rd and KG 7 Ave'), findsOneWidget);
  });

  testWidgets('search opens over the map and closes again', (tester) async {
    usePhoneScreen(tester);
    var closed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlaceSearchPanel(
            dark: true,
            onPicked: (_) {},
            onClose: () => closed = true,
          ),
        ),
      ),
    );
    expect(
      find.text('Type a neighbourhood, street or landmark.'),
      findsOneWidget,
    );
    await tester.tap(find.byTooltip('Close search'));
    expect(closed, isTrue);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:safezones/models/hazard.dart';
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/widgets/alerts_sheet.dart';
import 'package:safezones/widgets/notification_manager.dart';
import 'package:safezones/widgets/places_card.dart';

const LatLng user = LatLng(-1.9441, 30.0619);

LatLng north(double metres) =>
    LatLng(user.latitude + metres / 111195.0, user.longitude);

final zones = [
  Zone(id: 'far-flag', center: north(900), type: ZoneType.flag),
  Zone(id: 'near-flag', center: north(200), type: ZoneType.flag),
];

final hazards = [
  Hazard(HazardKind.bus, north(500), 0, 'Zindiro', ''),
  Hazard(HazardKind.road, north(2000), 0, 'Too far', ''),
  Hazard(HazardKind.police, north(100), 0, 'Police post', ''),
];

void main() {
  test('dangers follow the place looked at, the alarm on top', () {
    List<String> order(LatLng from, {String? alerting}) => [
      for (final danger in dangersInOrder(
        zones: zones,
        hazards: hazards,
        from: from,
        alerting: alerting,
      ))
        danger.zone?.id ?? danger.hazard!.title,
    ];

    expect(order(user), ['near-flag', 'Zindiro', 'far-flag']);
    expect(order(user, alerting: 'far-flag'), [
      'far-flag',
      'near-flag',
      'Zindiro',
    ]);
    // Exploring 10 km away, the zones near the user drop off the list.
    expect(order(north(10000)), isEmpty);
    expect(order(north(10000), alerting: 'near-flag'), ['near-flag']);
  });

  testWidgets('an alarm opens the dangers, even with the list hidden', (
    tester,
  ) async {
    addTearDown(() => NotificationManager.alertingZone.value = null);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesCard(
            places: [hazards.last],
            loadingPlaces: false,
            noPlaces: '',
            placesFrom: user,
            onPlaceSelected: (_) {},
            onWalk: (_) {},
            zones: zones,
            userId: null,
            hazards: hazards,
            onZoneSelected: (_) {},
            onHazardSelected: (_) {},
            onReportHazard: (_) {},
            onFlag: () {},
          ),
        ),
      ),
    );
    expect(find.text('Police post'), findsOneWidget);
    await tester.tap(find.byTooltip('Hide safe places'));
    await tester.pumpAndSettle();
    expect(find.text('Police post'), findsNothing);

    NotificationManager.alertingZone.value = 'far-flag';
    await tester.pumpAndSettle();
    expect(find.text('Tap to silence the alarm'), findsOneWidget);
    expect(find.text('Zindiro'), findsOneWidget);
  });
}

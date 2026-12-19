import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safezones/models/hazard.dart';
import 'package:safezones/screens/map_screen.dart';
import 'package:safezones/widgets/safe_places_sheet.dart';

void main() {
  test('only the website on a wide screen gets the floating layout', () {
    expect(MapScreen.wideLayout(const Size(1440, 900), web: true), isTrue);
    expect(MapScreen.wideLayout(const Size(800, 900), web: true), isFalse);
    expect(MapScreen.wideLayout(const Size(1440, 900), web: false), isFalse);
  });

  testWidgets('the safe places card marks the place being walked to',
      (tester) async {
    const hospital = Hazard(HazardKind.health, LatLng(-1.952, 30.06), 50,
        'King Faisal Hospital', '');
    const police =
        Hazard(HazardKind.police, LatLng(-1.948, 30.06), 50, 'Remera Police', '');
    Hazard? walked;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SafePlacesList(
          places: const [hospital, police],
          busy: false,
          message: '',
          from: const LatLng(-1.95, 30.06),
          dark: true,
          labelledWalk: true,
          walkingTo: hospital.id,
          onSelected: (_) {},
          onWalk: (place) => walked = place,
        ),
      ),
    ));

    expect(find.text('Walking'), findsOneWidget);
    Size button(String label) => tester.getSize(find.ancestor(
        of: find.text(label), matching: find.bySubtype<FilledButton>()));
    expect(button('Walking'), button('Walk there'));
    await tester.tap(find.text('Walk there'));
    expect(walked, police);
  });
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/map/google_safe_map.dart';
import 'package:safezones/map/map_items.dart';
import 'package:safezones/map/osm_safe_map.dart';
import 'package:safezones/map/zone_map_items.dart';
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/widgets/osm_attribution.dart';

const LatLng kigali = LatLng(-1.9441, 30.0619);

Zone userFlag(String? tag) => Zone(
  id: 'f',
  center: kigali,
  type: ZoneType.flag,
  userId: 'u',
  dangerTag: tag,
);

Zone prediction({double? zoneProbability, String? tag = 'Theft'}) => Zone(
  id: 'ai_0_12_evening',
  center: kigali,
  type: ZoneType.flag,
  userId: Zone.aiUserId,
  source: Zone.modelSource,
  dangerTag: tag,
  zoneProbability: zoneProbability,
);

Zone dangerZone(double dangerLevel) => Zone(
  id: 'danger_1',
  center: kigali,
  type: ZoneType.dangerZone,
  radius: 120,
  dangerLevel: dangerLevel,
);

void main() {
  group('zone markers', () {
    test('predictions use the prediction icon', () {
      expect(
        ZoneMapItems.avatarPathFor(prediction(), near: true),
        'assets/avatars/prediction.png',
      );
    });

    test('user flags use the danger type icon, "near" inside the radius', () {
      expect(
        ZoneMapItems.avatarPathFor(userFlag('Theft'), near: false),
        'assets/avatars/theft.png',
      );
      expect(
        ZoneMapItems.avatarPathFor(userFlag('Natural Hazard'), near: true),
        'assets/avatars/hazard_near.png',
      );
      expect(
        ZoneMapItems.avatarPathFor(userFlag('Fire'), near: false),
        'assets/avatars/default.png',
      );
      expect(
        ZoneMapItems.avatarPathFor(userFlag(null), near: true),
        'assets/avatars/default.png',
      );
    });

    test('popup text for flags and predictions', () {
      expect(
        ZoneMapItems.markerFor(userFlag('Assault'), near: false).popupText,
        'Danger: Assault',
      );
      expect(
        ZoneMapItems.markerFor(
          prediction(zoneProbability: 0.62),
          near: false,
        ).popupText,
        'Predicted danger\n62% likelihood, most likely Theft',
      );
      expect(
        ZoneMapItems.markerFor(prediction(tag: null), near: false).popupText,
        'Predicted danger',
      );
    });

    // Opacity where all [rings] overlap, as the map draws them.
    double overlap(List<SafeMapCircle> rings) =>
        1 - rings.fold(1.0, (left, ring) => left * (1 - ring.fillColor.a));

    test('danger zones fade out like heat, without an outline', () {
      final rings = ZoneMapItems.circlesFor(dangerZone(0.5));
      expect(rings, hasLength(ZoneMapItems.heatRings));
      expect(rings.map((r) => r.center).toSet(), {kigali});
      expect(rings.first.radiusMeters, closeTo(120 * 0.35, 0.001));
      expect(rings.last.radiusMeters, closeTo(120 * 1.2, 0.001));
      expect(rings.every((r) => r.strokeWidth == 0), isTrue);
      expect(rings.map((r) => r.id).toSet(), hasLength(rings.length));
      // Centre: every ring overlaps. Outer band: only the last ring.
      expect(overlap(rings), closeTo(0.5 * 0.75, 0.001));
      expect(rings.last.fillColor.a, lessThan(0.05));
      // Each band outwards is lighter than the one inside it.
      for (var i = 1; i < rings.length; i++) {
        expect(
          overlap(rings.sublist(i)),
          lessThan(overlap(rings.sublist(i - 1))),
        );
      }
      expect(
        overlap(ZoneMapItems.circlesFor(dangerZone(1.5))),
        closeTo(0.75, 0.001),
      );
    });
  });

  group('OpenStreetMap conversion', () {
    final marker = ZoneMapItems.markerFor(
      prediction(zoneProbability: 0.62),
      near: false,
    );

    test('markers sit above their point, without keys', () {
      final osm = OsmSafeMap.toMarker(marker);
      expect(osm.point, kigali);
      expect(osm.width, ZoneMapItems.markerSize);
      expect(osm.alignment, Alignment.topCenter);
      // A key would repeat when the world is drawn twice at low zoom.
      expect(osm.key, isNull);
    });

    test('circles keep the radius in metres', () {
      final circle = OsmSafeMap.toCircle(
        ZoneMapItems.circlesFor(dangerZone(.5)).last,
      );
      expect(circle, isA<fm.CircleMarker>());
      expect(circle.radius, closeTo(144, 0.001));
      expect(circle.useRadiusInMeter, isTrue);
      expect(circle.borderStrokeWidth, 0);
    });
  });

  group('Google Maps conversion', () {
    final marker = ZoneMapItems.markerFor(
      prediction(zoneProbability: 0.62),
      near: false,
    );

    test('markers keep id, position and popup', () {
      final google = GoogleSafeMap.toMarker(
        marker,
        gm.BitmapDescriptor.defaultMarker,
      );
      expect(google.markerId, const gm.MarkerId('ai_0_12_evening'));
      expect(google.position, const gm.LatLng(-1.9441, 30.0619));
      expect(google.anchor, const Offset(0.5, 1.0));
      expect(google.infoWindow.title, 'Predicted danger');
      expect(google.infoWindow.snippet, '62% likelihood, most likely Theft');
    });

    test('circles keep the radius in metres', () {
      final circle = GoogleSafeMap.toCircle(
        ZoneMapItems.circlesFor(dangerZone(.5)).last,
      );
      expect(circle.circleId, const gm.CircleId('danger_1_heat7'));
      expect(circle.radius, closeTo(144, 0.001));
      expect(circle.strokeWidth, 0);
    });

    test('coordinates convert both ways', () {
      final there = GoogleSafeMap.toGoogleLatLng(kigali);
      expect(GoogleSafeMap.fromGoogleLatLng(there), kigali);
    });

    test('icons are cached per asset and size', () {
      const user = SafeMapMarker(
        id: 'u',
        point: kigali,
        iconAsset: 'assets/avatars/user.png',
        size: 56,
        title: 'You are here',
      );
      expect(GoogleSafeMap.iconKey(user), 'assets/avatars/user.png@88.0');
    });

    test('Google draws zone icons at 100 and the user at 88', () {
      const zone = SafeMapMarker(
        id: 'z',
        point: kigali,
        iconAsset: 'assets/avatars/theft.png',
        size: ZoneMapItems.markerSize,
        title: 'Danger: Theft',
      );
      expect(GoogleSafeMap.iconSize(zone), 100);
    });
  });

  testWidgets('the OpenStreetMap attribution is shown', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: OsmAttribution())),
    );
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
  });
}

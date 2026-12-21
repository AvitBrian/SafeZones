import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/map/google_safe_map.dart';
import 'package:safezones/map/osm_safe_map.dart';
import 'package:safezones/map/zone_map_items.dart';
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/widgets/remove_flag_dialogs.dart';

const LatLng kigali = LatLng(-1.9441, 30.0619);

Zone flagBy(String? userId) => Zone(
  id: 'f1',
  center: kigali,
  type: ZoneType.flag,
  userId: userId,
  dangerTag: 'Theft',
);

void main() {
  group('Removed flags', () {
    test('documents marked hidden are read as hidden', () {
      final data = {'latitude': -1.94, 'longitude': 30.06, 'userId': 'u'};
      expect(Zone.fromMap('a', data).hidden, isFalse);
      expect(Zone.fromMap('b', {...data, 'hidden': true}).hidden, isTrue);
    });

    test('only the user who placed a flag owns it', () {
      expect(flagBy('u').isOwnFlag('u'), isTrue);
      expect(flagBy('u').isOwnFlag('someone else'), isFalse);
      expect(flagBy('u').isOwnFlag(null), isFalse);
      expect(flagBy('').isOwnFlag(''), isFalse);
      expect(flagBy(Zone.aiUserId).isOwnFlag(Zone.aiUserId), isFalse);
    });
  });

  group('Tapping your own flag', () {
    final marker = ZoneMapItems.markerFor(
      flagBy('u'),
      near: false,
    ).withDetailsTap();

    test('Google calls back instead of showing the popup', () {
      String? tapped;
      final google = GoogleSafeMap.toMarker(
        marker,
        gm.BitmapDescriptor.defaultMarker,
        onTap: (id) => tapped = id,
      );
      expect(google.consumeTapEvents, isTrue);
      expect(google.infoWindow.title, isNull);
      google.onTap!();
      expect(tapped, 'f1');
    });

    test('other markers keep their popup', () {
      final plain = ZoneMapItems.markerFor(flagBy('u'), near: false);
      final google = GoogleSafeMap.toMarker(
        plain,
        gm.BitmapDescriptor.defaultMarker,
        onTap: (_) {},
      );
      expect(google.consumeTapEvents, isFalse);
      expect(google.infoWindow.title, 'Danger: Theft');
    });

    testWidgets('OpenStreetMap calls back on tap', (tester) async {
      String? tapped;
      final osm = OsmSafeMap.toMarker(marker, onTap: (id) => tapped = id);
      // flutter_map gives the marker its size; the image has none of its own
      // until the asset loads.
      await tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: SizedBox.square(dimension: marker.size, child: osm.child),
          ),
        ),
      );
      await tester.tap(find.byType(Image));
      expect(tapped, 'f1');
    });
  });

  test('placedAgo counts calendar days', () {
    final now = DateTime(2026, 12, 7, 0, 30);
    expect(placedAgo(null, now), isNull);
    expect(placedAgo(DateTime(2026, 12, 7, 0, 1), now), 'Placed today');
    expect(placedAgo(DateTime(2026, 12, 6, 23, 50), now), 'Placed yesterday');
    expect(placedAgo(DateTime(2026, 12, 2, 12), now), 'Placed 5 days ago');
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/models/zone_clustering.dart';

const LatLng kigali = LatLng(-1.9441, 30.0619);

List<Zone> flagsAround(
  LatLng origin,
  int count, {
  double spreadMetres = 40,
  String prefix = 'f',
}) {
  return List.generate(count, (i) {
    final offset = spreadMetres * i / (count == 1 ? 1 : count - 1);
    return Zone(
      id: '$prefix$i',
      center: LatLng(origin.latitude + offset / 111195.0, origin.longitude),
      type: ZoneType.flag,
      userId: 'user-$i',
      dangerTag: 'Theft',
    );
  });
}

void main() {
  test('fewer than five nearby flags make no danger zone', () {
    expect(ZoneClustering.perform(flagsAround(kigali, 4)), isEmpty);
  });

  test('five nearby flags make one danger zone counting each flag once', () {
    final clusters = ZoneClustering.perform(flagsAround(kigali, 5));
    expect(clusters, hasLength(1));
    expect(clusters.single.count, 5);
    expect(clusters.single.type, ZoneType.dangerZone);
    expect(clusters.single.radius, inInclusiveRange(40, 500));
  });

  test('two separate groups make two danger zones', () {
    final farAway = LatLng(kigali.latitude + 2000 / 111195.0, kigali.longitude);
    final zones = [
      ...flagsAround(kigali, 5, prefix: 'a'),
      ...flagsAround(farAway, 6, prefix: 'b'),
    ];
    final clusters = ZoneClustering.perform(zones);
    expect(clusters, hasLength(2));
    expect(clusters.map((c) => c.count).toList()..sort(), [5, 6]);
  });
}

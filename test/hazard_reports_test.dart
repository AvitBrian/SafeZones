import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/hazard.dart';
import 'package:safezones/services/firestore_service.dart';

void main() {
  test('a report hides only that hazard, and only for its reporter', () async {
    final db = FakeFirebaseFirestore();
    final service = FirestoreService(db: db);
    const forest = Hazard(
      HazardKind.wild,
      LatLng(-1.95, 30.06),
      300,
      'Forest',
      'Few people around.',
    );
    await service.reportHazard(forest, 'u1', 'missing', '');
    await db.collection('hiddenHazards').doc('shown again').set({
      'hidden': false,
    });
    await db.collection('hiddenHazards').doc('checked').set({'hidden': true});

    // firestore.rules only accepts this id.
    final saved = await db
        .collection('hazardReports')
        .doc('${forest.id}_u1')
        .get();
    expect(saved.exists, isTrue);
    expect(await service.reportedHazards('u1'), {forest.id});
    expect(await service.reportedHazards('u2'), isEmpty);
    expect(await service.hiddenHazards(), {'checked'});
  });
}

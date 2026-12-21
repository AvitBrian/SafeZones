import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/services/firestore_service.dart';
import 'package:safezones/widgets/remove_flag_dialogs.dart';

Zone flagBy(String? userId) => Zone(
  id: 'f1',
  center: const LatLng(-1.9441, 30.0619),
  type: ZoneType.flag,
  userId: userId,
  dangerTag: 'Theft',
);

void main() {
  test('only the user who placed a flag owns it', () {
    expect(flagBy('u').isOwnFlag('u'), isTrue);
    expect(flagBy('u').isOwnFlag('someone else'), isFalse);
    expect(flagBy('u').isOwnFlag(null), isFalse);
    expect(flagBy('').isOwnFlag(''), isFalse);
    expect(flagBy(Zone.aiUserId).isOwnFlag(Zone.aiUserId), isFalse);
  });

  test('placedAgo counts calendar days', () {
    final now = DateTime(2026, 12, 7, 0, 30);
    expect(placedAgo(null, now), isNull);
    expect(placedAgo(DateTime(2026, 12, 7, 0, 1), now), 'Placed today');
    expect(placedAgo(DateTime(2026, 12, 6, 23, 50), now), 'Placed yesterday');
    expect(placedAgo(DateTime(2026, 12, 2, 12), now), 'Placed 5 days ago');
  });

  test('hiding a user\'s flags leaves everyone else\'s alone', () async {
    final db = FakeFirebaseFirestore();
    final flags = db.collection('flaggedZones');
    await flags.doc('mine').set({'userId': 'u1'});
    await flags.doc('mine, removed before').set({
      'userId': 'u1',
      'hidden': true,
    });
    await flags.doc('theirs').set({'userId': 'u2'});

    expect(await FirestoreService(db: db).hideUserFlags('u1'), 1);
    final mine = (await flags.doc('mine').get()).data()!;
    expect(mine['hidden'], isTrue);
    expect(mine['hiddenAt'], isA<Timestamp>());
    expect(
      (await flags.doc('theirs').get()).data()!.containsKey('hidden'),
      isFalse,
    );
  });
}

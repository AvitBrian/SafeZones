import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/zone_clustering.dart';
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/models/zone_queries.dart';

const LatLng kigali = LatLng(-1.9441, 30.0619);

/// 111195 m per degree of latitude, for the model's 6371 km earth radius.
LatLng north(LatLng origin, double metres) =>
    LatLng(origin.latitude + metres / 111195.0, origin.longitude);

Zone flag(String id, LatLng center, {String? userId = 'user-1'}) => Zone(
  id: id,
  center: center,
  type: ZoneType.flag,
  userId: userId,
  dangerTag: 'Theft',
);

Zone prediction(
  String id,
  LatLng center, {
  double radius = 0,
  String? timeOfDay,
  DateTime? expiresAt,
  double confidence = 0.8,
}) => Zone(
  id: id,
  center: center,
  type: ZoneType.flag,
  userId: Zone.aiUserId,
  source: Zone.modelSource,
  dangerTag: 'Assault',
  radius: radius,
  timeOfDay: timeOfDay,
  expiresAt: expiresAt,
  confidence: confidence,
);

void main() {
  group('calculateDistance', () {
    test('is zero for the same point', () {
      expect(Zone.calculateDistance(kigali, kigali), 0);
    });

    test('one degree of latitude is about 111 km', () {
      final d = Zone.calculateDistance(
        const LatLng(0, 30),
        const LatLng(1, 30),
      );
      expect(d, closeTo(111195, 50));
    });

    test('is symmetric', () {
      final a = north(kigali, 750);
      expect(
        Zone.calculateDistance(kigali, a),
        closeTo(Zone.calculateDistance(a, kigali), 1e-6),
      );
      expect(Zone.calculateDistance(kigali, a), closeTo(750, 1));
    });
  });

  group('overlapsWith', () {
    test('zones closer than the sum of their radii overlap', () {
      final a = Zone(
        id: 'a',
        center: kigali,
        type: ZoneType.dangerZone,
        radius: 100,
      );
      final b = Zone(
        id: 'b',
        center: north(kigali, 150),
        type: ZoneType.dangerZone,
        radius: 100,
      );
      expect(a.overlapsWith(b), isTrue);
      expect(b.overlapsWith(a), isTrue);
    });

    test('zones further apart than the sum of their radii do not', () {
      final a = Zone(
        id: 'a',
        center: kigali,
        type: ZoneType.dangerZone,
        radius: 100,
      );
      final b = Zone(
        id: 'b',
        center: north(kigali, 250),
        type: ZoneType.dangerZone,
        radius: 100,
      );
      expect(a.overlapsWith(b), isFalse);
    });
  });

  group('combineZones', () {
    test('weights the centre by count and sums counts', () {
      final a = Zone(
        id: 'a',
        center: const LatLng(0, 0),
        type: ZoneType.dangerZone,
        radius: 50,
        dangerLevel: 0.3,
        count: 3,
      );
      final b = Zone(
        id: 'b',
        center: const LatLng(4, 4),
        type: ZoneType.dangerZone,
        radius: 120,
        dangerLevel: 0.9,
        count: 1,
      );
      final c = ZoneClustering.combineZones(a, b);
      expect(c.center.latitude, closeTo(1.0, 1e-9));
      expect(c.center.longitude, closeTo(1.0, 1e-9));
      expect(c.count, 4);
      expect(c.radius, 120);
      expect(c.dangerLevel, 1.0); // clamped
      expect(c.type, ZoneType.dangerZone);
      expect(c.id, 'merged_a_b');
    });
  });

  group('Zone.fromMap', () {
    test('reads a user flag as written by addFlaggedZone', () {
      final zone = Zone.fromMap('doc1', {
        'latitude': -1.95,
        'longitude': 30.06,
        'location': const GeoPoint(-1.95, 30.06),
        'dangerTag': 'Theft',
        'timeOfDay': 'evening',
        'createdAt': Timestamp.fromDate(DateTime.utc(2025, 4, 1, 18)),
        'userId': 'user-1',
        'policeDistance': 320.5,
        'hospitalDistance': 1200,
        'buildingDistance': 25.0,
        'weatherData': {
          'weather': [
            {'main': 'Rain'},
          ],
        },
      });
      expect(zone.id, 'doc1');
      expect(zone.center, const LatLng(-1.95, 30.06));
      expect(zone.type, ZoneType.flag);
      expect(zone.isAiPrediction, isFalse);
      expect(zone.radius, 0);
      expect(zone.count, 1);
      expect(zone.hospitalDistance, 1200.0);
      expect(zone.upVotes, 0);
      expect(zone.voteIds, isEmpty);
      expect(zone.weatherData!['weather'][0]['main'], 'Rain');
      expect(
        zone.createdAt!.isAtSameMomentAs(DateTime.utc(2025, 4, 1, 18)),
        isTrue,
      );
      expect(zone.expiresAt, isNull);
    });

    test('reads an AI prediction with integer numbers', () {
      // A Python writer stores 300 and 1 as integers; they must still
      // arrive as doubles.
      final zone = Zone.fromMap('ai1', {
        'latitude': -2,
        'longitude': 30,
        'location': const GeoPoint(-2, 30),
        'userId': 'AI',
        'dangerTag': 'Assault',
        'confidence': 1,
        'dangerLevel': 1,
        'radius': 300,
        'count': 4.0,
        'timeOfDay': 'night',
        'policeDistance': 800,
        'hospitalDistance': 900,
        'buildingDistance': 40,
        'upVotes': 0,
        'downVotes': 0,
        'voteIds': <String, dynamic>{},
        'source': 'model',
        'expiresAt': Timestamp.fromDate(DateTime.utc(2030, 1, 1)),
      });
      expect(zone.isAiPrediction, isTrue);
      expect(zone.center, const LatLng(-2.0, 30.0));
      expect(zone.radius, 300.0);
      expect(zone.confidence, 1.0);
      expect(zone.dangerLevel, 1.0);
      expect(zone.count, 4);
      expect(zone.source, 'model');
      expect(
        zone.expiresAt!.isAtSameMomentAs(DateTime.utc(2030, 1, 1)),
        isTrue,
      );
    });

    test('reads the prediction service sample document', () {
      // Fields as written by server/ (see server/README.md); the extra
      // window and grid fields are ignored.
      final zone = Zone.fromMap('ai_0_12_evening', {
        'latitude': -1.9775,
        'longitude': 30.1025,
        'location': const GeoPoint(-1.9775, 30.1025),
        'userId': 'AI',
        'dangerTag': 'Theft',
        'confidence': 0.893,
        'dangerLevel': 1.0,
        'radius': 393.0,
        'count': 262,
        'timeOfDay': 'evening',
        'policeDistance': 1989.9,
        'hospitalDistance': 3616.2,
        'buildingDistance': 19.1,
        'upVotes': 0,
        'downVotes': 0,
        'voteIds': <String, dynamic>{},
        'source': 'model',
        'modelVersion': 'hotspot+classifier-0.1.0',
        'createdAt': Timestamp.fromDate(DateTime.utc(2025, 3, 31, 22)),
        'expiresAt': Timestamp.fromDate(DateTime.utc(2025, 4, 1, 23)),
        'method': 'hotspot+classifier',
        'zoneProbability': 0.946,
        'tagProbability': 0.944,
        'windowStartHour': 17,
        'windowEndHour': 21,
        'gridId': '0_12',
      });
      expect(zone.isAiPrediction, isTrue);
      expect(zone.radius, 393.0);
      expect(zone.count, 262);
      expect(zone.zoneProbability, 0.946);
      expect(zone.tagProbability, 0.944);
      expect(zone.zoneScore, 0.946);
      expect(zone.timeOfDay, 'evening');
      expect(zone.isExpired(DateTime.utc(2025, 4, 1, 22)), isFalse);
      expect(zone.isExpired(DateTime.utc(2025, 4, 2)), isTrue);
    });

    test('falls back to the location GeoPoint', () {
      final zone = Zone.fromMap('g', {
        'location': const GeoPoint(-1.9, 30.1),
        'userId': 'AI',
      });
      expect(zone.center, const LatLng(-1.9, 30.1));
    });

    test('throws FormatException without a position', () {
      expect(
        () => Zone.fromMap('bad', {'userId': 'AI'}),
        throwsA(isA<FormatException>()),
      );
    });

    test('ignores a malformed voteIds field', () {
      final zone = Zone.fromMap('v', {
        'latitude': 0,
        'longitude': 0,
        'voteIds': [],
      });
      expect(zone.voteIds, isEmpty);
    });
  });

  group('visibleZones', () {
    // 18:30 in Kigali, so the tests pass in any time zone.
    final evening = DateTime.utc(2025, 4, 1, 16, 30);
    final userFlag = flag('u', kigali);

    test('hides predictions when the setting is off', () {
      final zones = [userFlag, prediction('p', kigali)];
      final visible = ZoneQueries.visibleZones(
        zones,
        showAiPredictions: false,
        now: evening,
      );
      expect(visible.map((z) => z.id), ['u']);
    });

    test('hides expired predictions', () {
      final zones = [
        prediction(
          'old',
          kigali,
          expiresAt: evening.subtract(const Duration(minutes: 1)),
        ),
        prediction(
          'new',
          kigali,
          expiresAt: evening.add(const Duration(hours: 1)),
        ),
      ];
      final visible = ZoneQueries.visibleZones(
        zones,
        showAiPredictions: true,
        now: evening,
      );
      expect(visible.map((z) => z.id), ['new']);
    });

    test('shows only the current time-of-day window', () {
      final zones = [
        prediction('morning', kigali, timeOfDay: 'morning'),
        prediction('evening', kigali, timeOfDay: 'evening'),
        prediction('allday', kigali),
        userFlag,
      ];
      final visible = ZoneQueries.visibleZones(
        zones,
        showAiPredictions: true,
        now: evening,
      );
      expect(visible.map((z) => z.id).toSet(), {'evening', 'allday', 'u'});
    });

    test('picks the window in Kigali time, not the phone\'s', () {
      final zone = prediction('evening', kigali, timeOfDay: 'evening');
      // 17:30 UTC is 19:30 in Kigali; 22:00 UTC is midnight there.
      expect(zone.isValidAt(DateTime.utc(2025, 4, 1, 17, 30)), isTrue);
      expect(
        zone.isValidAt(DateTime.utc(2025, 4, 1, 17, 30).toLocal()),
        isTrue,
      );
      expect(zone.isValidAt(DateTime.utc(2025, 4, 1, 22)), isFalse);
    });

    test('hides AI documents not written by the current service', () {
      // Older AI documents have userId "AI" but no source and no expiry.
      final legacy = Zone(
        id: 'legacy',
        center: kigali,
        type: ZoneType.flag,
        userId: Zone.aiUserId,
        confidence: 0.9,
      );
      expect(legacy.isValidAt(evening), isFalse);
      expect(
        ZoneQueries.visibleZones(
          [legacy, userFlag],
          showAiPredictions: true,
          now: evening,
        ).map((z) => z.id),
        ['u'],
      );
    });

    test('never hides user flags by time of day', () {
      final f = Zone(
        id: 'f',
        center: kigali,
        type: ZoneType.flag,
        userId: 'user-1',
        timeOfDay: 'morning',
      );
      expect(
        ZoneQueries.visibleZones([f], showAiPredictions: false, now: evening),
        [f],
      );
    });
  });

  group('distance ranking and alert radius', () {
    test('ranks flags and predictions together, nearest first', () {
      final zones = [
        flag('far', north(kigali, 900)),
        prediction('mid', north(kigali, 400)),
        flag('near', north(kigali, 50)),
      ];
      final ranked = ZoneQueries.rankByDistance(zones, kigali);
      expect(ranked.map((z) => z.id), ['near', 'mid', 'far']);
    });

    test('uses the distance to the edge of a zone', () {
      // The prediction's centre is further away, but its 300 m radius puts
      // its edge 100 m from the user, closer than the flag at 200 m.
      final zones = [
        flag('flag', north(kigali, 200)),
        prediction('big', north(kigali, 400), radius: 300),
      ];
      final ranked = ZoneQueries.rankByDistance(zones, kigali);
      expect(ranked.first.id, 'big');
      expect(ranked.first.edgeDistanceFrom(kigali), closeTo(100, 1));
    });

    test('alert radius applies to predictions as well as flags', () {
      final zones = [
        flag('flag-in', north(kigali, 250)),
        prediction('ai-in', north(kigali, 280)),
        prediction('ai-out', north(kigali, 350)),
        flag('flag-out', north(kigali, 600)),
      ];
      final alerts = ZoneQueries.zonesWithinAlertRadius(zones, kigali, 300);
      expect(alerts.map((z) => z.id), ['flag-in', 'ai-in']);
    });

    test('a user inside a zone has edge distance zero', () {
      final z = prediction('around', north(kigali, 50), radius: 200);
      expect(z.edgeDistanceFrom(kigali), 0);
      final result = ZoneQueries.closestZone([z], kigali)!;
      expect(result.inside, isTrue);
      expect(result.zone.id, 'around');
    });

    test('closestZone is null without zones', () {
      expect(ZoneQueries.closestZone(const [], kigali), isNull);
    });
  });

  group('card threshold', () {
    test('uses the zone probability when the server provides it', () {
      // Typical server output: a likely zone whose combined confidence is
      // low because the danger type is uncertain.
      final z = Zone(
        id: 'p',
        center: kigali,
        type: ZoneType.flag,
        userId: Zone.aiUserId,
        confidence: 0.14,
        zoneProbability: 0.62,
        tagProbability: 0.23,
      );
      expect(z.zoneScore, 0.62);
      expect(z.meetsCardThreshold, isTrue);
    });

    test('falls back to confidence for older predictions', () {
      expect(
        prediction('a', kigali, confidence: 0.3).meetsCardThreshold,
        isFalse,
      );
      expect(
        prediction('b', kigali, confidence: 0.5).meetsCardThreshold,
        isTrue,
      );
    });

    test('a low zone probability hides the card even with no confidence', () {
      final z = Zone(
        id: 'p',
        center: kigali,
        type: ZoneType.flag,
        userId: Zone.aiUserId,
        zoneProbability: 0.2,
      );
      expect(z.meetsCardThreshold, isFalse);
    });

    test('user flags always qualify', () {
      expect(flag('u', kigali).meetsCardThreshold, isTrue);
    });
  });

  group('copyWith', () {
    test('keeps the AI owner and confidence', () {
      final p = prediction('p', kigali, confidence: 0.7);
      final updated = p.copyWith(policeDistance: 10);
      expect(updated.isAiPrediction, isTrue);
      expect(updated.confidence, 0.7);
      expect(updated.policeDistance, 10);
    });
  });
}

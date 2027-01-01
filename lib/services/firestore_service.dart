import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/zone_model.dart';
import 'package:flutter/foundation.dart';

import '../models/hazard.dart';
import '../utils/app_config.dart';
import '../utils/nearby_area.dart';
import '../utils/time_of_day.dart';

class FirestoreService {
  final FirebaseFirestore _db;

  FirestoreService({FirebaseFirestore? db})
    : _db = db ?? FirebaseFirestore.instance;

  static const int pageSize = 100;
  static const int maxDocuments = 2000;

  /// Firestore takes at most 500 writes per batch.
  static const int _writesPerBatch = 500;

  /// Firestore orders a GeoPoint by latitude first, so the query can only
  /// bound latitude; longitude and distance are filtered here on the device.
  Future<({List<Zone> zones, DocumentSnapshot? last, bool hasMore})>
  fetchFlaggedZones(
    LatLng center,
    double radiusKm, {
    DocumentSnapshot? lastDocument,
    int limit = pageSize,
  }) async {
    final band = NearbyArea.latitudeBand(center, radiusKm);
    Query query = _db
        .collection('flaggedZones')
        .where('location', isGreaterThanOrEqualTo: GeoPoint(band.minLat, -180))
        .where('location', isLessThanOrEqualTo: GeoPoint(band.maxLat, 180))
        .orderBy('location');

    if (lastDocument != null) {
      query = query.startAfterDocument(lastDocument);
    }

    final snapshot = await query.limit(limit).get();
    final zones = <Zone>[];
    for (final doc in snapshot.docs) {
      try {
        final zone = Zone.fromMap(doc.id, doc.data() as Map<String, dynamic>);
        // Flags their owners removed are kept but never shown.
        if (zone.hidden) continue;
        if (NearbyArea.isWithinRadius(zone, center, radiusKm)) {
          zones.add(zone);
        }
      } catch (e) {
        // One malformed document must not hide every other zone.
        debugPrint('Skipping zone ${doc.id}: $e');
      }
    }

    return (
      zones: zones,
      last: snapshot.docs.lastOrNull,
      hasMore: snapshot.docs.length == limit,
    );
  }

  Future<List<Zone>> fetchAllFlaggedZones(
    LatLng center,
    double radiusKm,
  ) async {
    final zones = <Zone>[];
    DocumentSnapshot? lastDocument;
    var read = 0;
    while (true) {
      final page = await fetchFlaggedZones(
        center,
        radiusKm,
        lastDocument: lastDocument,
      );
      zones.addAll(page.zones);
      lastDocument = page.last;
      read += pageSize;
      if (!page.hasMore || lastDocument == null) break;
      if (read >= maxDocuments) {
        debugPrint('Stopped loading zones after $read documents');
        break;
      }
    }
    debugPrint('Loaded ${zones.length} zones within $radiusKm km');
    return zones;
  }

  Future<String> addFlaggedZone(
    LatLng position,
    String dangerTag,
    String userId, {
    double? policeDistance,
    double? hospitalDistance,
    double? buildingDistance,
    Map<String, dynamic>? weatherData,
    String? roadType,
  }) async {
    final docRef = _db.collection('flaggedZones').doc();
    await docRef.set({
      'latitude': position.latitude,
      'longitude': position.longitude,
      'location': GeoPoint(position.latitude, position.longitude),
      'dangerTag': dangerTag,
      'timeOfDay': timeOfDayFor(kigaliTime()),
      // The security rules require the server time here.
      'createdAt': FieldValue.serverTimestamp(),
      'userId': userId,
      'policeDistance': policeDistance ?? 0.0,
      'hospitalDistance': hospitalDistance ?? 0.0,
      'buildingDistance': buildingDistance ?? 0.0,
      'weatherData': weatherData,
      if (roadType != null) 'roadType': roadType,
      if (AppConfig.platformName != null) 'platform': AppConfig.platformName,
    });
    return docRef.id;
  }

  /// Flags their owners removed are not counted.
  /// One report per user and hazard; firestore.rules checks the id.
  Future<void> reportHazard(
    Hazard hazard,
    String uid,
    String reason,
    String note,
  ) => _db.collection('hazardReports').doc('${hazard.id}_$uid').set({
    'hazardId': hazard.id,
    'kind': hazard.kind.name,
    'title': hazard.title,
    'lat': hazard.center.latitude,
    'lng': hazard.center.longitude,
    'reason': reason,
    'note': note,
    'uid': uid,
    'createdAt': FieldValue.serverTimestamp(),
  });

  Future<Set<String>> reportedHazards(String uid) async {
    final reports = await _db
        .collection('hazardReports')
        .where('uid', isEqualTo: uid)
        .get();
    return {for (final doc in reports.docs) doc.data()['hazardId'] as String};
  }

  /// Hazards the server hid for everyone after checking reports.
  Future<Set<String>> hiddenHazards() async {
    final hidden = await _db
        .collection('hiddenHazards')
        .where('hidden', isEqualTo: true)
        .get();
    return {for (final doc in hidden.docs) doc.id};
  }

  Future<int> countUserFlags(String userId) async {
    final snapshot = await _db
        .collection('flaggedZones')
        .where('userId', isEqualTo: userId)
        .get();
    return snapshot.docs.where((doc) => doc.data()['hidden'] != true).length;
  }

  /// The security rules let the owner add exactly these, with the server time.
  static Map<String, dynamic> get _hiddenFields => {
    'hidden': true,
    'hiddenAt': FieldValue.serverTimestamp(),
  };

  Future<void> hideFlag(String zoneId) async {
    await _db.collection('flaggedZones').doc(zoneId).update(_hiddenFields);
  }

  Future<int> hideUserFlags(String userId) async {
    final snapshot = await _db
        .collection('flaggedZones')
        .where('userId', isEqualTo: userId)
        .get();
    final docs = snapshot.docs
        .where((doc) => doc.data()['hidden'] != true)
        .toList();
    for (var start = 0; start < docs.length; start += _writesPerBatch) {
      final batch = _db.batch();
      for (final doc in docs.skip(start).take(_writesPerBatch)) {
        batch.update(doc.reference, _hiddenFields);
      }
      await batch.commit();
    }
    debugPrint('Removed ${docs.length} flags from the map');
    return docs.length;
  }

  /// Records a vote. Returns false when the user had already voted.
  Future<bool> voteOnZone({
    required String zoneId,
    required String userId,
    required bool isUpvote,
  }) async {
    final docRef = _db.collection('flaggedZones').doc(zoneId);

    return _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);

      if (!snapshot.exists) {
        throw Exception("Zone not found");
      }

      final data = snapshot.data()!;
      Map<String, dynamic> voteIds = data['voteIds'] is Map
          ? Map<String, dynamic>.from(data['voteIds'])
          : <String, dynamic>{};

      if (voteIds.containsKey(userId)) return false;

      int upVotes = (data['upVotes'] as num?)?.toInt() ?? 0;
      int downVotes = (data['downVotes'] as num?)?.toInt() ?? 0;

      voteIds[userId] = isUpvote ? 'yes' : 'no';
      if (isUpvote) {
        upVotes++;
      } else {
        downVotes++;
      }

      transaction.update(docRef, {
        'upVotes': upVotes,
        'downVotes': downVotes,
        'voteIds': voteIds,
      });
      return true;
    });
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/zone_model.dart';
import 'package:flutter/foundation.dart';

import '../utils/app_config.dart';
import '../utils/nearby_area.dart';
import '../utils/time_of_day.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  static const int pageSize = 100;
  static const int maxDocuments = 2000;

  /// Firestore takes at most 500 writes per batch.
  static const int _writesPerBatch = 450;

  /// Firestore orders a GeoPoint by latitude first, so the query can only
  /// bound latitude; longitude and distance are filtered here on the device.
  Future<Map<String, dynamic>> fetchFlaggedZones(
    LatLng center,
    double radiusKm, {
    DocumentSnapshot? lastDocument,
    int limit = pageSize,
  }) async {
    final box = NearbyArea.boundingBox(center, radiusKm);
    Query query = _db
        .collection('flaggedZones')
        .where('location', isGreaterThanOrEqualTo: GeoPoint(box.minLat, -180))
        .where('location', isLessThanOrEqualTo: GeoPoint(box.maxLat, 180))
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

    DocumentSnapshot? lastDoc = snapshot.docs.isNotEmpty
        ? snapshot.docs.last
        : null;
    return {
      'zones': zones,
      'lastDocument': lastDoc,
      'hasMore': snapshot.docs.length == limit,
    };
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
      zones.addAll(page['zones'] as List<Zone>);
      lastDocument = page['lastDocument'] as DocumentSnapshot?;
      read += pageSize;
      if (page['hasMore'] != true || lastDocument == null) break;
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
    try {
      final double safePoliceDistance = policeDistance ?? 0.0;
      final double safeHospitalDistance = hospitalDistance ?? 0.0;
      final double safeBuildingDistance = buildingDistance ?? 0.0;

      final docRef = _db.collection('flaggedZones').doc();
      final timeOfDay = timeOfDayFor(kigaliTime());

      debugPrint(
        'About to save flag - police: $safePoliceDistance, '
        'hospital: $safeHospitalDistance, building: $safeBuildingDistance',
      );

      final Map<String, dynamic> zoneData = {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'location': GeoPoint(position.latitude, position.longitude),
        'dangerTag': dangerTag,
        'timeOfDay': timeOfDay,
        // The security rules require the server time here.
        'createdAt': FieldValue.serverTimestamp(),
        'userId': userId,
        'policeDistance': safePoliceDistance,
        'hospitalDistance': safeHospitalDistance,
        'buildingDistance': safeBuildingDistance,
        'weatherData': weatherData,
        if (roadType != null) 'roadType': roadType,
        if (AppConfig.platformName != null) 'platform': AppConfig.platformName,
      };

      await docRef.set(zoneData);

      debugPrint('Added flagged zone ${docRef.id}');
      return docRef.id;
    } catch (e) {
      debugPrint('Error adding flagged zone: $e');
      rethrow;
    }
  }

  Future<int> countUserFlags(String userId) async {
    if (userId.isEmpty) return 0;

    try {
      final QuerySnapshot snapshot = await _db
          .collection('flaggedZones')
          .where('userId', isEqualTo: userId)
          .get();

      // Removed flags no longer count as the user's flags.
      return snapshot.docs
          .where(
            (doc) => (doc.data() as Map<String, dynamic>?)?['hidden'] != true,
          )
          .length;
    } catch (e) {
      debugPrint('Error counting user flags: $e');
      return 0;
    }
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
    if (userId.isEmpty) return 0;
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

  Future<void> deleteUserFlags(String userId) async {
    final querySnapshot = await _db
        .collection('flaggedZones')
        .where('userId', isEqualTo: userId)
        .get();

    for (var doc in querySnapshot.docs) {
      await doc.reference.delete();
    }

    debugPrint('Deleted ${querySnapshot.docs.length} flags for the user');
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

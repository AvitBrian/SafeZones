import 'dart:math';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:cloud_firestore/cloud_firestore.dart';
import '../utils/firestore_values.dart';
import '../utils/time_of_day.dart';

enum ZoneType { flag, dangerZone }

class Zone {
  final String id;
  final LatLng center;
  final double radius;
  final double dangerLevel;
  final ZoneType type;
  final int count;
  final String? dangerTag;
  final String? timeOfDay;
  final double? policeDistance;
  final double? hospitalDistance;
  final double? buildingDistance;
  final double? confidence;
  final Map<String, dynamic>? weatherData;
  final String? userId;
  final int? upVotes;
  final int? downVotes;
  final Map<String, dynamic>? voteIds;
  final DateTime? createdAt;
  final DateTime? expiresAt;
  final String? source;

  /// Prediction service only: P(any report in the window) and
  /// P([dangerTag] | report). `confidence` is their product.
  final double? zoneProbability;
  final double? tagProbability;

  /// Removed by its owner: kept in Firestore but not shown or trained on.
  final bool hidden;

  /// Written by the prediction service.
  static const String aiUserId = 'AI';
  static const String modelSource = 'model';

  static const double cardMinScore = 0.5;

  Zone({
    required this.id,
    required this.center,
    required this.type,
    this.radius = 0,
    this.dangerLevel = 0,
    this.count = 1,
    this.dangerTag,
    this.timeOfDay,
    this.policeDistance,
    this.hospitalDistance,
    this.buildingDistance,
    this.confidence,
    this.weatherData,
    this.userId,
    this.upVotes,
    this.downVotes,
    this.voteIds,
    this.createdAt,
    this.expiresAt,
    this.source,
    this.zoneProbability,
    this.tagProbability,
    this.hidden = false,
  });

  bool get isAiPrediction => userId == aiUserId;

  bool isOwnFlag(String? currentUserId) =>
      currentUserId != null &&
      currentUserId.isNotEmpty &&
      type == ZoneType.flag &&
      !isAiPrediction &&
      userId == currentUserId;

  bool isExpired([DateTime? now]) =>
      expiresAt != null && expiresAt!.isBefore(now ?? DateTime.now());

  double? get zoneScore => zoneProbability ?? confidence;

  bool get meetsCardThreshold =>
      !isAiPrediction || (zoneScore ?? 0) >= cardMinScore;

  Zone copyWith({
    String? id,
    LatLng? center,
    double? radius,
    double? dangerLevel,
    ZoneType? type,
    int? count,
    String? dangerTag,
    String? timeOfDay,
    double? policeDistance,
    double? hospitalDistance,
    double? buildingDistance,
    double? confidence,
    Map<String, dynamic>? weatherData,
    String? userId,
    int? upVotes,
    int? downVotes,
    Map<String, dynamic>? voteIds,
    DateTime? createdAt,
    DateTime? expiresAt,
    String? source,
    double? zoneProbability,
    double? tagProbability,
  }) {
    return Zone(
      id: id ?? this.id,
      center: center ?? this.center,
      radius: radius ?? this.radius,
      dangerLevel: dangerLevel ?? this.dangerLevel,
      type: type ?? this.type,
      count: count ?? this.count,
      dangerTag: dangerTag ?? this.dangerTag,
      timeOfDay: timeOfDay ?? this.timeOfDay,
      policeDistance: policeDistance ?? this.policeDistance,
      hospitalDistance: hospitalDistance ?? this.hospitalDistance,
      buildingDistance: buildingDistance ?? this.buildingDistance,
      confidence: confidence ?? this.confidence,
      weatherData: weatherData ?? this.weatherData,
      userId: userId ?? this.userId,
      upVotes: upVotes ?? this.upVotes,
      downVotes: downVotes ?? this.downVotes,
      voteIds: voteIds ?? this.voteIds,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      source: source ?? this.source,
      zoneProbability: zoneProbability ?? this.zoneProbability,
      tagProbability: tagProbability ?? this.tagProbability,
      hidden: hidden,
    );
  }

  factory Zone.fromFirestore(DocumentSnapshot doc) {
    return Zone.fromMap(doc.id, doc.data() as Map<String, dynamic>);
  }

  /// A `flaggedZones` document; user flags and predictions share it.
  factory Zone.fromMap(String id, Map<String, dynamic> data) {
    double? latitude = toDoubleOrNull(data['latitude']);
    double? longitude = toDoubleOrNull(data['longitude']);
    final location = data['location'];
    if ((latitude == null || longitude == null) && location is GeoPoint) {
      latitude = location.latitude;
      longitude = location.longitude;
    }
    if (latitude == null || longitude == null) {
      throw FormatException('Zone $id has no latitude/longitude');
    }

    return Zone(
      id: id,
      center: LatLng(latitude, longitude),
      type: ZoneType.values.firstWhere(
        (e) => e.name == data['type'],
        orElse: () => ZoneType.flag,
      ),
      radius: toDoubleOrNull(data['radius']) ?? 0,
      dangerLevel: toDoubleOrNull(data['dangerLevel']) ?? 0,
      count: toIntOrNull(data['count']) ?? 1,
      dangerTag: data['dangerTag']?.toString(),
      timeOfDay: data['timeOfDay']?.toString(),
      policeDistance: toDoubleOrNull(data['policeDistance']),
      hospitalDistance: toDoubleOrNull(data['hospitalDistance']),
      buildingDistance: toDoubleOrNull(data['buildingDistance']),
      confidence: toDoubleOrNull(data['confidence']),
      weatherData: data['weatherData'] is Map
          ? Map<String, dynamic>.from(data['weatherData'])
          : null,
      userId: data['userId']?.toString(),
      upVotes: toIntOrNull(data['upVotes']) ?? 0,
      downVotes: toIntOrNull(data['downVotes']) ?? 0,
      voteIds: data['voteIds'] is Map
          ? Map<String, dynamic>.from(data['voteIds'])
          : <String, dynamic>{},
      createdAt: toDateTimeOrNull(data['createdAt']),
      expiresAt: toDateTimeOrNull(data['expiresAt']),
      source: data['source']?.toString(),
      zoneProbability: toDoubleOrNull(data['zoneProbability']),
      tagProbability: toDoubleOrNull(data['tagProbability']),
      hidden: data['hidden'] == true,
    );
  }

  /// Older AI documents without `source == "model"` are never shown; a
  /// prediction without `timeOfDay` applies all day.
  bool isValidAt(DateTime now) {
    if (isExpired(now)) return false;
    if (!isAiPrediction) return true;
    if (source != modelSource) return false;
    if (timeOfDay == null || timeOfDay!.isEmpty) return true;
    return timeOfDay!.toLowerCase() == timeOfDayFor(now);
  }

  /// Metres; 0 when inside.
  double edgeDistanceFrom(LatLng position) {
    final distance = calculateDistance(position, center) - radius;
    return distance < 0 ? 0.0 : distance;
  }

  Map<String, dynamic> toJson() {
    return {
      'latitude': center.latitude,
      'longitude': center.longitude,
      'type': type.name,
      'dangerTag': dangerTag,
      'timeOfDay': timeOfDay,
      'policeDistance': policeDistance,
      'hospitalDistance': hospitalDistance,
      'buildingDistance': buildingDistance,
      'confidence': confidence,
      'radius': radius,
      'dangerLevel': dangerLevel,
      'count': count,
      'upVotes': upVotes ?? 0,
      'downVotes': downVotes ?? 0,
      'voteIds': voteIds ?? {},
      'userId': userId,
      'weatherData': weatherData,
      if (expiresAt != null) 'expiresAt': Timestamp.fromDate(expiresAt!),
      if (source != null) 'source': source,
      if (zoneProbability != null) 'zoneProbability': zoneProbability,
      if (tagProbability != null) 'tagProbability': tagProbability,
    };
  }

  factory Zone.dangerZone(String id, LatLng center, List<Zone> flaggedZones) {
    double confidence = 0.0;
    final flaggedConfidences = flaggedZones
        .where((zone) => zone.type == ZoneType.flag && zone.confidence != null)
        .map((zone) => zone.confidence!)
        .toList();
    if (flaggedConfidences.isNotEmpty) {
      confidence = flaggedConfidences.reduce((a, b) => a + b) /
          flaggedConfidences.length;
    }
    return Zone(
      id: id,
      center: center,
      type: ZoneType.dangerZone,
      radius: 300.0,
      dangerLevel: (flaggedZones.length * 0.15).clamp(0.1, 1.0),
      count: flaggedZones.length,
      confidence: confidence,
      upVotes: 0,
      downVotes: 0,
      voteIds: {},
    );
  }

  bool overlapsWith(Zone other) {
    return calculateDistance(center, other.center) < (radius + other.radius);
  }

  static LatLng calculateCenter(List<LatLng> points) {
    final lat =
        points.map((p) => p.latitude).reduce((a, b) => a + b) / points.length;
    final lng =
        points.map((p) => p.longitude).reduce((a, b) => a + b) / points.length;
    return LatLng(lat, lng);
  }

  static double calculateDistance(LatLng point1, LatLng point2) {
    const p = pi / 180;
    final a = 0.5 -
        cos((point2.latitude - point1.latitude) * p) / 2 +
        cos(point1.latitude * p) *
            cos(point2.latitude * p) *
            (1 - cos((point2.longitude - point1.longitude) * p)) /
            2;
    return 12742 * asin(sqrt(a)) * 1000;
  }
}

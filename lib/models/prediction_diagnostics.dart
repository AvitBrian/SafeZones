import 'zone_model.dart';

/// Explains an empty map: no predictions at all means the server wrote none
/// here.
class PredictionDiagnostics {
  final int userFlags;

  final DateTime? newestFlag;

  /// Current format, not expired, this time of day.
  final int current;

  final int otherTimes;

  final int expired;

  /// Documents from the old server (no `source`), never shown.
  final int oldFormat;

  const PredictionDiagnostics({
    required this.userFlags,
    required this.newestFlag,
    required this.current,
    required this.otherTimes,
    required this.expired,
    required this.oldFormat,
  });

  int get predictions => current + otherTimes + expired + oldFormat;

  factory PredictionDiagnostics.of(Iterable<Zone> zones, DateTime now) {
    var userFlags = 0, current = 0, otherTimes = 0, expired = 0, oldFormat = 0;
    DateTime? newest;
    for (final zone in zones) {
      if (!zone.isAiPrediction) {
        if (zone.type != ZoneType.flag) continue;
        userFlags++;
        final created = zone.createdAt;
        if (created != null && (newest == null || created.isAfter(newest))) {
          newest = created;
        }
      } else if (zone.source != Zone.modelSource) {
        oldFormat++;
      } else if (zone.isExpired(now)) {
        expired++;
      } else if (zone.isValidAt(now)) {
        current++;
      } else {
        otherTimes++;
      }
    }
    return PredictionDiagnostics(
      userFlags: userFlags,
      newestFlag: newest,
      current: current,
      otherTimes: otherTimes,
      expired: expired,
      oldFormat: oldFormat,
    );
  }
}

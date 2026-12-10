import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/utils/distance_text.dart';
import 'package:safezones/widgets/alert_card.dart';

void main() {
  const center = LatLng(-1.9441, 30.0619);

  Zone prediction({double? zoneProbability, double? confidence}) => Zone(
        id: 'ai_0_12_evening',
        center: center,
        type: ZoneType.flag,
        userId: Zone.aiUserId,
        source: Zone.modelSource,
        dangerTag: 'Natural Hazard',
        confidence: confidence,
        zoneProbability: zoneProbability,
        tagProbability: 0.23,
      );

  test('prediction card shows one percentage and the likely type', () {
    final zone = prediction(zoneProbability: 0.62, confidence: 0.14);
    expect(AlertCard.cardTitle(zone),
        'Predicted danger (62% likelihood)');
    expect(AlertCard.cardDetail(zone, '0.2 km away'),
        '0.2 km away · most likely Natural Hazard');
  });

  test('without a zone probability the card uses confidence', () {
    expect(AlertCard.cardTitle(prediction(confidence: 0.8)),
        'Predicted danger (80% likelihood)');
    expect(AlertCard.cardTitle(prediction()), 'Predicted danger');
  });

  test('user flags keep their tag as the title', () {
    final zone = Zone(
      id: 'f',
      center: center,
      type: ZoneType.flag,
      userId: 'user-1',
      dangerTag: 'Assault',
    );
    expect(AlertCard.cardTitle(zone), 'Assault');
    expect(AlertCard.cardDetail(zone, '0.1 km away'), '0.1 km away');
  });

  test('the hint says what a tap does', () {
    expect(AlertCard.cardHint(opensVote: true),
        'Tap to agree or disagree');
    expect(AlertCard.cardHint(opensVote: false), 'Tap to show on map');
  });

  test('distance text', () {
    expect(distanceAwayText(0), 'You are inside this zone');
    expect(distanceAwayText(240), '0.2 km away');
    expect(distanceAwayText(1260), '1.3 km away');
  });
}

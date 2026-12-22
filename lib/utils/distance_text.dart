/// "350 m away" or "1.2 km away"; without [away], only the length.
String distanceText(double metres, {bool away = true}) {
  final length = metres < 1000
      ? '${(metres / 10).round() * 10} m'
      : '${(metres / 1000).toStringAsFixed(1)} km';
  return away ? '$length away' : length;
}

/// [edgeMetres] is 0 inside the zone.
String zoneDistanceText(double edgeMetres) =>
    edgeMetres <= 0 ? 'You are inside this zone' : distanceText(edgeMetres);

/// A hazard close enough to be where the user stands is "Here".
String hazardDistanceText(double metres) =>
    metres < 30 ? 'Here' : distanceText(metres);

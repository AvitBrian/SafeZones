String distanceAwayText(double meters) {
  if (meters <= 0) return "You are inside this zone";
  return "${(meters / 1000).toStringAsFixed(1)} km away";
}

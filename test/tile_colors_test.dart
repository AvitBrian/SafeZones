import 'package:flutter_test/flutter_test.dart';
import 'package:safezones/map/tile_colors.dart';

/// Spread between the strongest and weakest channel: 0 for grey.
int saturation(List<int> rgb) =>
    rgb.reduce((a, b) => a > b ? a : b) - rgb.reduce((a, b) => a < b ? a : b);

void main() {
  const park = [200, 250, 204]; // OpenStreetMap's park green
  const white = [255, 255, 255];
  const label = [51, 51, 51];

  test('matrices have 20 numbers', () {
    expect(TileColors.light, hasLength(20));
    expect(TileColors.dark, hasLength(20));
  });

  test('light mode mutes greens and keeps roads near white', () {
    final mutedPark = TileColors.apply(TileColors.light, park);
    expect(saturation(mutedPark), lessThan(saturation(park) ~/ 2));
    expect(
      TileColors.apply(TileColors.light, white),
      everyElement(greaterThan(240)),
    );
  });

  test('dark mode is navy with light labels', () {
    final road = TileColors.apply(TileColors.dark, white);
    expect(road[2], greaterThan(road[0])); // blue over red: navy
    expect(road.reduce((a, b) => a + b), lessThan(150));
    expect(
      TileColors.apply(TileColors.dark, label),
      everyElement(greaterThan(180)),
    );
  });
}

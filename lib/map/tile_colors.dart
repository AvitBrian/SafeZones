/// `ColorFilter.matrix` values for OSM raster tiles, which can't be styled
/// at the source. Offsets are in 0-255.
class TileColors {
  TileColors._();

  // Rec. 709 luminance weights.
  static const _r = 0.2126, _g = 0.7152, _b = 0.0722;

  /// 0 = grey, 1 = unchanged.
  static List<List<double>> _saturation(double s) {
    final a = 1 - s;
    return [
      [_r * a + s, _g * a, _b * a],
      [_r * a, _g * a + s, _b * a],
      [_r * a, _g * a, _b * a + s],
    ];
  }

  static List<double> _matrix(List<List<double>> m, List<double> scale,
          List<double> offset) =>
      [
        for (var i = 0; i < 3; i++) ...[
          for (var j = 0; j < 3; j++) m[i][j] * scale[i],
          0,
          offset[i],
        ],
        0, 0, 0, 1, 0,
      ];

  static final List<double> light =
      _matrix(_saturation(0.35), const [0.97, 0.97, 0.97], const [2, 4, 12]);

  /// Inverted, mostly grey, then scaled into the app's navy.
  static final List<double> dark = () {
    const scale = [0.9, 0.95, 1.2], offset = [18.0, 22.0, 58.0];
    final m = _saturation(0.3);
    // out = scale * (255 - m·c) + offset
    return _matrix(
        [for (final row in m) [for (final v in row) -v]],
        scale,
        [for (var i = 0; i < 3; i++) 255 * scale[i] + offset[i]]);
  }();

  static List<int> apply(List<double> matrix, List<int> rgb) => [
        for (var i = 0; i < 3; i++)
          (matrix[i * 5] * rgb[0] +
                  matrix[i * 5 + 1] * rgb[1] +
                  matrix[i * 5 + 2] * rgb[2] +
                  matrix[i * 5 + 4])
              .round()
              .clamp(0, 255)
              .toInt()
      ];
}

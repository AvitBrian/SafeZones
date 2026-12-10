/// Keyed by position rounded to a 0.001° cell (about 110 m in Kigali); close
/// points on either side of a cell edge get separate entries.
class PlacesCache<T> {
  final Duration lifetime;
  final int maxEntries;
  final DateTime Function() _now;
  final Map<String, (T, DateTime)> _entries = {};

  PlacesCache(
      {this.lifetime = const Duration(minutes: 30),
      this.maxEntries = 20,
      DateTime Function()? now})
      : _now = now ?? DateTime.now;

  static String keyFor(double latitude, double longitude) =>
      '${latitude.toStringAsFixed(3)},${longitude.toStringAsFixed(3)}';

  /// Centre of the cell a key stands for, as `[lat, lon]`.
  static List<double> cellCenter(String key) =>
      key.split(',').map(double.parse).toList();

  T? get(String key) {
    final entry = _entries[key];
    if (entry == null) return null;
    if (_now().difference(entry.$2) >= lifetime) {
      _entries.remove(key);
      return null;
    }
    return entry.$1;
  }

  void put(String key, T value) {
    _entries.remove(key);
    _entries[key] = (value, _now());
    while (_entries.length > maxEntries) {
      _entries.remove(_entries.keys.first);
    }
  }
}

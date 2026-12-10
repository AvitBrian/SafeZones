import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;

/// Read from `--dart-define-from-file=config/keys.json` (see
/// `config/keys.example.json`). Any value may be empty: the app then falls
/// back to a default or skips the feature.
class AppConfig {
  static const String openWeatherApiKey =
      String.fromEnvironment('OPENWEATHER_API_KEY');

  /// Only needed for the Google Maps option. Android and iOS read the same
  /// value (see README, "Map providers").
  static const String googleMapsApiKey =
      String.fromEnvironment('GOOGLE_MAPS_API_KEY');

  static const String _googlePlacesApiKey =
      String.fromEnvironment('GOOGLE_PLACES_API_KEY');

  /// Falls back to the Maps key when no separate one is set.
  static String get googlePlacesApiKey =>
      valueOrDefault(_googlePlacesApiKey, googleMapsApiKey);

  static const String iosBundleId = 'com.avitbrian.safezones';

  static const String androidCertSha1 =
      String.fromEnvironment('GOOGLE_ANDROID_CERT_SHA1');

  /// The key is limited to the apps, so Google has to be told which one asks.
  static Map<String, String> googleHeaders(String key) => {
        'X-Goog-Api-Key': key,
        if (defaultTargetPlatform == TargetPlatform.iOS)
          'X-Ios-Bundle-Identifier': iosBundleId,
        if (defaultTargetPlatform == TargetPlatform.android) ...{
          'X-Android-Package': userAgentPackageName,
          'X-Android-Cert': androidCertSha1.replaceAll(':', ''),
        },
      };

  static const String geoapifyApiKey =
      String.fromEnvironment('GEOAPIFY_API_KEY');

  static bool get hasGoogleKeys => googleMapsApiKey.trim().isNotEmpty;

  /// Fine for development and light use; see the README before a production
  /// release.
  static const String defaultTileUrl =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  static const String defaultOverpassUrl =
      'https://overpass-api.de/api/interpreter';

  /// Sent to tile and Overpass servers, as their usage policies ask.
  static const String userAgentPackageName = 'com.alu.safezones';

  static const String _mapTileUrl = String.fromEnvironment('MAP_TILE_URL');

  static const String _overpassUrl = String.fromEnvironment('OVERPASS_URL');

  static String get mapTileUrl => valueOrDefault(_mapTileUrl, defaultTileUrl);

  static String get overpassUrl =>
      valueOrDefault(_overpassUrl, defaultOverpassUrl);

  /// An empty or blank entry in keys.json means "use the default".
  static String valueOrDefault(String value, String fallback) =>
      value.trim().isEmpty ? fallback : value.trim();
}

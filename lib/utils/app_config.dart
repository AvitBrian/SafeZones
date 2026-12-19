import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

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

  /// Falls back to the Maps key when no separate one is set. Not on the
  /// website, where the Maps key only draws the map: anyone can read it there,
  /// so places and routes stay on the free services.
  static String get googlePlacesApiKey => kIsWeb
      ? _googlePlacesApiKey
      : valueOrDefault(_googlePlacesApiKey, googleMapsApiKey);

  /// A JavaScript vector map ID from Google Cloud, for tilt and 3D buildings
  /// on the website. Google ignores the app's map style when one is set.
  static const String googleMapsWebMapId =
      String.fromEnvironment('GOOGLE_MAPS_MAP_ID');

  static const String iosBundleId = 'com.avitbrian.safezones';

  static const String androidCertSha1 =
      String.fromEnvironment('GOOGLE_ANDROID_CERT_SHA1');

  /// The key is limited to the apps, so Google has to be told which one asks.
  static Map<String, String> googleHeaders(String key) => {
        'X-Goog-Api-Key': key,
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS)
          'X-Ios-Bundle-Identifier': iosBundleId,
        if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) ...{
          'X-Android-Package': userAgentPackageName,
          'X-Android-Cert': androidCertSha1.replaceAll(':', ''),
        },
      };

  static const String _firebaseWebApiKey =
      String.fromEnvironment('FIREBASE_WEB_API_KEY');

  static const String _firebaseWebAppId =
      String.fromEnvironment('FIREBASE_WEB_APP_ID');

  static const String _firebaseMessagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');

  static const String _firebaseProjectId =
      String.fromEnvironment('FIREBASE_PROJECT_ID');

  static String get firebaseProjectId =>
      valueOrDefault(_firebaseProjectId, 'safezones-dc681');

  /// The website has no google-services file, so its Firebase settings come
  /// from keys.json (Firebase console, Project settings, Your apps, Web app).
  static FirebaseOptions get firebaseWebOptions => FirebaseOptions(
        apiKey: _firebaseWebApiKey,
        appId: _firebaseWebAppId,
        messagingSenderId: _firebaseMessagingSenderId,
        projectId: firebaseProjectId,
        authDomain: '$firebaseProjectId.firebaseapp.com',
      );

  /// Saved with each flag, so flags from the website can be told apart.
  static String? get platformName {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.android => 'android',
      TargetPlatform.iOS => 'ios',
      _ => null,
    };
  }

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

  /// Names the app to the free OpenStreetMap services. Browsers send their own
  /// User-Agent, and setting one makes them ask the server for permission
  /// first, which those servers don't answer, so the website sends none.
  static Map<String, String> get identifyHeaders => kIsWeb
      ? const {}
      : const {'User-Agent': 'SafeZones ($userAgentPackageName)'};

  static const String _mapTileUrl = String.fromEnvironment('MAP_TILE_URL');

  static const String _overpassUrl = String.fromEnvironment('OVERPASS_URL');

  static String get mapTileUrl => valueOrDefault(_mapTileUrl, defaultTileUrl);

  static String get overpassUrl =>
      valueOrDefault(_overpassUrl, defaultOverpassUrl);

  /// An empty or blank entry in keys.json means "use the default".
  static String valueOrDefault(String value, String fallback) =>
      value.trim().isEmpty ? fallback : value.trim();
}

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart' show LatLng;

import '../models/place.dart';
import '../utils/app_config.dart';

/// Nominatim only searches once the user presses search: its policy forbids
/// searching as the user types.
class PlaceSearch {
  static const String googleUrl = 'https://places.googleapis.com/v1/places';
  static const String geoapifyUrl =
      'https://api.geoapify.com/v1/geocode/autocomplete';
  static const String photonUrl = 'https://photon.komoot.io/api/';
  static const String lookupUrl = 'https://nominatim.openstreetmap.org/lookup';
  static const String searchUrl = 'https://nominatim.openstreetmap.org/search';

  static final PlaceSearch shared = PlaceSearch();

  static const Duration sourcePause = Duration(minutes: 5);

  /// Rwanda only for now (west,south,east,north); results outside are dropped.
  static const String rwandaBox = '28.86,-2.84,30.90,-1.05';
  static const String countryCode = 'RW';

  static Map<String, String> get _headers => AppConfig.identifyHeaders;

  final http.Client _client;
  final String googleKey;
  final String geoapifyKey;
  final Map<String, DateTime> _pausedUntil = {};

  String? _session;

  PlaceSearch({http.Client? client, String? googleKey, String? geoapifyKey})
    : _client = client ?? http.Client(),
      googleKey = googleKey ?? AppConfig.googlePlacesApiKey,
      geoapifyKey = geoapifyKey ?? AppConfig.geoapifyApiKey;

  Map<String, String> get _googleHeaders => AppConfig.googleHeaders(googleKey);

  bool _paused(String source) =>
      _pausedUntil[source]?.isAfter(DateTime.now()) ?? false;

  bool get typingPaused => [
    if (googleKey.isNotEmpty) 'google',
    if (geoapifyKey.isNotEmpty) 'geoapify',
    'photon',
  ].every(_paused);

  Future<List<PlaceSuggestion>?> suggest(
    String query, {
    LatLng? near,
    bool typed = true,
  }) async {
    final sources = {
      if (geoapifyKey.isNotEmpty) 'geoapify': () => _geoapify(query, near),
      'photon': () => _photon(query, near),
      if (!typed) 'nominatim': () => _nominatim(query),
      if (googleKey.isNotEmpty) 'google': () => _google(query, near),
    };
    for (final MapEntry(key: source, value: ask) in sources.entries) {
      if (_paused(source)) continue;
      List<PlaceSuggestion>? found;
      try {
        found = await ask();
      } catch (e) {
        debugPrint('$source results unreadable: $e');
      }
      if (found != null) return found;
      _pausedUntil[source] = DateTime.now().add(sourcePause);
    }
    return null;
  }

  Future<Object?> _get(
    Uri uri,
    String source, {
    Map<String, String> headers = const {},
    Object? body,
  }) async {
    try {
      final all = {..._headers, ...headers};
      final request = body == null
          ? _client.get(uri, headers: all)
          : _client.post(
              uri,
              headers: {...all, 'Content-Type': 'application/json'},
              body: jsonEncode(body),
            );
      final response = await request.timeout(const Duration(seconds: 5));
      if (response.statusCode == 200) return json.decode(response.body);
      debugPrint('$source search: HTTP ${response.statusCode}');
    } catch (e) {
      debugPrint('$source search failed: $e');
    }
    return null;
  }

  Future<List<PlaceSuggestion>?> _google(String query, LatLng? near) async {
    _session ??= _newSession();
    final found = await _get(
      Uri.parse('$googleUrl:autocomplete'),
      'Google',
      headers: _googleHeaders,
      body: {
        'input': query,
        'sessionToken': _session,
        'includedRegionCodes': [countryCode.toLowerCase()],
        'languageCode': 'en',
        if (near != null)
          'locationBias': {
            'circle': {
              'center': {
                'latitude': near.latitude,
                'longitude': near.longitude,
              },
              'radius': 50000.0,
            },
          },
      },
    );
    if (found is! Map) return null;
    // No matches comes back as {}.
    return [
      for (final s in found['suggestions'] as List? ?? const [])
        if (s is Map) PlaceSuggestion.fromGoogle(Map<String, dynamic>.from(s)),
    ].whereType<PlaceSuggestion>().toList();
  }

  Future<List<PlaceSuggestion>?> _geoapify(String query, LatLng? near) async {
    final found = await _get(
      Uri.parse(geoapifyUrl).replace(
        queryParameters: {
          'text': query,
          'filter': 'countrycode:${countryCode.toLowerCase()}',
          if (near != null)
            'bias': 'proximity:${near.longitude},${near.latitude}',
          'lang': 'en',
          'limit': '6',
          'format': 'json',
          'apiKey': geoapifyKey,
        },
      ),
      'Geoapify',
    );
    final results = found is Map ? found['results'] : null;
    if (results is! List) return null;
    return [
      for (final r in results)
        if (r is Map)
          PlaceSuggestion.fromGeoapify(Map<String, dynamic>.from(r)),
    ].whereType<PlaceSuggestion>().toList();
  }

  Future<List<PlaceSuggestion>?> _photon(String query, LatLng? near) async {
    final found = await _get(
      Uri.parse(photonUrl).replace(
        queryParameters: {
          'q': query,
          'limit': '6',
          'lang': 'en',
          'bbox': rwandaBox,
          if (near != null) 'lat': near.latitude.toStringAsFixed(4),
          if (near != null) 'lon': near.longitude.toStringAsFixed(4),
        },
      ),
      'Photon',
    );
    final features = found is Map ? found['features'] : null;
    if (features is! List) return null;
    return [
      for (final f in features)
        if (f is Map && _inRwanda(f))
          PlaceSuggestion.fromPhoton(Map<String, dynamic>.from(f)),
    ].whereType<PlaceSuggestion>().toList();
  }

  Future<List<PlaceSuggestion>?> _nominatim(String query) async {
    final found = await _get(
      Uri.parse(searchUrl).replace(
        queryParameters: {
          'q': query,
          'format': 'jsonv2',
          'limit': '6',
          'countrycodes': countryCode.toLowerCase(),
          'accept-language': 'en',
        },
      ),
      'Nominatim',
    );
    if (found is! List) return null;
    return [
      for (final r in found)
        if (r is Map)
          PlaceSuggestion.fromNominatim(Map<String, dynamic>.from(r)),
    ].whereType<PlaceSuggestion>().toList();
  }

  static bool _inRwanda(Map feature) {
    final code = (feature['properties'] as Map?)?['countrycode']?.toString();
    return code == null || code.toUpperCase() == countryCode;
  }

  /// A random version 4 UUID, the format Google recommends for session
  /// tokens.
  static String _newSession() {
    final random = math.Random.secure();
    final b = [for (var i = 0; i < 16; i++) random.nextInt(256)];
    // The version (4) and variant bits.
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    final hex = b.map((v) => v.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
  }

  Future<Place?> details(PlaceSuggestion suggestion) async {
    final googleId = suggestion.googleId;
    if (googleId != null) {
      final found = await _get(
        Uri.parse('$googleUrl/$googleId').replace(
          queryParameters: {if (_session != null) 'sessionToken': _session!},
        ),
        'Google',
        headers: {..._googleHeaders, 'X-Goog-FieldMask': 'location,viewport'},
      );
      _session = null;
      return found is Map && found['location'] is Map
          ? Place.fromGoogle(suggestion, Map<String, dynamic>.from(found))
          : null;
    }
    if (suggestion.osmId == 0) return suggestion.toPlace();
    final found = await _get(
      Uri.parse(lookupUrl).replace(
        queryParameters: {
          'osm_ids': '${suggestion.osmType}${suggestion.osmId}',
          'format': 'jsonv2',
          'polygon_geojson': '1',
          'polygon_threshold': '0.0001',
          'accept-language': 'en',
        },
      ),
      'Nominatim outline',
    );
    if (found is List && found.isNotEmpty && found.first is Map) {
      final place = Place.fromNominatim(
        Map<String, dynamic>.from(found.first as Map),
      );
      return Place(
        name: suggestion.name,
        address: place.address,
        center: place.center,
        southWest: place.southWest,
        northEast: place.northEast,
        outlines: place.outlines,
      );
    }
    return suggestion.toPlace();
  }
}

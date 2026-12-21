import 'dart:convert';

import 'package:http/http.dart' as http;

import '../utils/app_config.dart';

class WeatherService {
  final String apiKey;
  final http.Client _client;

  WeatherService({String? apiKey, http.Client? client})
    : apiKey = apiKey ?? AppConfig.openWeatherApiKey,
      _client = client ?? http.Client();

  /// Null without OPENWEATHER_API_KEY (see config/keys.example.json) or when
  /// the service refuses.
  Future<Map<String, dynamic>?> fetchWeather(
    double latitude,
    double longitude,
  ) async {
    if (apiKey.isEmpty) return null;
    final uri = Uri.https('api.openweathermap.org', '/data/2.5/weather', {
      'lat': '$latitude',
      'lon': '$longitude',
      'appid': apiKey,
    });
    final response = await _client
        .get(uri)
        .timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return null;
    return Map<String, dynamic>.from(json.decode(response.body));
  }
}

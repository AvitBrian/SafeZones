import 'dart:convert';

import 'package:http/http.dart' as http;

import '../utils/app_config.dart';

class WeatherService {
  final String apiKey;
  final http.Client _client;

  WeatherService({String? apiKey, http.Client? client})
    : apiKey = apiKey ?? AppConfig.openWeatherApiKey,
      _client = client ?? http.Client();

  /// Throws when the key is missing or the request fails; callers decide
  /// whether the weather is optional.
  Future<Map<String, dynamic>> fetchWeather(
    double latitude,
    double longitude,
  ) async {
    if (apiKey.isEmpty) {
      throw Exception(
        'OPENWEATHER_API_KEY is not set (see config/keys.example.json)',
      );
    }
    final uri = Uri.https('api.openweathermap.org', '/data/2.5/weather', {
      'lat': '$latitude',
      'lon': '$longitude',
      'appid': apiKey,
    });
    try {
      final response = await _client
          .get(uri)
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 200) {
        return Map<String, dynamic>.from(json.decode(response.body));
      } else {
        throw Exception(
          'Failed to load weather data: '
          '${response.statusCode} ${response.reasonPhrase}',
        );
      }
    } catch (e) {
      throw Exception('Failed to load weather data: $e');
    }
  }
}

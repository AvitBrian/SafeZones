import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';
import '../utils/app_config.dart';

class OsmService {
  final String _overpassUrl;
  final http.Client _client;

  OsmService({String? overpassUrl, http.Client? client})
      : _overpassUrl = overpassUrl ?? AppConfig.overpassUrl,
        _client = client ?? http.Client();

  /// Null on any failure. Overpass reports runtime errors (such as a query
  /// timeout) with HTTP 200, partial elements and a `remark`, so those count
  /// as failures too. The public instance is often busy (429 or 504), so the
  /// default endpoint asks the [mirrors] at the same time and takes the
  /// first answer.
  Future<List<Map<String, dynamic>>?> queryOverpass(String query) async {
    if (_overpassUrl != AppConfig.defaultOverpassUrl) {
      return _query(_overpassUrl, query);
    }
    final first = Completer<List<Map<String, dynamic>>?>();
    var waiting = mirrors.length + 1;
    for (final url in [_overpassUrl, ...mirrors]) {
      _query(url, query).then((found) {
        waiting--;
        if (!first.isCompleted && (found != null || waiting == 0)) {
          first.complete(found);
        }
      });
    }
    return first.future;
  }

  static const List<String> mirrors = [
    'https://overpass.private.coffee/api/interpreter',
    'https://overpass.kumi.systems/api/interpreter',
  ];

  Future<List<Map<String, dynamic>>?> _query(String url, String query) async {
    try {
      final response = await _client
          .post(
            Uri.parse(url),
            headers: {
              'User-Agent': 'SafeZones (${AppConfig.userAgentPackageName})',
            },
            body: query,
          )
          .timeout(const Duration(seconds: 30));
      if (response.statusCode != 200) {
        debugPrint('Failed to query Overpass API: ${response.statusCode}');
        return null;
      }
      final data = json.decode(response.body);
      if (data is! Map || data['elements'] is! List) {
        debugPrint('Overpass API returned no elements');
        return null;
      }
      final remark = data['remark'];
      if (remark is String && remark.contains('runtime error')) {
        debugPrint('Overpass runtime error: $remark');
        return null;
      }
      return List<Map<String, dynamic>>.from(
          (data['elements'] as List).whereType<Map>().map(
                (e) => Map<String, dynamic>.from(e),
              ));
    } catch (e) {
      debugPrint('Error querying Overpass API: $e');
      return null;
    }
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safezones/services/osm_service.dart';

OsmService serviceReturning(int status, String body) => OsmService(
  overpassUrl: 'https://overpass.test/api/interpreter',
  client: MockClient((request) async => http.Response(body, status)),
);

void main() {
  test('elements of a normal response are returned', () async {
    final elements = await serviceReturning(
      200,
      '{"elements":[{"type":"node","id":1,"lat":-1.9,"lon":30.1}]}',
    ).queryOverpass('[out:json];');
    expect(elements, hasLength(1));
    expect(elements!.first['id'], 1);
  });

  test('an empty result is an empty list, not a failure', () async {
    expect(
      await serviceReturning(200, '{"elements":[]}').queryOverpass('q'),
      isEmpty,
    );
  });

  test('a runtime error reported with HTTP 200 is a failure', () async {
    // Overpass returns the elements found so far and a remark when a query
    // times out or runs out of memory.
    const body =
        '{"elements":[],'
        '"remark":"runtime error: Query timed out in \\"query\\" at line 3 '
        'after 26 seconds."}';
    expect(await serviceReturning(200, body).queryOverpass('q'), isNull);
  });

  test('HTTP errors and bad JSON are failures', () async {
    expect(
      await serviceReturning(429, 'Too Many Requests').queryOverpass('q'),
      isNull,
    );
    expect(await serviceReturning(504, '').queryOverpass('q'), isNull);
    expect(await serviceReturning(200, '<html>').queryOverpass('q'), isNull);
    expect(
      await serviceReturning(200, '{"version":0.6}').queryOverpass('q'),
      isNull,
    );
  });

  test('the request names the app in its user agent', () async {
    late http.Request sent;
    final service = OsmService(
      overpassUrl: 'https://overpass.test/api/interpreter',
      client: MockClient((request) async {
        sent = request;
        return http.Response('{"elements":[]}', 200);
      }),
    );
    await service.queryOverpass('[out:json];');
    expect(sent.headers['User-Agent'], contains('com.alu.safezones'));
    expect(sent.body, '[out:json];');
  });

  test('both servers are asked and the one that answers wins', () async {
    final hosts = <String>[];
    final service = OsmService(
      client: MockClient((request) async {
        hosts.add(request.url.host);
        return request.url.host == 'overpass.kumi.systems'
            ? http.Response('{"elements":[]}', 200)
            : http.Response('Too Many Requests', 429);
      }),
    );
    expect(await service.queryOverpass('q'), isEmpty);
    expect(hosts, [
      'overpass-api.de',
      'overpass.private.coffee',
      'overpass.kumi.systems',
    ]);
  });
}

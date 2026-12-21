import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:safezones/services/osm_service.dart';

OsmService serviceReturning(int status, String body) => OsmService(
  overpassUrl: 'https://overpass.test/api/interpreter',
  client: MockClient((request) async => http.Response(body, status)),
);

void main() {
  test('a runtime error reported with HTTP 200 is a failure', () async {
    // Overpass returns the elements found so far and a remark when a query
    // times out or runs out of memory.
    const body =
        '{"elements":[],'
        '"remark":"runtime error: Query timed out in \\"query\\" at line 3 '
        'after 26 seconds."}';
    expect(await serviceReturning(200, body).queryOverpass('q'), isNull);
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

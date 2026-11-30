import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/osm_pedestrian_service.dart';
import 'pedestrian_router_test.dart' show graph, point;

void main() {
  test(
    'only bounded area requests are sent and reverse requests reuse the snapshot',
    () async {
      var requests = 0;
      final data = graph(sidewalks: false);
      final service = OsmPedestrianService(
        client: MockClient((request) async {
          requests++;
          expect(request.method, 'POST');
          final query = Uri.splitQueryString(request.body)['data']!;
          expect(query, contains('way["highway"]'));
          expect(query, contains('[timeout:15]'));
          expect(query, contains('[maxsize:8000000]'));
          expect(query, endsWith('out body;'));
          return http.Response(jsonEncode(data), 200);
        }),
      );
      final target = PlaceInfo(
        id: 'target',
        name: '목적지',
        address: '',
        category: 'park',
        location: point(37.5, 127.001),
        fetchedAt: DateTime.now(),
      );
      final first = await service.safetyDirections(point(37.5, 127), target);
      expect(first.fastest, isNotNull);
      expect(first.preferred, isNull);
      await service.safetyDirections(
        target.location,
        PlaceInfo(
          id: 'home',
          name: '출발점',
          address: '',
          category: 'start',
          location: point(37.5, 127),
          fetchedAt: DateTime.now(),
        ),
      );
      expect(requests, 1);
      // A moved walker can need a different area for the return leg. Throttling
      // must wait for its slot rather than falsely report missing return data.
      await service.safetyDirections(point(37.5011, 127), target);
      expect(requests, 2);
      service.close();
    },
  );
  test(
    'outages, partial responses and long routes cannot return demo safety data',
    () async {
      for (final status in [429, 504, 200]) {
        final service = OsmPedestrianService(
          client: MockClient(
            (_) async => http.Response(
              jsonEncode({'remark': 'timeout', 'elements': []}),
              status,
            ),
          ),
        );
        final target = PlaceInfo(
          id: 'target',
          name: '목적지',
          address: '',
          category: 'park',
          location: point(37.5, 127.001),
          fetchedAt: DateTime.now(),
        );
        final result = await service.safetyDirections(point(37.5, 127), target);
        expect(result.preferred, isNull);
        expect(result.notice, isNotEmpty);
        service.close();
      }
      var requests = 0;
      final service = OsmPedestrianService(
        client: MockClient((_) async {
          requests++;
          return http.Response('{}', 200);
        }),
      );
      final result = await service.safetyDirections(
        point(37.5, 127),
        PlaceInfo(
          id: 'far',
          name: '먼 목적지',
          address: '',
          category: 'park',
          location: point(37.6, 127),
          fetchedAt: DateTime.now(),
        ),
      );
      expect(requests, 0);
      expect(result.preferred, isNull);
      final inaccurate = await service.safetyDirections(
        GeoSample(37.5, 127, 100, DateTime.now()),
        PlaceInfo(
          id: 'near',
          name: '가까운 목적지',
          address: '',
          category: 'park',
          location: point(37.5, 127.001),
          fetchedAt: DateTime.now(),
        ),
      );
      expect(inaccurate.preferred, isNull);
      expect(requests, 0);
      service.close();
    },
  );
}

import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/pedestrian_router.dart';

Map<String, dynamic> graph({bool sidewalks = true, bool prohibited = false}) =>
    {
      'osm3s': {'timestamp_osm_base': '2026-11-20T00:00:00Z'},
      'elements': [
        for (final node in [
          [1, 37.5, 127.0],
          [2, 37.5, 127.001],
          [3, 37.5005, 127.0],
          [4, 37.5005, 127.001],
        ])
          {'type': 'node', 'id': node[0], 'lat': node[1], 'lon': node[2]},
        {
          'type': 'way',
          'id': 10,
          'nodes': [1, 2],
          'tags': {'highway': 'residential', if (prohibited) 'foot': 'no'},
        },
        if (sidewalks)
          {
            'type': 'way',
            'id': 11,
            'nodes': [1, 3, 4, 2],
            'tags': {'highway': 'footway', 'footway': 'sidewalk'},
          },
      ],
    };

GeoSample point(double lat, double lon) =>
    GeoSample(lat, lon, 5, DateTime(2026, 11, 20));

void main() {
  test('preferred path cannot leave the area whose roads were queried', () {
    final data = graph();
    for (final row in (data['elements'] as List).where(
      (e) => e['type'] == 'node' && [1, 2].contains(e['id']),
    )) {
      row['tags'] = {'highway': 'crossing', 'crossing:signals': 'yes'};
    }
    final options = PedestrianGraph.fromJson(
      data,
      coverageBounds: [37.4998, 126.9998, 37.5002, 127.0012],
    ).route(point(37.5, 127), point(37.5, 127.001));
    expect(options.preferred, isNull);
  });
  test(
    'foot-specific direction is respected and unknown directions are not guessed',
    () {
      for (final direction in ['yes', '-1', 'reversible']) {
        final data = graph(sidewalks: false);
        (data['elements'] as List).last['tags'] = {
          'highway': 'footway',
          'oneway:foot': direction,
        };
        final g = PedestrianGraph.fromJson(data);
        expect(
          g.route(point(37.5, 127), point(37.5, 127.001)).preferred != null,
          direction == 'yes',
        );
        expect(
          g.route(point(37.5, 127.001), point(37.5, 127)).preferred != null,
          direction == '-1',
        );
      }
    },
  );
  test('unmapped approach gaps cannot carry complete access evidence', () {
    final data = graph(sidewalks: false);
    (data['elements'] as List).last['tags'] = {'highway': 'footway'};
    final options = PedestrianGraph.fromJson(
      data,
    ).route(point(37.50015, 127), point(37.5, 127.001));
    expect(options.preferred, isNull);
    expect(options.fastest?.safety?.complete, isNot(true));
  });
  test(
    'missing road geometry prevents a false complete-evidence recommendation',
    () {
      final data = graph(sidewalks: false);
      final rows = data['elements'] as List;
      rows.last['tags'] = {'highway': 'footway'};
      rows.add({
        'type': 'way',
        'id': 40,
        'nodes': [3, 999],
        'tags': {'highway': 'residential'},
      });
      expect(
        PedestrianGraph.fromJson(
          data,
        ).route(point(37.5, 127), point(37.5, 127.001)).preferred,
        isNull,
      );
      final fast = PedestrianGraph.fromJson(
        data,
      ).route(point(37.5, 127), point(37.5, 127.001)).fastest;
      expect(fast?.safety?.complete, isNot(true));
    },
  );
  test('a duplicate line on a carriageway is not a separate sidewalk', () {
    final data = graph(sidewalks: false);
    final rows = data['elements'] as List;
    for (final n in rows.where(
      (e) => e['type'] == 'node' && [1, 2].contains(e['id']),
    )) {
      n['tags'] = {'highway': 'crossing', 'crossing:signals': 'yes'};
    }
    rows.add({
      'type': 'way',
      'id': 12,
      'nodes': [1, 2],
      'tags': {'highway': 'footway', 'footway': 'sidewalk'},
    });
    expect(
      PedestrianGraph.fromJson(
        data,
      ).route(point(37.5, 127), point(37.5, 127.001)).preferred,
      isNull,
    );
  });
  test('permit-only footways and unknown gates cannot be recommended', () {
    final permit = graph(sidewalks: false);
    (permit['elements'] as List).last['tags'] = {
      'highway': 'footway',
      'access': 'permit',
    };
    expect(
      PedestrianGraph.fromJson(
        permit,
      ).route(point(37.5, 127), point(37.5, 127.001)).preferred,
      isNull,
    );
    final gate = graph(sidewalks: false);
    (gate['elements'] as List).last['tags'] = {'highway': 'footway'};
    (gate['elements'] as List).first['tags'] = {'barrier': 'gate'};
    expect(
      PedestrianGraph.fromJson(
        gate,
      ).route(point(37.5, 127), point(37.5, 127.001)).preferred,
      isNull,
    );
  });
  test(
    'connected mapped walkways beat a shorter road for pedestrian priority',
    () {
      final data = graph();
      // These are explicitly mapped road crossings at the walkway endpoints.
      for (final row in (data['elements'] as List).where(
        (e) => e['type'] == 'node' && [1, 2].contains(e['id']),
      )) {
        row['tags'] = {'highway': 'crossing', 'crossing:signals': 'yes'};
      }
      final options = PedestrianGraph.fromJson(
        data,
      ).route(point(37.5, 127), point(37.5, 127.001));
      expect(options.fastest, isNotNull);
      expect(options.preferred, isNotNull);
      expect(options.preferred!.meters, greaterThan(options.fastest!.meters));
      expect(options.preferred!.safety!.complete, true);
      expect(options.preferred!.safetyPreferred, true);
    },
  );
  test(
    'road names or sidewalk=yes on a road do not create mapped sidewalk geometry',
    () {
      final data = graph(sidewalks: false);
      (data['elements'] as List).last['tags'] = {
        'highway': 'residential',
        'name': '안전 산책로',
        'sidewalk': 'both',
      };
      final options = PedestrianGraph.fromJson(
        data,
      ).route(point(37.5, 127), point(37.5, 127.001));
      expect(options.fastest, isNotNull);
      expect(options.preferred, isNull);
    },
  );
  test(
    'unmapped crossings and prohibited access cannot become safe routes',
    () {
      final unknown = PedestrianGraph.fromJson(
        graph(),
      ).route(point(37.5, 127), point(37.5, 127.001));
      expect(unknown.preferred, isNull);
      final denied = PedestrianGraph.fromJson(
        graph(sidewalks: false, prohibited: true),
      ).route(point(37.5, 127), point(37.5, 127.001));
      expect(denied.fastest, isNull);
      expect(denied.preferred, isNull);
      final motorroad = graph(sidewalks: false);
      (motorroad['elements'] as List).last['tags'] = {
        'highway': 'primary',
        'motorroad': 'yes',
      };
      final motor = PedestrianGraph.fromJson(
        motorroad,
      ).route(point(37.5, 127), point(37.5, 127.001));
      expect(motor.fastest, isNull);
      expect(motor.preferred, isNull);
    },
  );
  test(
    'missing node IDs never connect disconnected ways by geometric proximity',
    () {
      final data = graph(sidewalks: false);
      (data['elements'] as List).last['nodes'] = [1, 99, 2];
      final options = PedestrianGraph.fromJson(
        data,
      ).route(point(37.5, 127), point(37.5, 127.001));
      expect(options.fastest, isNull);
    },
  );
}

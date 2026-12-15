import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/services/garden_scene_driver.dart';
import 'package:flutter/material.dart' show MaterialApp;
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'support/fake_maplibre.dart';

class FakeGardenPort implements GardenMapPort {
  final tilts = <double>[];
  @override
  Future<void> tilt(double value, Duration duration) async => tilts.add(value);
  final cameras = <Map<String, dynamic>>[];
  final paths = <String, Map<String, dynamic>>{};
  @override
  Future<void> path(String id, Map<String, dynamic> data, String color) async =>
      paths[id] = data;
  @override
  Future<void> camera(
    double lat,
    double lon,
    double zoom,
    double tilt,
    double bearing,
    Duration duration,
  ) async {
    cameras.add({'lat': lat, 'lon': lon, 'tilt': tilt, 'duration': duration});
  }

  @override
  Future<List<Offset>> project(List<List<double>> points) async =>
      points.map((_) => const Offset(80, 120)).toList();
  @override
  Future<void> zoom(bool inward) async {}
  @override
  Future<void> cancelCamera() async {}
  @override
  Future<void> bounds(List<List<double>> points, Duration duration) async {}
}

class GardenVisibilityPlatform extends ReadyMapPlatform {
  final buildingVisibility = <bool>[];
  @override
  Future<void> setLayerVisibility(String id, bool visible) async {
    if (id == 'garden-buildings') buildingVisibility.add(visible);
  }

  @override
  Future<bool?> moveCamera(ml.CameraUpdate update) async {
    cameras.add(update);
    return true;
  }
}

void main() {
  testWidgets(
    'native pointer listener maps parallel up/down without consuming pinch',
    (tester) async {
      final previous = ml.MapLibrePlatform.createInstance;
      ml.MapLibrePlatform.createInstance = () => LoadingMapPlatform();
      addTearDown(() => ml.MapLibrePlatform.createInstance = previous);
      final port = FakeGardenPort();
      final active = GardenSceneDriver(port: port);
      await active.load('', (_) {}, () => fail('failed'));
      await tester.pumpWidget(MaterialApp(home: active.view()));
      final a = await tester.startGesture(const Offset(100, 250), pointer: 1);
      final b = await tester.startGesture(const Offset(220, 250), pointer: 2);
      await a.moveBy(const Offset(0, -70));
      await b.moveBy(const Offset(0, -70));
      await a.up();
      await b.up();
      await tester.pump();
      expect(port.tilts, [0]);
      final c = await tester.startGesture(const Offset(100, 180), pointer: 3);
      final d = await tester.startGesture(const Offset(220, 180), pointer: 4);
      await c.moveBy(const Offset(0, 70));
      await d.moveBy(const Offset(0, 70));
      await c.up();
      await d.up();
      await tester.pump();
      expect(port.tilts, [0, 45]);
      final e = await tester.startGesture(const Offset(100, 250), pointer: 5);
      final f = await tester.startGesture(const Offset(220, 250), pointer: 6);
      await e.moveBy(const Offset(-50, -70));
      await f.moveBy(const Offset(50, -70));
      await e.up();
      await f.up();
      await tester.pump();
      expect(port.tilts, [0, 45]);
      await active.dispose();
      await tester.pumpWidget(const MaterialApp());
    },
  );
  testWidgets(
    'a retry gets a fresh native view while one driver keeps its view',
    (tester) async {
      final previous = ml.MapLibrePlatform.createInstance;
      ml.MapLibrePlatform.createInstance = () => LoadingMapPlatform();
      addTearDown(() => ml.MapLibrePlatform.createInstance = previous);
      final a = GardenSceneDriver(), b = GardenSceneDriver();
      expect(identical(a.view(), a.view()), true);
      await tester.pumpWidget(MaterialApp(home: a.view()));
      final first = tester
          .widget<ml.MapLibreMap>(find.byType(ml.MapLibreMap))
          .key;
      final native = tester.widget<ml.MapLibreMap>(find.byType(ml.MapLibreMap));
      expect(native.initialCameraPosition?.tilt, 0);
      expect(native.zoomGesturesEnabled, true);
      expect(native.rotateGesturesEnabled, true);
      expect(native.tiltGesturesEnabled, false);
      await tester.pumpWidget(MaterialApp(home: b.view()));
      final second = tester
          .widget<ml.MapLibreMap>(find.byType(ml.MapLibreMap))
          .key;
      expect(first, isNotNull);
      expect(second, isNot(first));
      await a.dispose();
      await b.dispose();
      await tester.pumpWidget(const MaterialApp());
    },
  );
  final state = <String, dynamic>{
    'sequence': 1,
    'current': {'lat': 37.5165, 'lon': 127.112},
    'places': [
      {'lat': 37.5166, 'lon': 127.112},
    ],
    'route': [],
    'track': [],
    'navigation': false,
    'centerRequest': 0,
    'focusRequest': 0,
    'reduceMotion': true,
    'heading': 30.0,
  };
  testWidgets(
    'native bridge hides extrusions in flat mode and restores them only for 3D',
    (tester) async {
      final previous = ml.MapLibrePlatform.createInstance;
      ml.MapLibrePlatform.createInstance = () => LoadingMapPlatform();
      addTearDown(() => ml.MapLibrePlatform.createInstance = previous);
      final platform = GardenVisibilityPlatform(), driver = GardenSceneDriver();
      await driver.load('', (_) {}, () => fail('failed'));
      await tester.pumpWidget(MaterialApp(home: driver.view()));
      final native = tester.widget<ml.MapLibreMap>(find.byType(ml.MapLibreMap));
      final controller = ml.MapLibreMapController(
        maplibrePlatform: platform,
        initialCameraPosition: native.initialCameraPosition,
        annotationOrder: const [],
        annotationConsumeTapEvents: const [],
      );
      native.onMapCreated!(controller);
      await driver.update(state);
      await driver.update({...state, 'sequence': 2});
      await driver.command('show3D');
      await driver.command('showFlat');
      expect(platform.buildingVisibility, [false, true, false]);
      await driver.dispose();
      await tester.pumpWidget(const MaterialApp());
      controller.dispose();
    },
  );
  test(
    'default browse is flat and explicit tilt preserves centre and survives GPS/recenter',
    () async {
      final port = FakeGardenPort();
      final active = GardenSceneDriver(port: port);
      await active.load('', (_) {}, () => fail('failed'));
      await active.update(state);
      expect(port.cameras.last['tilt'], 0);
      final baseline = port.cameras.length;
      await active.command('show3D');
      expect(port.tilts.last, 45);
      expect(port.cameras.length, baseline);
      await active.command('showFlat');
      expect(port.tilts.last, 0);
      await active.update({...state, 'centerRequest': 1});
      expect(port.cameras.last['tilt'], 0);
      await active.update({
        ...state,
        'centerRequest': 1,
        'current': {'lat': 37.5166, 'lon': 127.112},
      });
      expect(port.cameras.last['tilt'], 0);
      await active.dispose();
    },
  );
  test(
    'same native scene retains place projections through two-stage dog camera',
    () async {
      final port = FakeGardenPort(), messages = <Map>[];
      final driver = GardenSceneDriver(port: port);
      await driver.load(
        '',
        (raw) => messages.add(jsonDecode(raw)),
        () => fail('native driver failed'),
      );
      await driver.update(state);
      port.cameras.clear();
      await driver.command('stopFollowing');
      await driver.update({...state, 'navigation': true, 'sequence': 2});
      expect(port.cameras.map((p) => p['tilt']), [0.0, 50.0]);
      expect(port.cameras.every((p) => p['duration'] == Duration.zero), true);
      expect(messages.last['sequence'], 2);
      expect(messages.last['places'], [
        [80.0, 120.0],
      ]);
      await driver.update({...state, 'navigation': true, 'sequence': 3});
      expect(port.cameras.length, 2);
      await driver.command('showFlat');
      await driver.update({
        ...state,
        'navigation': true,
        'sequence': 4,
        'current': {'lat': 37.5166, 'lon': 127.112},
      });
      expect(port.cameras.last['tilt'], 0);
      await driver.update({
        ...state,
        'navigation': true,
        'sequence': 5,
        'centerRequest': 1,
        'current': {'lat': 37.5166, 'lon': 127.112},
      });
      expect(port.cameras.skip(3).map((p) => p['tilt']), [0, 0]);
      await driver.dispose();
      await driver.update({...state, 'centerRequest': 1});
      expect(port.cameras.length, 5);
    },
  );
  test(
    'native overlays retain route breaks and selected route color',
    () async {
      final port = FakeGardenPort();
      final active = GardenSceneDriver(port: port);
      await active.load('', (_) {}, () => fail('failed'));
      await active.update({
        ...state,
        'routeColor': '#205C40',
        'route': [
          [
            [127.11, 37.51],
            [127.12, 37.52],
          ],
          [
            [127.13, 37.53],
            [127.14, 37.54],
          ],
        ],
      });
      expect(port.paths['route']!['features'], hasLength(2));
      await active.dispose();
    },
  );
}

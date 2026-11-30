import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:mungcation/features/android_map_settings_page.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'package:mungcation/widgets/illustrated_walk_map.dart';
import 'package:mungcation/widgets/android_walk_map.dart';
import 'android_services_test.dart' show MemoryMapSettings;
import 'walk_memory_test.dart' show memoryRecord;
import 'place_name_display_test.dart' show longNamedPark;
import 'package:mungcation/widgets/map_place_groups.dart';

class LoadingMapPlatform extends ml.MapLibrePlatform {
  @override
  Widget buildView(
    Map<String, dynamic> params,
    ml.OnPlatformViewCreatedCallback created,
    Set<Factory<OneSequenceGestureRecognizer>>? gestures,
  ) => const SizedBox();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class ReadyMapPlatform extends LoadingMapPlatform {
  bool created = false;
  final sources = <String, Map<String, dynamic>>{};
  final images = <String>[];
  final imageBytes = <String, Uint8List>{};
  final registeredSources = <String>{};
  @override
  Future<void> addGeoJsonSource(
    String id,
    Map<String, dynamic> data, {
    String? promoteId,
  }) async {
    registeredSources.add(id);
    sources[id] = data;
  }

  @override
  Future<void> addLineLayer(
    String sourceId,
    String layerId,
    Map<String, dynamic> properties, {
    String? belowLayerId,
    String? sourceLayer,
    double? minzoom,
    double? maxzoom,
    dynamic filter,
    required bool enableInteraction,
  }) async {
    layers[layerId] = properties;
  }

  @override
  Future<void> addCircleLayer(
    String sourceId,
    String layerId,
    Map<String, dynamic> properties, {
    String? belowLayerId,
    String? sourceLayer,
    double? minzoom,
    double? maxzoom,
    dynamic filter,
    required bool enableInteraction,
  }) async {
    layers[layerId] = properties;
  }

  @override
  Future<void> addSymbolLayer(
    String sourceId,
    String layerId,
    Map<String, dynamic> properties, {
    String? belowLayerId,
    String? sourceLayer,
    double? minzoom,
    double? maxzoom,
    dynamic filter,
    required bool enableInteraction,
  }) async {
    layers[layerId] = properties;
  }

  final layers = <String, Map<String, dynamic>>{};
  math.Point<double> screen = const math.Point(300.0, 300.0);
  @override
  Future<List<math.Point>> toScreenLocationBatch(
    Iterable<ml.LatLng> points,
  ) async => [for (final _ in points) screen];
  final cameras = <ml.CameraUpdate>[];
  final sourcesReady = Completer<void>();
  @override
  Future<bool?> animateCamera(
    ml.CameraUpdate cameraUpdate, {
    Duration? duration,
  }) async {
    cameras.add(cameraUpdate);
    return true;
  }

  @override
  Future<void> setLayerProperties(
    String id,
    Map<String, dynamic> properties,
  ) async {
    layers[id] = properties;
  }

  @override
  Widget buildView(
    Map<String, dynamic> params,
    ml.OnPlatformViewCreatedCallback callback,
    Set<Factory<OneSequenceGestureRecognizer>>? gestures,
  ) {
    if (!created) {
      created = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => callback(1));
    }
    return const SizedBox();
  }

  @override
  Future<void> initPlatform(int id) async {}
  @override
  Future<void> addImage(
    String name,
    Uint8List bytes, [
    bool sdf = false,
  ]) async {
    images.add(name);
    imageBytes[name] = bytes;
  }

  @override
  Future<void> setGeoJsonSource(String id, Map<String, dynamic> data) async {
    sources[id] = data;
    if (id == 'current' && !sourcesReady.isCompleted) sourcesReady.complete();
  }

  @override
  Future<List> queryRenderedFeatures(
    math.Point<double> point,
    List<String> layers,
    List<Object>? filter,
  ) async => [
    {
      'properties': {'placeId': 'memory:memory'},
    },
  ];
}

void main() {
  testWidgets(
    'native clustered overlay keeps panning and opens full place names',
    (tester) async {
      final factory = ml.MapLibrePlatform.createInstance;
      final fake = ReadyMapPlatform();
      ml.MapLibrePlatform.createInstance = () => fake;
      addTearDown(() => ml.MapLibrePlatform.createInstance = factory);
      final place = longNamedPark();
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: IllustratedWalkMap(
              samples: const [],
              route: const [],
              places: [place, place],
              placeLabels: const {},
              current: null,
              onPlace: (id) => selected = id,
              onFallback: () {},
              centerRequest: 0,
              fit: false,
              showBadge: false,
              routeColor: Colors.green,
            ),
          ),
        ),
      );
      await tester.pump();
      fake.onMapStyleLoadedPlatform(null);
      for (var i = 0; i < 100 && !fake.sourcesReady.isCompleted; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      await tester.pump();
      expect(find.byType(MapPlaceGroupButton), findsOneWidget);
      final center = tester.getCenter(find.byType(MapPlaceGroupButton));
      final drag = await tester.startGesture(center);
      await drag.moveBy(const Offset(40, 0));
      await drag.up();
      await tester.pump();
      expect(find.text('주변 장소 2곳'), findsNothing);
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(find.text(place.displayName), findsNWidgets(2));
      await tester.tap(find.text(place.displayName).first);
      await tester.pumpAndSettle();
      expect(selected, place.id);
      expect(fake.images, isEmpty);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'native overlay keeps private memory IDs and removes stale pins on refresh',
    (tester) async {
      final factory = ml.MapLibrePlatform.createInstance;
      final fake = ReadyMapPlatform();
      ml.MapLibrePlatform.createInstance = () => fake;
      addTearDown(() => ml.MapLibrePlatform.createInstance = factory);
      final record = memoryRecord(photo: 'memory.jpg');
      String? selected;
      Widget view(
        bool withMemory, {
        Color color = Colors.green,
        bool hasCurrent = true,
      }) => MaterialApp(
        home: Scaffold(
          body: IllustratedWalkMap(
            samples: record.samples,
            route: const [],
            places: [if (withMemory) record.memoryPlace!],
            placeLabels: {record.memoryPlace!.id: record.memoryCaption},
            current: hasCurrent ? record.samples.first : null,
            onPlace: (id) => selected = id,
            onFallback: () {},
            centerRequest: 0,
            fit: false,
            showBadge: true,
            routeColor: color,
          ),
        ),
      );
      await tester.pumpWidget(view(true, hasCurrent: false));
      await tester.pumpWidget(view(true));
      await tester.pump();
      fake.onMapStyleLoadedPlatform(null);
      for (var i = 0; i < 100 && !fake.sourcesReady.isCompleted; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      expect(
        fake.sourcesReady.isCompleted,
        true,
        reason: 'All overlays must finish updating',
      );
      expect(
        find.byType(PixelPlaceMarker),
        findsOneWidget,
        reason:
            'Place names must paint through Flutter, independent of native symbol textures',
      );
      expect(find.text(record.memoryCaption), findsOneWidget);
      expect(
        fake.registeredSources,
        containsAll(['places', 'current', 'track', 'route', 'paws']),
      );
      expect(
        fake.images,
        isEmpty,
        reason: 'Avoid the failing native bitmap atlas',
      );
      expect(
        fake.cameras,
        isNotEmpty,
        reason:
            'A GPS fix received before style readiness must still center the map',
      );
      final features = fake.sources['places']!['features'] as List;
      expect(features.single['properties']['placeId'], record.memoryPlace!.id);
      expect(
        features.single['properties']['label'],
        contains(record.memoryCaption),
      );
      expect(fake.sources['current']!['features'], hasLength(1));
      await tester.tapAt(
        tester.getCenter(find.byIcon(Icons.photo_camera_outlined)),
      );
      await tester.pump();
      expect(selected, record.memoryPlace!.id);
      selected = null;
      final drag = await tester.startGesture(
        tester.getCenter(find.byIcon(Icons.photo_camera_outlined)),
      );
      await drag.moveBy(const Offset(40, 0));
      await drag.up();
      await tester.pump();
      expect(
        selected,
        isNull,
        reason: 'Dragging a marker must not open a place',
      );
      final previous = tester.getCenter(find.byType(PixelPlaceMarker));
      fake.screen = const math.Point(600.0, 300.0);
      tester
          .widget<ml.MapLibreMap>(find.byType(ml.MapLibreMap))
          .onCameraIdle!();
      await tester.pump();
      await tester.pump();
      final moved = tester.getCenter(find.byType(PixelPlaceMarker));
      expect(
        moved.dx - previous.dx,
        closeTo(300 / tester.view.devicePixelRatio, .1),
      );
      await tester.pumpWidget(view(false, color: Colors.orange));
      await tester.pump();
      expect(fake.sources['places']!['features'], isEmpty);
      expect(fake.layers['route']?['line-color'], '#ff9800');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'native map offers fallback after timeout without a loading spinner',
    (tester) async {
      final factory = ml.MapLibrePlatform.createInstance;
      ml.MapLibrePlatform.createInstance = LoadingMapPlatform.new;
      addTearDown(() => ml.MapLibrePlatform.createInstance = factory);
      var fallback = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: IllustratedWalkMap(
              samples: const [],
              route: const [],
              places: const [],
              placeLabels: const {},
              current: null,
              onPlace: null,
              onFallback: () => fallback++,
              centerRequest: 0,
              fit: false,
              showBadge: true,
              routeColor: Colors.green,
            ),
          ),
        ),
      );
      final map = tester.widget<ml.MapLibreMap>(find.byType(ml.MapLibreMap));
      expect(map.initialCameraPosition!.tilt, 45);
      expect(
        ml.MapLibreMap.useHybridComposition,
        true,
        reason: 'Android map frames must composite with Flutter overlays',
      );
      expect(map.myLocationEnabled, false, reason: 'No second GPS tracker');
      expect((jsonDecode(map.styleString)['sources'] as Map).keys, [
        'openmaptiles',
      ]);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pump(const Duration(seconds: 16));
      expect(find.text('입체 지도 연결이 원활하지 않아요.'), findsOneWidget);
      await tester.tap(find.text('기본 지도로 보기'));
      expect(fallback, 1);
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('map presentation preference is saved with existing endpoints', (
    tester,
  ) async {
    final store = MemoryMapSettings();
    final config = AndroidMapConfiguration(store: store);
    await tester.pumpWidget(
      MaterialApp(home: AndroidMapSettingsPage(configuration: config)),
    );
    expect(
      tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
      true,
    );
    await tester.tap(find.byType(SwitchListTile));
    await tester.pump();
    await tester.ensureVisible(find.text('지도 설정 저장'));
    await tester.tap(find.text('지도 설정 저장'));
    await tester.pumpAndSettle();
    expect(config.illustrated, false);
    expect(jsonDecode(store.raw!)['illustrated'], false);
    expect(config.value.routing, const AndroidMapEndpoints().routing);
    await tester.pumpWidget(const SizedBox());
    config.dispose();
  });
}

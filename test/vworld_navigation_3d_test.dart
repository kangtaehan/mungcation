import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'package:mungcation/services/vworld_navigation_style.dart';
import 'package:mungcation/widgets/vworld_navigation_map.dart';
import 'package:mungcation/widgets/map_explorer_layout.dart';
import 'support/fake_maplibre.dart' show ReadyMapPlatform, LoadingMapPlatform;

void main() {
  testWidgets('3D timeout remains VWorld and its status fits large text', (
    tester,
  ) async {
    final factory = ml.MapLibrePlatform.createInstance;
    ml.MapLibrePlatform.createInstance = () => LoadingMapPlatform();
    addTearDown(() => ml.MapLibrePlatform.createInstance = factory);
    final endpoint = const AndroidMapEndpoints().withVWorldProxy(
      'https://example.com/api/vworld-tiles',
    );
    final current = GeoSample(37.44, 129.16, 5, DateTime.now());
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 220,
            height: 120,
            child: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(2)),
              child: VWorldNavigationMap(
                endpoints: endpoint,
                current: current,
                samples: [current],
                route: [current],
                onFlat: () {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 16));
    expect(find.textContaining('다른 지도로 전환하지 않아요'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(
      jsonDecode(
        tester.widget<ml.MapLibreMap>(find.byType(ml.MapLibreMap)).styleString,
      )['sources']['vworld']['tiles'],
      [endpoint.tiles],
    );
    await tester.pumpWidget(const SizedBox());
  });
  final endpoints = const AndroidMapEndpoints().withVWorldProxy(
    'https://example.com/api/vworld-tiles',
  );
  test(
    '3D camera style uses only VWorld raster, no outside buildings or fallback',
    () {
      final style = vworldNavigationStyle(endpoints);
      final source = (style['sources'] as Map)['vworld'];
      expect(source['type'], 'raster');
      expect(source['tiles'], [endpoints.tiles]);
      expect(source['volatile'], isTrue);
      expect(jsonEncode(style), isNot(contains('openfreemap')));
      expect(jsonEncode(style), isNot(contains('openstreetmap')));
      expect(
        (style['layers'] as List).any(
          (layer) => layer['type'] == 'fill-extrusion',
        ),
        isFalse,
      );
      expect(
        () => vworldNavigationStyle(const AndroidMapEndpoints()),
        throwsArgumentError,
      );
    },
  );
  testWidgets(
    '3D view loads a pitched VWorld camera and supports manual 2D exit',
    (tester) async {
      final factory = ml.MapLibrePlatform.createInstance;
      final fake = ReadyMapPlatform();
      ml.MapLibrePlatform.createInstance = () => fake;
      addTearDown(() => ml.MapLibrePlatform.createInstance = factory);
      final now = DateTime.now();
      final current = GeoSample(37.44, 129.16, 5, now);
      var exited = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MapSheetInset(
              top: 100,
              bottom: 150,
              child: VWorldNavigationMap(
                endpoints: endpoints,
                current: current,
                samples: [current],
                route: [current, GeoSample(37.441, 129.16, 0, now)],
                onFlat: () => exited = true,
                instruction: '앞길을 확인해 주세요.',
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      tester
          .widget<ml.MapLibreMap>(find.byType(ml.MapLibreMap))
          .onStyleLoadedCallback!();
      await tester.pumpAndSettle();
      final map = tester.widget<ml.MapLibreMap>(find.byType(ml.MapLibreMap));
      expect(map.initialCameraPosition!.tilt, 50);
      expect(fake.cameras, isNotEmpty);
      expect(fake.cameraInsets.last.top, greaterThan(100));
      expect(fake.sources.containsKey('route'), isTrue);
      await tester.tap(find.byTooltip('평면 지도 보기'));
      await tester.pump();
      expect(exited, isTrue);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

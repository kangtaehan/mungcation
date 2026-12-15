import 'additional_features_test.dart' show picture;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:mungcation/widgets/android_walk_map.dart';
import 'package:mungcation/widgets/map_place_groups.dart';
import 'package:mungcation/widgets/vworld_navigation_map.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'android_map_widget_test.dart' show MemoryTiles;
import 'android_services_test.dart' show MemoryMapSettings;
import 'walk_memory_test.dart' show memoryRecord;
import 'place_name_display_test.dart' show longNamedPark;
import 'support/fake_maplibre.dart';

void main() {
  testWidgets('current raster clusters retain drag, full names and selection', (
    tester,
  ) async {
    final place = longNamedPark();
    String? selected;
    final bytes = (await tester.runAsync(picture))!;
    final config = AndroidMapConfiguration(store: MemoryMapSettings());
    addTearDown(config.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AndroidWalkMap(
            configuration: config,
            tileProvider: MemoryTiles(bytes),
            places: [place, place],
            current: place.location,
            showBadge: false,
            onPlace: (id) => selected = id,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byType(MapPlaceGroupButton);
    expect(button, findsOneWidget);
    final center = tester.getCenter(button);
    final drag = await tester.startGesture(center);
    await drag.moveBy(const Offset(40, 0));
    await drag.up();
    await tester.pumpAndSettle();
    expect(selected, isNull);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.text(place.displayName), findsNWidgets(2));
    await tester.tap(find.text(place.displayName).first);
    await tester.pumpAndSettle();
    expect(selected, place.id);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'current raster preserves private memory identity and removes stale pins',
    (tester) async {
      final bytes = (await tester.runAsync(picture))!;
      final record = memoryRecord(photo: 'memory.jpg');
      final config = AndroidMapConfiguration(store: MemoryMapSettings());
      addTearDown(config.dispose);
      String? selected;
      Widget view(bool visible) => MaterialApp(
        home: Scaffold(
          body: AndroidWalkMap(
            configuration: config,
            tileProvider: MemoryTiles(bytes),
            current: record.samples.first,
            samples: record.samples,
            places: [if (visible) record.memoryPlace!],
            placeLabels: {record.memoryPlace!.id: record.memoryCaption},
            onPlace: (id) => selected = id,
          ),
        ),
      );
      await tester.pumpWidget(view(true));
      await tester.pumpAndSettle();
      expect(find.text(record.memoryCaption), findsOneWidget);
      final pin = find.byType(PixelPlaceMarker);
      expect(pin, findsOneWidget);
      final drag = await tester.startGesture(tester.getCenter(pin));
      await drag.moveBy(const Offset(40, 0));
      await drag.up();
      await tester.pumpAndSettle();
      expect(selected, isNull);
      await tester.tap(pin);
      await tester.pumpAndSettle();
      expect(selected, record.memoryPlace!.id);
      await tester.pumpWidget(view(false));
      await tester.pumpAndSettle();
      expect(find.byType(PixelPlaceMarker), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'retained 3D failure uses VWorld only with manual flat exit and no second GPS',
    (tester) async {
      final factory = ml.MapLibrePlatform.createInstance;
      ml.MapLibrePlatform.createInstance = LoadingMapPlatform.new;
      addTearDown(() => ml.MapLibrePlatform.createInstance = factory);
      var exits = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VWorldNavigationMap(
              endpoints: const AndroidMapEndpoints().withVWorldProxy(
                'https://example.com/api/vworld-tiles',
              ),
              current: null,
              samples: const [],
              route: const [],
              onFlat: () => exits++,
            ),
          ),
        ),
      );
      final map = tester.widget<ml.MapLibreMap>(find.byType(ml.MapLibreMap));
      expect(map.initialCameraPosition!.tilt, 50);
      expect(map.myLocationEnabled, false);
      expect(ml.MapLibreMap.useHybridComposition, true);
      expect(map.styleString, isNot(contains('openfreemap')));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      await tester.pump(const Duration(seconds: 16));
      // The failure panel offers only the same provider's flat presentation.
      final buttons = find.byType(TextButton);
      expect(buttons, findsNWidgets(2));
      await tester.tap(buttons.last);
      expect(exits, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );
  test(
    'legacy presentation preference remains readable without changing routing data',
    () async {
      final store = MemoryMapSettings();
      final config = AndroidMapConfiguration(store: store);
      await config.save(config.value, illustrated: false);
      final next = AndroidMapConfiguration(store: store);
      await next.load();
      expect(next.illustrated, false);
      expect(next.value.routing, config.value.routing);
      config.dispose();
      next.dispose();
    },
  );
}

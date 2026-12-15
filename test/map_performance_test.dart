import 'additional_features_test.dart' show picture;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:flutter_map/flutter_map.dart';
import 'package:mungcation/widgets/android_walk_map.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/walk_session.dart';
import 'package:mungcation/widgets/vworld_navigation_map.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation;
import 'walking_reroute_test.dart' show mountWalk;
import 'support/fake_maplibre.dart' show ReadyMapPlatform;
import 'android_map_widget_test.dart' show MemoryTiles;
import 'android_services_test.dart' show MemoryMapSettings;

void main() {
  testWidgets(
    'raster retains path geometry on clocks and refreshes real changes',
    (tester) async {
      final bytes = (await tester.runAsync(picture))!;
      final config = AndroidMapConfiguration(store: MemoryMapSettings());
      addTearDown(config.dispose);
      final here = GeoSample(37.44, 129.16, 5, DateTime.now());
      final path = [here, GeoSample(37.441, 129.16, 5, here.time)];
      Future<void> mount({
        Color color = Colors.green,
        List<GeoSample>? track,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AndroidWalkMap(
                configuration: config,
                tileProvider: MemoryTiles(bytes),
                current: here,
                samples: track ?? [here],
                route: List.of(path),
                routeColor: color,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await mount();
      final original = tester
          .widget<PolylineLayer>(find.byType(PolylineLayer))
          .polylines;
      await mount();
      expect(
        identical(
          original,
          tester.widget<PolylineLayer>(find.byType(PolylineLayer)).polylines,
        ),
        isTrue,
      );
      await mount(color: Colors.orange, track: path);
      final changed = tester
          .widget<PolylineLayer>(find.byType(PolylineLayer))
          .polylines;
      expect(identical(original, changed), isFalse);
      expect(changed.first.points, hasLength(2));
      expect(changed.last.color, Colors.orange);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'stationary clock rebuilds issue no extra native camera or inset calls',
    (tester) async {
      final factory = ml.MapLibrePlatform.createInstance;
      final fake = ReadyMapPlatform();
      ml.MapLibrePlatform.createInstance = () => fake;
      addTearDown(() => ml.MapLibrePlatform.createInstance = factory);
      final now = DateTime.now();
      final here = GeoSample(37.44, 129.16, 5, now);
      final path = [here, GeoSample(37.441, 129.16, 0, now)];
      Future<void> mount(
        int tick, {
        GeoSample? current,
        bool clear = false,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VWorldNavigationMap(
                endpoints: const AndroidMapEndpoints().withVWorldProxy(
                  'https://example.com/api/vworld-tiles',
                ),
                current: current ?? here,
                samples: clear ? const [] : [here],
                route: clear ? const [] : List.of(path),
                routeColor: clear ? Colors.orange : Colors.green,
                instruction: '$tick',
                onFlat: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await mount(0);
      tester
          .widget<ml.MapLibreMap>(find.byType(ml.MapLibreMap))
          .onStyleLoadedCallback!();
      await tester.pumpAndSettle();
      final cameras = fake.cameras.length, insets = fake.cameraInsets.length;
      for (var tick = 1; tick <= 5; tick++) {
        await mount(tick);
      }
      // Deterministic work counters, not a device FPS claim.
      debugPrint(
        'MAP_WORK idle_rebuilds=5 cameras=${fake.cameras.length - cameras} insets=${fake.cameraInsets.length - insets}',
      );
      expect(fake.cameras.length, cameras);
      expect(fake.cameraInsets.length, insets);
      expect(find.text('5'), findsOneWidget);
      final native = tester.widget<ml.MapLibreMap>(find.byType(ml.MapLibreMap));
      await mount(
        6,
        current: GeoSample(
          37.4401,
          129.16,
          5,
          now.add(const Duration(seconds: 10)),
        ),
      );
      expect(fake.cameras.length, cameras + 1);
      expect(
        identical(
          native,
          tester.widget<ml.MapLibreMap>(find.byType(ml.MapLibreMap)),
        ),
        isTrue,
      );
      await mount(7, clear: true);
      expect(fake.sources['route']!['features'], isEmpty);
      expect(fake.sources['track']!['features'], isEmpty);
      expect(fake.layers['route']!['line-color'], '#ff9800');
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'unchanged route plan reuses geometry; replacement invalidates it',
    (tester) async {
      final walk = await mountWalk(tester);
      final route = walk.page.plannedRoute!;
      expect(identical(route, walk.page.plannedRoute), isTrue);
      walk.page.routes = [WalkingRoute('new', 100, 120, route.samples, [])];
      expect(identical(route, walk.page.plannedRoute), isFalse);
    },
  );
  test(
    'GPS snapshots are reused until an accepted fix and retain immutable history',
    () async {
      final clock = DateTime.now();
      final app = AppController(MemoryRepository());
      await app.load();
      final source = FakeLocation(GeoSample(37.5, 127, 5, clock));
      final session = WalkSession(app, source: source, now: () => clock);
      addTearDown(() async {
        session.dispose();
        app.dispose();
        await source.events.close();
      });
      await session.start();
      final before = session.samples;
      expect(identical(before, session.samples), isTrue);
      expect(() => before.clear(), throwsUnsupportedError);
      session.accept(
        GeoSample(37.5001, 127, 5, clock.add(const Duration(seconds: 10))),
      );
      expect(before, hasLength(1));
      expect(session.samples, hasLength(2));
      expect(identical(before, session.samples), isFalse);
    },
  );
}

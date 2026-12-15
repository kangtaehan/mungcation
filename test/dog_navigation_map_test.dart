import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'package:mungcation/widgets/android_walk_map.dart';
import 'package:mungcation/widgets/map_explorer_layout.dart';
import 'additional_features_test.dart' show picture;
import 'android_map_widget_test.dart' show MemoryTiles;
import 'android_services_test.dart' show MemoryMapSettings;

void main() {
  testWidgets(
    'dog follow uses visible lower anchor, pauses on pan, resumes and exits',
    (tester) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final tiles = MemoryTiles((await tester.runAsync(picture))!);
      final config = AndroidMapConfiguration(
        store: MemoryMapSettings(),
        enforceVWorld: true,
        vworldKey: '',
        vworldProxyUrl: 'https://example.com/api/vworld-tiles',
      );
      final now = DateTime.now();
      GeoSample position(int seconds) => GeoSample(
        37.44,
        129.16 + seconds * .00002,
        5,
        now.add(Duration(seconds: seconds)),
      );
      Future<void> mount(
        int seconds, {
        bool active = true,
        bool reduced = false,
        double top = 130,
        double bottom = 266,
        int search = 0,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                disableAnimations: reduced,
                textScaler: TextScaler.linear(reduced ? 2 : 1),
              ),
              child: Scaffold(
                body: MapSheetInset(
                  top: top,
                  bottom: bottom,
                  child: AndroidWalkMap(
                    configuration: config,
                    tileProvider: tiles,
                    current: position(seconds),
                    navigationActive: active,
                    navigationLabel: '앞쪽 경로를 따라 걸어 주세요.\n남은 0.30km · 약 5분',
                    route: [position(0), position(100)],
                    focusRequest: search,
                    focusPlaces: search > 0,
                    places: search == 0
                        ? const []
                        : [
                            PlaceInfo(
                              id: 'kakao-1',
                              name: '검색 장소',
                              address: '',
                              category: 'cafe',
                              location: GeoSample(37.5, 127, 0, now),
                              fetchedAt: now,
                            ),
                          ],
                    showBadge: false,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await mount(0);
      final controller = tester
          .widget<FlutterMap>(find.byType(FlutterMap))
          .mapController!;
      Offset projected(int seconds) => controller.camera.latLngToScreenOffset(
        LatLng(position(seconds).latitude, position(seconds).longitude),
      );
      expect(projected(0).dx, closeTo(195, 2));
      expect(projected(0).dy, closeTo(130 + (700 - 266 - 130) * .7, 2));
      expect(find.byKey(const ValueKey('navigation-dog')), findsOneWidget);
      expect(find.textContaining('남은 0.30km'), findsOneWidget);
      expect(config.value.isVWorld, isTrue);
      await mount(10);
      expect(controller.camera.rotation % 360, closeTo(270, 1));
      expect(projected(10).dy, closeTo(342.8, 2));
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      map.options.onPositionChanged!(controller.camera, true);
      await tester.pumpAndSettle();
      expect(find.text('강아지 따라가기'), findsOneWidget);
      controller.move(const LatLng(37.445, 129.17), 16);
      await mount(20);
      expect(controller.camera.center.latitude, closeTo(37.445, 1e-6));
      await tester.tap(find.text('강아지 따라가기'));
      await tester.pumpAndSettle();
      expect(projected(20).dy, closeTo(342.8, 2));
      await mount(20, search: 1);
      expect(find.text('강아지 따라가기'), findsOneWidget);
      final searched = controller.camera.latLngToScreenOffset(
        const LatLng(37.5, 127),
      );
      expect(searched.dx, closeTo(195, 2));
      expect(searched.dy, closeTo(282, 2));
      await mount(20, active: false);
      expect(controller.camera.rotation, closeTo(0, .1));
      expect(find.byKey(const ValueKey('navigation-dog')), findsNothing);
      for (final size in [const Size(320, 568), const Size(568, 220)]) {
        tester.view.physicalSize = size;
        await mount(20, reduced: true, top: 0, bottom: 0);
        expect(find.byKey(const ValueKey('navigation-dog')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await mount(20, active: false, reduced: true, top: 0, bottom: 0);
      }
      expect(tester.takeException(), isNull);
    },
  );
}

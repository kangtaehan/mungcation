import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'package:mungcation/widgets/android_walk_map.dart';
import 'package:mungcation/widgets/map_explorer_layout.dart';
import 'additional_features_test.dart' show picture;
import 'android_services_test.dart' show MemoryMapSettings;
import 'android_map_widget_test.dart' show MemoryTiles;

void main() {
  testWidgets(
    'outside-Korea emulator GPS does not violate the map camera constraint',
    (tester) async {
      final bytes = (await tester.runAsync(picture))!;
      final config = AndroidMapConfiguration(
        store: MemoryMapSettings(),
        enforceVWorld: true,
        vworldKey: '',
        vworldProxyUrl: 'https://example.com/api/vworld-tiles',
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AndroidWalkMap(
              configuration: config,
              tileProvider: MemoryTiles(bytes),
              current: GeoSample(37.42, -122.08, 5, DateTime.now()),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'camera centers in visible map, focuses remote search, and retains manual pan',
    (tester) async {
      tester.view.physicalSize = const Size(390, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final bytes = (await tester.runAsync(picture))!;
      final config = AndroidMapConfiguration(store: MemoryMapSettings());
      final now = DateTime.now();
      final current = GeoSample(37.5, 127, 5, now);
      PlaceInfo venue() => PlaceInfo(
        id: 'kakao-1',
        name: '삼척 카페',
        address: '',
        category: 'cafe',
        location: GeoSample(37.44, 129.16, 0, now),
        fetchedAt: now,
      );
      Future<void> mount({
        bool search = false,
        int request = 0,
        int focusRequest = 0,
      }) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MapSheetInset(
                top: 130,
                bottom: 266,
                child: AndroidWalkMap(
                  configuration: config,
                  tileProvider: MemoryTiles(bytes),
                  current: current,
                  places: [venue()],
                  focusPlaces: search,
                  centerRequest: request,
                  focusRequest: focusRequest,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await mount();
      final controller = tester
          .widget<FlutterMap>(find.byType(FlutterMap))
          .mapController!;
      var point = controller.camera.latLngToScreenOffset(
        const LatLng(37.5, 127),
      );
      expect(point.dx, closeTo(195, 2));
      expect(point.dy, closeTo((130 + 700 - 266) / 2, 2));
      expect(controller.camera.zoom, inInclusiveRange(16, 19));
      await mount(search: true);
      point = controller.camera.latLngToScreenOffset(
        const LatLng(37.44, 129.16),
      );
      expect(point.dx, closeTo(195, 2));
      expect(point.dy, closeTo((130 + 700 - 266) / 2, 2));
      controller.move(const LatLng(37.445, 129.17), 16.3);
      await mount(search: true);
      expect(controller.camera.center.latitude, closeTo(37.445, 1e-7));
      expect(controller.camera.zoom, closeTo(16.3, 1e-7));
      await mount(search: true, focusRequest: 1);
      point = controller.camera.latLngToScreenOffset(
        const LatLng(37.44, 129.16),
      );
      expect(point.dx, closeTo(195, 2));
      await mount(search: true, request: 1);
      point = controller.camera.latLngToScreenOffset(const LatLng(37.5, 127));
      expect(point.dy, closeTo((130 + 700 - 266) / 2, 2));
      expect(tester.takeException(), isNull);
    },
  );
}

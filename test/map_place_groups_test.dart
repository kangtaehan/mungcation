import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/widgets/map_place_groups.dart';
import 'package:mungcation/widgets/android_walk_map.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'package:flutter_map/flutter_map.dart';
import 'android_map_widget_test.dart' show MemoryTiles;
import 'android_services_test.dart' show MemoryMapSettings;
import 'additional_features_test.dart' show picture;
import 'place_name_display_test.dart' show longNamedPark;

void main() {
  testWidgets('compact cluster count remains inside its marker at large text', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Center(
            child: SizedBox(
              width: 112,
              height: 52,
              child: MapPlaceGroupButton(count: 120, onTap: () {}),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
  PlaceInfo place(String id, double longitude, {String category = 'park'}) =>
      PlaceInfo(
        id: id,
        name: '전체 이름을 보존하는 $id 공원',
        address: '테스트 주소',
        category: category,
        location: GeoSample(37.5, longitude, 5, DateTime(2026)),
        fetchedAt: DateTime(2026),
      );
  test(
    'visible member anchors a group even when an offscreen place came first',
    () {
      final groups = groupMapPlaces(
        [place('outside', 127), place('inside', 127)],
        [const Offset(-80, 40), const Offset(80, 40)],
        viewport: const Rect.fromLTWH(0, 0, 300, 600),
      );
      expect(groups.single.anchor, const Offset(80, 40));
      expect(
        groups.single.members.map((p) => p.id),
        containsAll(['outside', 'inside']),
      );
    },
  );
  test('private memories never join public place groups', () {
    final places = [
      place('a', 127),
      place('b', 127),
      place('memory:a', 127, category: 'memory'),
    ];
    final groups = groupMapPlaces(places, List.filled(3, Offset.zero));
    expect(groups.map((g) => g.members.length), [2, 1]);
    expect(groups.expand((g) => g.members).map((p) => p.id), [
      'a',
      'b',
      'memory:a',
    ]);
  });
  testWidgets(
    'real raster map regroups on zoom and chooser preserves exact selection',
    (tester) async {
      final bytes = (await tester.runAsync(picture))!;
      final config = AndroidMapConfiguration(store: MemoryMapSettings());
      addTearDown(config.dispose);
      final places = [place('a', 127), place('b', 127.001)];
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AndroidWalkMap(
              tileProvider: MemoryTiles(bytes),
              configuration: config,
              current: places.first.location,
              places: places,
              onPlace: (id) => selected = id,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MapPlaceGroupButton), findsOneWidget);
      await tester.tap(find.byType(MapPlaceGroupButton));
      await tester.pumpAndSettle();
      await tester.tap(find.text(places[1].name));
      await tester.pumpAndSettle();
      expect(selected, 'b');
      final map = tester.widget<FlutterMap>(find.byType(FlutterMap));
      map.mapController!.move(map.mapController!.camera.center, 19);
      await tester.pumpAndSettle();
      expect(find.byType(MapPlaceGroupButton), findsNothing);
      expect(find.byType(PixelPlaceMarker), findsNWidgets(2));
      expect(tester.takeException(), isNull);
    },
  );
  test('nearby markers group without losing places and separate on zoom', () {
    final a = longNamedPark();
    final b = longNamedPark();
    final near = groupMapPlaces([a, b], [Offset.zero, const Offset(30, 20)]);
    expect(near, hasLength(1));
    expect(near.single.members, [a, b]);
    expect(
      groupMapPlaces([a, b], [Offset.zero, const Offset(300, 200)]),
      hasLength(2),
    );
    expect(groupMapPlaces([a], [const Offset(double.nan, 0)]), isEmpty);
  });
  testWidgets('group chooser shows full names and selects a real place ID', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(280, 653);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final place = longNamedPark();
    final other = PlaceInfo(
      id: 'second',
      name: '두 번째 확인된 장소',
      address: '테스트 주소',
      category: 'park',
      location: place.location,
      fetchedAt: place.fetchedAt,
    );
    String? selected;
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => MapPlaceGroupButton(
              count: 2,
              onTap: () => showMapPlaceGroup(context, [
                place,
                other,
              ], onPlace: (id) => selected = id),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(MapPlaceGroupButton));
    await tester.pumpAndSettle();
    expect(find.text(place.displayName), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text(other.name),
      150,
      scrollable: find.descendant(
        of: find.byType(ListView),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(other.name));
    await tester.pumpAndSettle();
    await tester.tap(find.text(other.name));
    await tester.pumpAndSettle();
    expect(selected, other.id);
    expect(find.text('주변 장소 2곳'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

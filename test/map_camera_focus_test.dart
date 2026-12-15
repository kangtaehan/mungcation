import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/features/walking_page.dart';
import 'package:mungcation/models/pet_admission.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/exploration_catalog.dart';
import 'package:mungcation/services/walk_session.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation;
import 'general_search_map_test.dart' show GeneralMaps;
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/widgets/map_camera_focus.dart';

void main() {
  testWidgets(
    'explicit search takes camera priority over nearby exploration context',
    (tester) async {
      final now = DateTime.now(),
          here = GeoSample(37.5, 127, 5, DateTime.now());
      final background = PlaceInfo(
        id: 'fixture-background',
        name: '배경 탐험 장소',
        address: '',
        category: 'civic',
        location: here,
        fetchedAt: now,
        admission: const PetAdmission(
          status: PetAdmissionStatus.allowed,
          sourceName: '테스트 자료',
          sourceUrl: 'https://example.org/policy',
        ),
      );
      final result = PlaceInfo(
        id: 'kakao-123',
        name: '삼척 검색 결과',
        address: '',
        category: 'cafe',
        location: GeoSample(37.44, 129.16, 0, now),
        fetchedAt: now,
      );
      final catalog = ExplorationCatalog([
        ExplorationTarget(
          id: background.id,
          region: 'fixture',
          badge: 'fixture',
          place: background,
        ),
      ]);
      final app = AppController(
        MemoryRepository(),
        explorationLoader: () async => catalog,
      );
      await app.load();
      await app.loadExploration();
      final source = FakeLocation(here);
      final session = WalkSession(app, source: source)..current = here;
      final maps = GeneralMaps()..results = [result];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WalkingPage(
              controller: app,
              session: session,
              maps: maps,
              visible: false,
            ),
          ),
        ),
      );
      final state = tester.state<WalkingPageState>(find.byType(WalkingPage));
      state.query.text = '삼척 카페';
      await state.search();
      await tester.pump();
      expect(state.mapPlaces.first.id, result.id);
      expect(state.mapPlaces.map((p) => p.id), contains(background.id));
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      app.dispose();
      await source.events.close();
    },
  );
  GeoSample fix(double lat, double lon) =>
      GeoSample(lat, lon, 0, DateTime(2026));
  final current = fix(37.5, 127);
  MapCameraFrame frame({
    GeoSample? location,
    List<GeoSample> places = const [],
    List<GeoSample> route = const [],
    bool search = false,
  }) => mapCameraFrame(
    viewport: const Size(390, 700),
    obscured: const EdgeInsets.fromLTRB(0, 130, 0, 266),
    current: location ?? current,
    places: places,
    route: route,
    focusPlaces: search,
  )!;
  test('initial location remains local despite distant nearby markers', () {
    final f = frame(places: [fix(37.55, 127.05)]);
    expect((f.north + f.south) / 2, closeTo(current.latitude, 1e-7));
    expect((f.east - f.west) * 111320 * .793, closeTo(400, 10));
    expect(f.padding.bottom, greaterThan(f.padding.top));
  });
  test(
    'remote searches focus first result without including the user or outliers',
    () {
      final first = fix(37.44, 129.16);
      final f = frame(
        places: [first, fix(37.441, 129.161), fix(37.6, 129.3)],
        search: true,
      );
      expect(f.west, greaterThan(129));
      expect(f.east, lessThan(129.2));
      expect(first.latitude, inInclusiveRange(f.south, f.north));
    },
  );
  test(
    'route overview retains endpoints instead of clipping to the local search',
    () {
      final f = frame(route: [current, fix(37.6, 127.1)], search: true);
      expect(f.south, lessThanOrEqualTo(37.5));
      expect(f.north, greaterThanOrEqualTo(37.6));
      expect(f.east, greaterThanOrEqualTo(127.1));
    },
  );
  test(
    'single result works without GPS; small viewports keep positive visible area',
    () {
      final f = mapCameraFrame(
        viewport: const Size(320, 180),
        obscured: const EdgeInsets.only(top: 150, bottom: 170),
        places: [fix(37.44, 129.16)],
        focusPlaces: true,
      )!;
      expect(f.padding.vertical, lessThan(180));
      expect(f.north, greaterThan(f.south));
      expect(mapCameraFrame(viewport: const Size(390, 700)), isNull);
    },
  );
  test('coordinate equality ignores new lists and timestamps', () {
    expect(sameCameraPoints([current], [fix(37.5, 127)]), true);
    expect(sameCameraPoints([current], [fix(37.51, 127)]), false);
  });
}

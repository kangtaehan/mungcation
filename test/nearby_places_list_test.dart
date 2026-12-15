import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/main.dart';
import 'package:mungcation/features/walking_page.dart';
import 'package:mungcation/features/places_page.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/pet_admission.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/map_service.dart';
import 'package:mungcation/services/walk_session.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation;

class ListMaps implements MapService {
  final queries = <String>[];
  List<PlaceInfo> results = [];
  bool fail = false;
  @override
  Future<List<PlaceInfo>> search(String query, GeoSample? center) async {
    queries.add(query);
    if (fail) throw StateError('test-only network error');
    return results;
  }

  @override
  Future<List<WalkingRoute>> directions(GeoSample start, PlaceInfo end) async =>
      [];
  @override
  Future<void> openPlace(PlaceInfo place) async {}
}

PlaceInfo fixture(String id, double offset, {bool verified = true}) =>
    PlaceInfo(
      id: id,
      name: '매장 $id',
      address: '테스트 주소',
      category: 'cafe',
      location: GeoSample(37.5 + offset, 127, 5, DateTime.now()),
      fetchedAt: DateTime.now(),
      admission: verified
          ? PetAdmission(
              status: PetAdmissionStatus.conditional,
              sourceName: '테스트 공개 자료',
              sourceUrl: 'https://example.org/policy',
              referenceDate: DateTime(2026, 11, 20),
              transportRule: '이동장 필요',
            )
          : null,
    );

void main() {
  testWidgets(
    'home opens the list and map button transfers those results without routing',
    (tester) async {
      tester.view.physicalSize = const Size(390, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
      final maps = ListMaps()..results = [fixture('지도전달', .001)];
      await tester.pumpWidget(
        MungcationApp(
          repository: MemoryRepository(
            AppData(pet: const PetProfile(name: 'QA')),
          ),
          maps: maps,
          locationSource: source,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        maps.queries,
        isEmpty,
        reason: 'No location/search side effects on home',
      );
      await tester.ensureVisible(find.text('주변 동반 매장'));
      await tester.tap(find.text('주변 동반 매장'));
      await tester.pumpAndSettle();
      expect(find.text('내 주변 동반 매장'), findsOneWidget);
      await tester.tap(find.text('지도 보기'));
      await tester.pumpAndSettle();
      final state = tester.state<WalkingPageState>(find.byType(WalkingPage));
      expect(state.places.map((p) => p.id), contains('지도전달'));
      expect(state.routes, isEmpty);
      expect(maps.queries.length, 1);
      await tester.pumpWidget(const SizedBox());
      await source.events.close();
    },
  );
  Future<void> mount(
    WidgetTester tester,
    AppController app,
    WalkSession session,
    ListMaps maps, {
    bool visible = true,
    ValueChanged<List<PlaceInfo>>? onMap,
  }) async {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlacesSearchPage(
            maps: maps,
            controller: app,
            session: session,
            visible: visible,
            onMap: onMap,
            onDestination: (_) {},
            onBack: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'hidden page waits until entry and keeps fresh results on return',
    (tester) async {
      final app = AppController(MemoryRepository());
      await app.load();
      final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
      final session = WalkSession(app, source: source);
      final maps = ListMaps();
      await mount(tester, app, session, maps, visible: false);
      expect(maps.queries, isEmpty);
      expect(session.current, isNull);
      await mount(tester, app, session, maps);
      expect(maps.queries, ['반려동물 동반']);
      await mount(tester, app, session, maps, visible: false);
      await mount(tester, app, session, maps);
      expect(maps.queries.length, 1, reason: 'Keep a fresh list on return');
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      app.dispose();
      await source.events.close();
    },
  );

  testWidgets(
    'denied fresh location does not search stale coordinates and region search still works',
    (tester) async {
      final app = AppController(MemoryRepository());
      await app.load();
      final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()))
        ..denied = true;
      final session = WalkSession(app, source: source)
        ..current = GeoSample(
          37.5,
          127,
          5,
          DateTime.now().subtract(const Duration(hours: 1)),
        );
      final maps = ListMaps()..results = [fixture('지역결과', .001)];
      await mount(tester, app, session, maps);
      expect(maps.queries, isEmpty);
      expect(find.textContaining('위치 권한'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '삼척');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(maps.queries, ['삼척 반려동물 동반']);
      expect(find.text('매장 지역결과'), findsOneWidget);
      expect(find.textContaining('직선거리'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      app.dispose();
      await source.events.close();
    },
  );

  testWidgets(
    'network failure retries separately from empty evidence results',
    (tester) async {
      final app = AppController(MemoryRepository());
      await app.load();
      final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
      final session = WalkSession(app, source: source);
      final maps = ListMaps()..fail = true;
      await mount(tester, app, session, maps);
      expect(find.textContaining('장소 검색을 완료하지 못했어요'), findsOneWidget);
      expect(find.textContaining('해당 조건의 공개 자료'), findsNothing);
      maps.fail = false;
      await tester.tap(find.text('다시 시도'));
      await tester.pumpAndSettle();
      expect(find.textContaining('해당 조건의 공개 자료'), findsOneWidget);
      expect(find.textContaining('장소 검색을 완료하지 못했어요'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      app.dispose();
      await source.events.close();
    },
  );

  testWidgets('radius and map action share the filtered nearest-first list', (
    tester,
  ) async {
    final app = AppController(MemoryRepository());
    await app.load();
    final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
    final session = WalkSession(app, source: source);
    final maps = ListMaps()
      ..results = [fixture('먼곳', .02), fixture('가까운곳', .001)];
    List<PlaceInfo>? selected;
    await mount(tester, app, session, maps, onMap: (p) => selected = p);
    await tester.tap(find.text('지도 보기'));
    expect(selected!.map((p) => p.id), ['가까운곳', '먼곳']);
    await tester.tap(find.text('1 km'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('지도 보기'));
    expect(selected!.single.id, '가까운곳');
    expect(
      maps.queries.length,
      1,
      reason: 'Radius filtering does not repeat remote requests',
    );
    expect(find.textContaining('이동장 필요'), findsOneWidget);
    expect(find.textContaining('자료 기준일 2026'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    session.dispose();
    app.dispose();
    await source.events.close();
  });

  testWidgets(
    'more results preserve the query and cards open details before routing',
    (tester) async {
      final app = AppController(MemoryRepository());
      await app.load();
      final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
      final session = WalkSession(app, source: source);
      final maps = ListMaps()
        ..results = List.generate(25, (i) => fixture('번호$i', i * .0001));
      await mount(tester, app, session, maps);
      await tester.scrollUntilVisible(
        find.text('매장 더 보기'),
        600,
        maxScrolls: 30,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('매장 더 보기'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('매장 번호24'),
        600,
        maxScrolls: 30,
        scrollable: find.byType(Scrollable).first,
      );
      expect(maps.queries.length, 1);
      await tester.tap(find.text('매장 번호24'));
      await tester.pumpAndSettle();
      expect(find.text('여기까지 도보 경로'), findsOneWidget);
      expect(find.byType(BottomSheet), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      app.dispose();
      await source.events.close();
    },
  );

  testWidgets(
    'category labels stay reachable on a narrow phone with large text',
    (tester) async {
      final app = AppController(MemoryRepository());
      await app.load();
      final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
      final session = WalkSession(app, source: source);
      final maps = ListMaps();
      tester.view.physicalSize = const Size(280, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: PlacesSearchPage(
              maps: maps,
              controller: app,
              session: session,
              onDestination: (_) {},
              onBack: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final lastCategory = find.widgetWithText(ChoiceChip, '동물병원');
      await tester.scrollUntilVisible(
        lastCategory,
        200,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 30,
      );
      await tester.ensureVisible(lastCategory);
      await tester.pumpAndSettle();
      expect(find.text('동물병원').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      app.dispose();
      await source.events.close();
    },
  );

  testWidgets('opening places automatically lists verified nearby businesses', (
    tester,
  ) async {
    final app = AppController(MemoryRepository(AppData()));
    await app.load();
    final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
    final session = WalkSession(app, source: source);
    final maps = ListMaps()
      ..results = [
        fixture('먼곳', .02),
        fixture('가까운곳', .001),
        fixture('미확인', .002, verified: false),
      ];
    await mount(tester, app, session, maps);
    expect(maps.queries, ['반려동물 동반']);
    expect(find.text('매장 가까운곳'), findsOneWidget);
    expect(find.text('매장 미확인'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    session.dispose();
    app.dispose();
    await source.events.close();
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/main.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/widgets/home_dashboard.dart';
import 'package:mungcation/widgets/map_explorer_layout.dart';
import 'package:mungcation/widgets/pet_room.dart';
import 'package:mungcation/features/shop_page.dart';
import 'package:mungcation/features/walk_history_page.dart';
import 'package:mungcation/services/app_controller.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation, makeDraft;
import 'walking_reroute_test.dart' show CapturingMaps;

void viewport(
  WidgetTester tester,
  Size size,
  double scale, {
  double keyboard = 0,
}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = const FakeViewPadding(top: 44, bottom: 24);
  tester.view.viewPadding = const FakeViewPadding(top: 44, bottom: 24);
  tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPadding);
  addTearDown(tester.view.resetViewPadding);
  addTearDown(tester.view.resetViewInsets);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

void main() {
  testWidgets('weekly distance chart fits large type on a small phone', (
    tester,
  ) async {
    viewport(tester, const Size(320, 568), 2.5);
    final app = AppController(MemoryRepository());
    await app.load();
    addTearDown(app.dispose);
    final now = DateTime.now();
    await app.finishWalk(
      makeDraft('chart', now),
      now.add(const Duration(minutes: 2)),
    );
    await tester.pumpWidget(
      MaterialApp(home: WalkHistoryPage(controller: app)),
    );
    await tester.scrollUntilVisible(
      find.text('최근 7일 산책 거리'),
      160,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
  testWidgets('walk statistics use the shared reading width on wide screens', (
    tester,
  ) async {
    viewport(tester, const Size(1280, 800), 1);
    final app = AppController(MemoryRepository());
    await app.load();
    addTearDown(app.dispose);
    await tester.pumpWidget(
      MaterialApp(home: WalkHistoryPage(controller: app)),
    );
    final list = tester.getRect(find.byType(ListView));
    expect(list.width, lessThanOrEqualTo(720));
    expect(list.center.dx, 640);
  });
  testWidgets(
    'expanded map sheet survives a compact viewport and remains operable',
    (tester) async {
      viewport(tester, const Size(390, 844), 1);
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: MapExplorerLayout(
              map: ColoredBox(color: Colors.green),
              search: TextField(),
              filters: Text('필터'),
              children: [Text('산책 정보')],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('산책 정보 펼치기'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DraggableScrollableSheet>(
              find.byType(DraggableScrollableSheet),
            )
            .controller!
            .size,
        closeTo(.9, .01),
      );
      tester.view.physicalSize = const Size(844, 300);
      await tester.pumpAndSettle();
      expect(find.byType(DraggableScrollableSheet), findsNothing);
      tester.view.physicalSize = const Size(390, 844);
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DraggableScrollableSheet>(
              find.byType(DraggableScrollableSheet),
            )
            .controller!
            .size,
        closeTo(.9, .01),
      );
      await tester.tap(find.byTooltip('산책 정보 접기'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<DraggableScrollableSheet>(
              find.byType(DraggableScrollableSheet),
            )
            .controller!
            .size,
        closeTo(.38, .01),
      );
      expect(tester.takeException(), isNull);
    },
  );
  for (final scenario in [
    (size: const Size(280, 653), scale: 2.0),
    (size: const Size(320, 568), scale: 2.0),
    (size: const Size(360, 800), scale: 1.3),
    (size: const Size(412, 915), scale: 2.0),
    (size: const Size(568, 320), scale: 2.0),
    (size: const Size(915, 412), scale: 1.3),
    (size: const Size(600, 960), scale: 2.0),
    (size: const Size(840, 920), scale: 1.3),
  ]) {
    testWidgets(
      'phone ${scenario.size} text ${scenario.scale} keeps all main tabs usable',
      (tester) async {
        viewport(tester, scenario.size, scenario.scale);
        final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()))
          ..denied = true;
        await tester.pumpWidget(
          MungcationApp(
            repository: MemoryRepository(
              AppData(
                pet: const PetProfile(
                  name: '아주 긴 이름을 가진 우리 강아지',
                  breed: '이름이 긴 견종 정보',
                  age: 7,
                ),
                coins: 999999,
              ),
            ),
            locationSource: source,
            maps: CapturingMaps(),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.takeException(),
          isNull,
          reason: 'home must fit ${scenario.size} at ${scenario.scale}',
        );
        for (final tab in ['아이템 상점', '마이', '지도', '홈']) {
          await tester.tap(find.text(tab).last);
          await tester.pumpAndSettle();
          expect(
            tester.takeException(),
            isNull,
            reason: '$tab must fit ${scenario.size} at ${scenario.scale}',
          );
          if (tab == '아이템 상점') {
            await tester.scrollUntilVisible(
              find.byType(PetRoom),
              100,
              scrollable: find
                  .descendant(
                    of: find.byType(ShopPage),
                    matching: find.byType(Scrollable),
                  )
                  .first,
            );
            await tester.pumpAndSettle();
            expect(
              tester.getSize(find.byType(PetRoom).last).width,
              lessThanOrEqualTo(720),
              reason: 'Unfolded phones must retain a readable content width.',
            );
          }
        }
        await tester.pumpWidget(const SizedBox.shrink());
        await source.events.close();
      },
    );
  }
  testWidgets(
    'keyboard leaves space for editing instead of a fixed bottom bar',
    (tester) async {
      viewport(tester, const Size(360, 800), 2, keyboard: 300);
      final source = FakeLocation(GeoSample(37, 127, 5, DateTime.now()))
        ..denied = true;
      await tester.pumpWidget(
        MungcationApp(
          repository: MemoryRepository(
            AppData(pet: const PetProfile(name: '몽이')),
          ),
          locationSource: source,
          maps: CapturingMaps(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await source.events.close();
    },
  );
  testWidgets(
    'short landscape with keyboard keeps map search and details reachable',
    (tester) async {
      viewport(tester, const Size(800, 360), 2, keyboard: 260);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MapExplorerLayout(
              map: const ColoredBox(color: Colors.green),
              search: const TextField(
                decoration: InputDecoration(labelText: '장소 검색'),
              ),
              filters: const Wrap(
                children: [
                  Chip(label: Text('동반 가능 공원')),
                  Chip(label: Text('카페')),
                ],
              ),
              children: [
                const Text('산책 정보'),
                TextButton(onPressed: () {}, child: const Text('산책 시작')),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        find.byType(DraggableScrollableSheet),
        findsNothing,
        reason: 'A short keyboard viewport needs a scrollable compact layout.',
      );
      await tester.scrollUntilVisible(
        find.text('산책 시작'),
        100,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('walk-details-list')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.pumpAndSettle();
      expect(find.text('산책 시작').hitTestable(), findsOneWidget);
    },
  );
  testWidgets('home action labels remain reachable at large text', (
    tester,
  ) async {
    viewport(tester, const Size(280, 653), 2);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HomeDashboard(
            room: const SizedBox(height: 150),
            distance: '123.45 km',
            duration: '123시간 45분',
            walkInProgress: false,
            onNotifications: () {},
            onWalk: () {},
            onPlaces: () {},
            onDecorate: () {},
            onHistory: () {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('주변 동반 매장'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    final firstCard = find
        .ancestor(of: find.text('주변 동반 매장'), matching: find.byType(InkWell))
        .first;
    final lastCard = find
        .ancestor(of: find.text('내 방 꾸미기'), matching: find.byType(InkWell))
        .first;
    expect(
      tester.getRect(firstCard).left,
      tester.getRect(lastCard).left,
      reason:
          'Large text must stack cards instead of squeezing three narrow columns.',
    );
    await tester.ensureVisible(find.text('내 방 꾸미기'));
    await tester.pumpAndSettle();
    expect(find.text('내 방 꾸미기').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/core/ui.dart';
import 'package:mungcation/main.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/features/walk_history_page.dart';
import 'package:mungcation/features/exploration_page.dart';
import 'package:mungcation/features/shop_page.dart';
import 'package:mungcation/services/app_controller.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation;
import 'walking_reroute_test.dart' show CapturingMaps;

double contrast(Color a, Color b) =>
    (math.max(a.computeLuminance(), b.computeLuminance()) + .05) /
    (math.min(a.computeLuminance(), b.computeLuminance()) + .05);

void main() {
  test(
    'secondary copy and interactive outlines meet contrast requirements',
    () {
      final theme = mungcationTheme();
      for (final surface in [paper, canvas, beige, mist]) {
        expect(contrast(mutedInk, surface), greaterThanOrEqualTo(4.5));
      }
      expect(
        contrast(
          theme.inputDecorationTheme.enabledBorder!.borderSide.color,
          paper,
        ),
        greaterThanOrEqualTo(3),
      );
    },
  );

  for (final scenario in [
    (size: const Size(390, 844), scale: 1.0),
    (size: const Size(280, 653), scale: 2.0),
  ]) {
    testWidgets(
      'growth and history remain reachable at ${scenario.size} / ${scenario.scale}',
      (tester) async {
        tester.view.physicalSize = scenario.size;
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scenario.scale;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
        await tester.pumpWidget(
          MungcationApp(
            repository: MemoryRepository(
              AppData(pet: const PetProfile(name: '보리'), coins: 321, xp: 145),
            ),
            maps: CapturingMaps(),
            locationSource: source,
          ),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Lv.2 · 보리'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('321 P'), findsOneWidget);
        expect(find.text('45 / 100 XP'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('더보기').hitTestable(),
          150,
          scrollable: find
              .descendant(
                of: find.byType(HomePage),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('더보기'));
        await tester.pumpAndSettle();
        expect(find.byType(WalkHistoryPage), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await source.events.close();
      },
    );
  }

  testWidgets('an empty room links directly to the existing shop', (
    tester,
  ) async {
    final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
    await tester.pumpWidget(
      MungcationApp(
        repository: MemoryRepository(
          AppData(pet: const PetProfile(name: '보리')),
        ),
        maps: CapturingMaps(),
        locationSource: source,
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('내 방 꾸미기'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('내 방 꾸미기'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('소품 상점 보기'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('소품 상점 보기'));
    await tester.pumpAndSettle();
    expect(find.byType(ShopPage).hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await source.events.close();
  });

  testWidgets(
    'exploration conditions are available without burying the badges',
    (tester) async {
      final app = AppController(
        MemoryRepository(AppData(pet: const PetProfile(name: '보리'))),
      );
      await app.load();
      await tester.pumpWidget(
        MaterialApp(
          theme: mungcationTheme(),
          home: ExplorationPage(controller: app),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('GPS 오차'), findsNothing);
      await tester.tap(find.text('배지 획득 조건'));
      await tester.pumpAndSettle();
      expect(find.textContaining('GPS 오차'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
  );

  testWidgets('registration action is visible before scrolling the long form', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
    await tester.pumpWidget(
      MungcationApp(
        repository: MemoryRepository(),
        maps: CapturingMaps(),
        locationSource: source,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('기본 캐릭터로 시작하기').hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await source.events.close();
  });

  testWidgets(
    'registration scrolls to the invalid name even from the bottom of the form',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
      await tester.pumpWidget(
        MungcationApp(
          repository: MemoryRepository(),
          maps: CapturingMaps(),
          locationSource: source,
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('강아지 캐릭터'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('기본 캐릭터로 시작하기'));
      await tester.pumpAndSettle();
      expect(find.text('이름을 입력해 주세요.').hitTestable(), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await source.events.close();
    },
  );
}

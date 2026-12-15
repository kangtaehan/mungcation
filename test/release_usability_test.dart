import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/main.dart';
import 'package:mungcation/features/shop_page.dart';
import 'package:mungcation/features/walking_page.dart';
import 'package:mungcation/features/history_page.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation;
import 'nearby_places_list_test.dart' show ListMaps;

void main() {
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(390, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }

  testWidgets('home starts GPS after consent and opens the active walk', (
    tester,
  ) async {
    phone(tester);
    final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
    await tester.pumpWidget(
      MungcationApp(
        repository: MemoryRepository(
          AppData(pet: const PetProfile(name: '보리')),
        ),
        maps: ListMaps(),
        locationSource: source,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('산책 시작하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<WalkingPage>(find.byType(WalkingPage, skipOffstage: false))
          .session
          .hasWalk,
      isFalse,
    );
    await tester.tap(find.text('산책 시작하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('동의하고 시작'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<WalkingPage>(find.byType(WalkingPage)).session.isRecording,
      isTrue,
    );
    await tester.pumpWidget(const SizedBox());
    await source.events.close();
  });

  testWidgets('today memory opens the photographed walk from home', (
    tester,
  ) async {
    phone(tester);
    final now = DateTime.now();
    final record = WalkRecord(
      id: 'memory',
      startedAt: now,
      endedAt: now,
      petName: '보리',
      photo: 'sample.jpg',
      seconds: 120,
      points: 0,
      xp: 0,
      samples: [],
      visits: [],
    );
    final source = FakeLocation(GeoSample(37.5, 127, 5, now));
    await tester.pumpWidget(
      MungcationApp(
        repository: MemoryRepository(
          AppData(
            pet: const PetProfile(name: '보리'),
            realWalks: [record],
          ),
        ),
        maps: ListMaps(),
        locationSource: source,
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('보리와의 산책 사진'));
    await tester.tap(find.text('보리와의 산책 사진'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<WalkResultPage>(find.byType(WalkResultPage)).record.id,
      record.id,
    );
    await tester.pumpWidget(const SizedBox());
    await source.events.close();
  });

  testWidgets('system back returns secondary tabs and nearby list to home', (
    tester,
  ) async {
    phone(tester);
    final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
    await tester.pumpWidget(
      MungcationApp(
        repository: MemoryRepository(
          AppData(pet: const PetProfile(name: '보리')),
        ),
        maps: ListMaps(),
        locationSource: source,
      ),
    );
    await tester.pumpAndSettle();
    for (final index in [2, 3]) {
      tester
          .widget<NavigationBar>(find.byType(NavigationBar))
          .onDestinationSelected!(index);
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        index,
      );
      if (index == 3) {
        final navigator = Navigator.of(
          tester.element(find.byType(NavigationBar)),
        );
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('별도 상세 화면')),
          ),
        );
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<NavigationBar>(find.byType(NavigationBar))
              .selectedIndex,
          3,
        );
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
        0,
      );
    }
    await tester.scrollUntilVisible(
      find.text('주변 동반 매장'),
      200,
      scrollable: find
          .descendant(
            of: find.byType(HomePage),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('주변 동반 매장'));
    await tester.pumpAndSettle();
    expect(find.text('내 주변 동반 매장'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('내 주변 동반 매장').hitTestable(), findsNothing);
    expect(find.byType(HomePage).hitTestable(), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await source.events.close();
  });

  testWidgets(
    'shop explains missing points while owned equipment stays usable at zero balance',
    (tester) async {
      phone(tester);
      final app = AppController(
        MemoryRepository(
          AppData(
            pet: const PetProfile(name: '보리'),
            coins: 0,
            owned: {'cap'},
            equipment: {'cap'},
          ),
        ),
      );
      await app.load();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListenableBuilder(
              listenable: app,
              builder: (_, child) => ShopPage(controller: app),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('포인트 부족').first);
      await tester.pumpAndSettle();
      final unavailable = find.widgetWithText(FilledButton, '포인트 부족');
      expect(unavailable, findsWidgets);
      for (final button in tester.widgetList<FilledButton>(unavailable)) {
        expect(button.onPressed, isNull);
      }
      await tester.ensureVisible(find.text('해제').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('해제').first);
      await tester.pumpAndSettle();
      expect(app.data.equipment, isNot(contains('cap')));
      expect(app.data.coins, 0);
      await tester.tap(find.text('장착').first);
      await tester.pumpAndSettle();
      expect(app.data.equipment, contains('cap'));
      expect(app.data.coins, 0);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/widgets/motion_tab_stack.dart';
import 'package:mungcation/core/ui.dart';
import 'package:mungcation/widgets/pet_room.dart';
import 'package:mungcation/main.dart';
import 'package:mungcation/features/shop_page.dart';
import 'package:mungcation/features/profile_page.dart';
import 'package:mungcation/features/places_page.dart';
import 'package:mungcation/features/walking_page.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/walk_data.dart';
import 'controller_test.dart' show MemoryRepository;
import 'nearby_places_list_test.dart' show ListMaps;
import 'walk_test.dart' show FakeLocation;

void main() {
  testWidgets('modal timing follows the current motion preference', (
    tester,
  ) async {
    for (final reduced in [false, true]) {
      late AnimationStyle style;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: Builder(
            builder: (context) {
              style = modalMotion(context);
              return const SizedBox();
            },
          ),
        ),
      );
      expect(style.duration, Duration(milliseconds: reduced ? 0 : 240));
      expect(style.reverseDuration, Duration(milliseconds: reduced ? 0 : 180));
    }
  });
  testWidgets(
    'app startup omits unused screens but keeps the map state ready',
    (tester) async {
      final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
      final maps = ListMaps();
      await tester.pumpWidget(
        MungcationApp(
          repository: MemoryRepository(
            AppData(pet: const PetProfile(name: '보리')),
          ),
          maps: maps,
          locationSource: source,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ShopPage, skipOffstage: false), findsNothing);
      expect(find.byType(ProfilePage, skipOffstage: false), findsNothing);
      expect(find.byType(PlacesSearchPage, skipOffstage: false), findsNothing);
      expect(find.byType(WalkingPage, skipOffstage: false), findsOneWidget);
      expect(maps.queries, isEmpty);
      tester
          .widget<NavigationBar>(find.byType(NavigationBar))
          .onDestinationSelected!(2);
      await tester.pumpAndSettle();
      expect(find.byType(ShopPage), findsOneWidget);
      tester
          .widget<NavigationBar>(find.byType(NavigationBar))
          .onDestinationSelected!(0);
      await tester.pumpAndSettle();
      expect(find.byType(ShopPage, skipOffstage: false), findsOneWidget);
      expect(find.byType(ShopPage).hitTestable(), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await source.events.close();
    },
  );
  testWidgets(
    'tabs build on first visit, retain state and fade without rebuilding every frame',
    (tester) async {
      var selected = 0;
      late StateSetter change;
      final builds = [0, 0, 0];
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return Scaffold(
                body: MotionTabStack(
                  index: selected,
                  builders: [
                    for (var i = 0; i < 3; i++)
                      (context) {
                        builds[i]++;
                        return ListView(
                          children: [
                            Text('화면 $i'),
                            if (i == 1) const TextField(),
                          ],
                        );
                      },
                  ],
                ),
              );
            },
          ),
        ),
      );
      expect(builds, [1, 0, 0]);
      final entry = tester
          .widget<FadeTransition>(find.byType(FadeTransition).last)
          .opacity
          .value;
      expect(entry, greaterThan(.8));
      expect(entry, lessThan(1));
      change(() => selected = 1);
      await tester.pump();
      final fade = tester.widget<FadeTransition>(
        find.byType(FadeTransition).last,
      );
      expect(fade.opacity.value, lessThan(1));
      final count = builds[1];
      await tester.pump(const Duration(milliseconds: 80));
      expect(builds[1], count);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '입력 유지');
      FocusManager.instance.primaryFocus?.unfocus();
      change(() => selected = 0);
      await tester.pumpAndSettle();
      expect(find.byType(TextField).hitTestable(), findsNothing);
      change(() => selected = 1);
      await tester.pumpAndSettle();
      expect(find.text('입력 유지'), findsOneWidget);
      expect(builds[2], 0);
    },
  );

  testWidgets(
    'motion preference and platform-map tab avoid transitions and background tickers',
    (tester) async {
      var selected = 0;
      var reduced = false;
      late StateSetter change;
      await tester.pumpWidget(
        MaterialApp(
          home: StatefulBuilder(
            builder: (context, setState) {
              change = setState;
              return MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(disableAnimations: reduced),
                child: MotionTabStack(
                  index: selected,
                  eagerIndices: const {1},
                  stationaryIndices: const {1},
                  builders: [for (var i = 0; i < 3; i++) (_) => Text('탭 $i')],
                ),
              );
            },
          ),
        ),
      );
      expect(find.text('탭 1', skipOffstage: false), findsOneWidget);
      expect(
        TickerMode.valuesOf(
          tester.element(find.text('탭 1', skipOffstage: false)),
        ).enabled,
        false,
      );
      change(() => selected = 1);
      await tester.pump();
      final veil = tester.widget<FadeTransition>(
        find.byKey(const ValueKey('map-entry-veil')),
      );
      expect(veil.opacity.value, greaterThan(0));
      await tester.pumpAndSettle();
      expect(veil.opacity.value, 0);
      expect(
        tester
            .widget<FadeTransition>(
              find
                  .ancestor(
                    of: find.text('탭 1'),
                    matching: find.byType(FadeTransition),
                  )
                  .first,
            )
            .opacity
            .value,
        1,
      );
      change(() {
        reduced = true;
        selected = 2;
      });
      await tester.pump();
      expect(
        tester
            .widget<FadeTransition>(find.byType(FadeTransition).last)
            .opacity
            .value,
        1,
      );
      expect(tester.binding.transientCallbackCount, 0);
    },
  );

  testWidgets('pet reaction respects reduced motion and stops after one tap', (
    tester,
  ) async {
    var reduced = true;
    late StateSetter change;
    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) {
            change = setState;
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
              child: const Center(
                child: SizedBox(
                  width: 320,
                  child: PetRoom(equipped: 'none', name: '보리'),
                ),
              ),
            );
          },
        ),
      ),
    );
    await tester.tap(find.byType(PetRoom));
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
    change(() => reduced = false);
    await tester.pump();
    await tester.tap(find.byType(PetRoom));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.binding.transientCallbackCount, greaterThan(0));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.binding.transientCallbackCount, 0);
    expect(tester.takeException(), isNull);
  });
}

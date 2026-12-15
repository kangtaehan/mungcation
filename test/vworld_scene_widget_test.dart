import 'dart:convert';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'package:mungcation/services/vworld_scene_driver.dart';
import 'package:mungcation/widgets/vworld_scene_map.dart';
import 'place_name_display_test.dart' show longNamedPark;

class FakeSceneDriver implements VWorldSceneDriver {
  final loaded = Completer<void>();
  late void Function(String) receive;
  final updates = <Map<String, dynamic>>[];
  final commands = <String>[];
  int loads = 0;
  @override
  Future<void> load(
    String html,
    void Function(String) message,
    VoidCallback failed,
  ) async {
    loads++;
    receive = message;
    if (!loaded.isCompleted) loaded.complete();
  }

  @override
  Widget view() => const ColoredBox(color: Colors.white);
  @override
  Future<void> update(Map<String, dynamic> state) async {
    updates.add(state);
  }

  @override
  Future<void> command(String name) async {
    commands.add(name);
  }

  @override
  Future<void> dispose() async {}
}

void main() {
  testWidgets('garden 2D and 3D button labels follow the chosen view', (
    tester,
  ) async {
    final driver = FakeSceneDriver();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VWorldSceneMap(
            endpoints: const AndroidMapEndpoints(),
            garden: true,
            current: null,
            samples: [],
            route: [],
            places: [],
            onFlat: () {},
            driverFactory: () => driver,
            documentLoader: (_) async => '',
          ),
        ),
      ),
    );
    await tester.runAsync(() => driver.loaded.future);
    driver.receive('{"type":"ready"}');
    await tester.pumpAndSettle();
    expect(find.byTooltip('3D 지도 보기'), findsOneWidget);
    await tester.tap(find.byTooltip('3D 지도 보기'));
    expect(driver.commands, contains('toggleFlat'));
    driver.receive('{"type":"view","flat":false}');
    await tester.pumpAndSettle();
    expect(find.byTooltip('평면 지도 보기'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
  testWidgets(
    'same scene persists from browsing to animated dog navigation and idles without bridge calls',
    (tester) async {
      final driver = FakeSceneDriver();
      final park = longNamedPark();
      final endpoints = const AndroidMapEndpoints().withVWorld(
        'test-key-12345',
      );
      Future<void> mount(bool navigation) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VWorldSceneMap(
                endpoints: endpoints,
                current: park.location,
                samples: [],
                route: [park.location],
                places: [park],
                navigationActive: navigation,
                onFlat: () {},
                driverFactory: () => driver,
                documentLoader: (_) async => '<html>SDK driver fixture</html>',
              ),
            ),
          ),
        );
        await tester.runAsync(() => driver.loaded.future);
        await tester.pumpAndSettle();
      }

      await mount(false);
      driver.receive('{"type":"ready"}');
      await tester.pumpAndSettle();
      final baseline = driver.updates.length;
      await mount(false);
      expect(driver.updates.length, baseline);
      await tester.dragFrom(const Offset(400, 300), const Offset(40, 0));
      await tester.pumpAndSettle();
      expect(driver.commands, contains('stopFollowing'));
      await mount(true);
      expect(driver.loads, 1);
      expect(driver.updates.last['navigation'], true);
      expect(find.text('지도 둘러보기'), findsOneWidget);
      final sequence = driver.updates.last['sequence'];
      driver.receive(
        jsonEncode({
          'type': 'projection',
          'sequence': sequence,
          'dog': [200, 250],
          'places': [
            [300, 250],
          ],
        }),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('scene-dog')), findsOneWidget);
      expect(find.textContaining(park.displayName), findsOneWidget);
      // A projection from the old search cannot replace pins for the new state.
      driver.receive(
        jsonEncode({
          'type': 'projection',
          'sequence': sequence - 1,
          'dog': null,
          'places': [null],
        }),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('scene-dog')), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'SDK failure offers only VWorld retry and manual VWorld flat presentation',
    (tester) async {
      final driver = FakeSceneDriver();
      var flat = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 220,
              height: 130,
              child: VWorldSceneMap(
                endpoints: const AndroidMapEndpoints().withVWorld(
                  'test-key-12345',
                ),
                current: null,
                samples: [],
                route: [],
                places: [],
                onFlat: () => flat++,
                driverFactory: () => driver,
                documentLoader: (_) async => '<html>SDK driver fixture</html>',
              ),
            ),
          ),
        ),
      );
      await tester.runAsync(() => driver.loaded.future);
      await tester.pumpAndSettle();
      driver.receive('{"type":"error"}');
      await tester.pumpAndSettle();
      expect(find.text('브이월드 3D 재시도'), findsOneWidget);
      expect(find.text('브이월드 평면 보기'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.text('브이월드 평면 보기'));
      await tester.pumpAndSettle();
      expect(find.text('브이월드 평면 보기').hitTestable(), findsOneWidget);
      await tester.tap(find.text('브이월드 평면 보기'));
      expect(flat, 1);
      await tester.pumpWidget(const SizedBox());
    },
  );
}

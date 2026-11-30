import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/features/walking_page.dart';
import 'package:mungcation/features/history_page.dart';
import 'package:mungcation/features/place_details.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/walk_session.dart';
import 'package:mungcation/widgets/walk_map.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation;
import 'walking_reroute_test.dart' show CapturingMaps;
import 'walk_memory_test.dart' show memoryRecord;
import 'walk_memory_widgets_test.dart' show MemoryCamera;

void main() {
  testWidgets(
    'memory result remains scrollable on a small phone with large text',
    (tester) async {
      tester.view.physicalSize = const Size(280, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final record = memoryRecord();
      final app = AppController(
        MemoryRepository(AppData(realWalks: [record])),
        media: MemoryCamera(),
      );
      await app.load();
      await tester.pumpWidget(
        MaterialApp(
          home: WalkResultPage(record: record, controller: app),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(record.memoryCaption), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('추억 사진 찍기'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
  );
  testWidgets(
    'private photo pins open dated memories and disappear after record deletion',
    (tester) async {
      final record = memoryRecord(photo: 'memory.jpg');
      final app = AppController(
        MemoryRepository(AppData(realWalks: [record])),
        media: MemoryCamera(),
      );
      await app.load();
      final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
      final session = WalkSession(app, source: source)..current = source.fix;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListenableBuilder(
              listenable: app,
              builder: (_, _) => WalkingPage(
                controller: app,
                session: session,
                maps: CapturingMaps(),
                visible: false,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      var map = tester.widget<WalkMap>(find.byType(WalkMap));
      expect(map.places.single.category, 'memory');
      expect(map.placeLabels[map.places.single.id], record.memoryCaption);
      map.onPlace!(map.places.single.id);
      await tester.pumpAndSettle();
      expect(find.byType(WalkResultPage), findsOneWidget);
      expect(find.text(record.memoryCaption), findsOneWidget);
      Navigator.of(tester.element(find.byType(WalkResultPage))).pop();
      await tester.pumpAndSettle();
      await app.deleteWalk(record.id);
      await tester.pumpAndSettle();
      map = tester.widget<WalkMap>(find.byType(WalkMap));
      expect(map.places, isEmpty);
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      app.dispose();
      await source.events.close();
    },
  );
  testWidgets(
    'public place details show matching visit memories, not unrelated walks',
    (tester) async {
      final record = memoryRecord(photo: 'memory.jpg');
      final app = AppController(MemoryRepository(AppData(realWalks: [record])));
      await app.load();
      final place = PlaceInfo(
        id: 'park',
        name: '우리 공원',
        address: '',
        category: 'park',
        location: record.samples.last,
        fetchedAt: record.endedAt,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PlaceDetails(
                place: place,
                maps: CapturingMaps(),
                controller: app,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(record.memoryCaption), findsOneWidget);
      await tester.tap(find.text(record.memoryCaption));
      await tester.pumpAndSettle();
      expect(find.byType(WalkResultPage), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
  );
}

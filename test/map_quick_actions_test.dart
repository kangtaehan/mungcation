import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/features/walking_page.dart';
import 'package:mungcation/features/walk_history_page.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/walk_session.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation;
import 'walking_reroute_test.dart' show CapturingMaps;

class PendingNearbyMaps extends CapturingMaps {
  final pending = Completer<List<PlaceInfo>>();
  int searches = 0;
  @override
  Future<List<PlaceInfo>> search(String query, GeoSample? center) {
    searches++;
    return pending.future;
  }
}

void main() {
  Future<({WalkSession session, FakeLocation source, PendingNearbyMaps maps})>
  mount(WidgetTester tester) async {
    tester.view.physicalSize = const Size(840, 920);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final app = AppController(MemoryRepository());
    await app.load();
    final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
    final session = WalkSession(app, source: source)..current = source.fix;
    final maps = PendingNearbyMaps();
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
    await tester.pumpAndSettle();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox());
      session.dispose();
      app.dispose();
      await source.events.close();
    });
    return (session: session, source: source, maps: maps);
  }

  testWidgets(
    'map replaces location diagnostics with working history shortcut',
    (tester) async {
      await mount(tester);
      expect(find.textContaining('마지막 위치 정확도'), findsNothing);
      final history = find.widgetWithText(ActionChip, '산책 기록');
      await tester.ensureVisible(history);
      await tester.tap(history);
      await tester.pumpAndSettle();
      expect(find.byType(WalkHistoryPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'nearby refresh has one compact indicator and prevents duplicate requests',
    (tester) async {
      final env = await mount(tester);
      final refresh = find.widgetWithText(ActionChip, '주변 다시 찾기');
      await tester.ensureVisible(refresh);
      await tester.tap(refresh);
      await tester.pump();
      expect(env.maps.searches, 1);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(
        find.byKey(const ValueKey('map-refresh-progress')),
        findsOneWidget,
      );
      expect(tester.widget<ActionChip>(refresh).onPressed, isNull);
      env.maps.pending.complete([]);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('map-refresh-progress')), findsNothing);
      expect(find.textContaining('표시할 주변 공원'), findsOneWidget);
      expect(tester.widget<ActionChip>(refresh).onPressed, isNotNull);
    },
  );

  testWidgets(
    'compact map still explains denied location and offers settings',
    (tester) async {
      final env = await mount(tester);
      env.source.denied = true;
      final refresh = find.widgetWithText(ActionChip, '주변 다시 찾기');
      await tester.ensureVisible(refresh);
      await tester.tap(refresh);
      await tester.pumpAndSettle();
      expect(env.session.error, isNotNull);
      expect(find.text(env.session.error!), findsWidgets);
      expect(find.text('기기 설정 열기'), findsOneWidget);
      expect(env.maps.searches, 0);
    },
  );
}

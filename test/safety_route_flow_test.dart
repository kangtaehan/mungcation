import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/features/walking_page.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/models/route_safety_evidence.dart';
import 'package:mungcation/models/pedestrian_route_options.dart';
import 'package:mungcation/services/map_service.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/walk_session.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation;
import 'walking_reroute_test.dart' show CapturingMaps;

class SafetyMaps extends CapturingMaps implements SafetyRouteProvider {
  int queries = 0;
  final bool missingReturn;
  final bool sameOutward;
  SafetyMaps(this.missingReturn, {this.sameOutward = false});
  @override
  Future<PedestrianRouteOptions> safetyDirections(
    GeoSample start,
    PlaceInfo end,
  ) async {
    queries++;
    if (missingReturn && end.category == 'start')
      return const PedestrianRouteOptions(notice: '귀환 보행 자료 부족');
    WalkingRoute make(bool prefer) => WalkingRoute(
      prefer ? '안전 우선 후보' : '빠른 보행 경로',
      prefer || (sameOutward && end.category != 'start') ? 500 : 300,
      prefer || (sameOutward && end.category != 'start') ? 400 : 240,
      [start, end.location],
      ['자료에 매핑된 보행 구간'],
      safetyPreferred: prefer,
      safety: RouteSafetyEvidence(
        mappedMeters: prefer ? 500 : 0,
        totalMeters: prefer || (sameOutward && end.category != 'start')
            ? 500
            : 300,
        crossingsVerified: prefer,
        accessVerified: true,
        retrievedAt: DateTime.now(),
      ),
    );
    return PedestrianRouteOptions(
      fastest: make(false),
      preferred: make(true),
      notice: 'OSM 자료 기준 · 현장 미확인',
    );
  }
}

void main() {
  for (final scenario in [
    (missing: false, same: false),
    (missing: false, same: true),
    (missing: true, same: false),
  ]) {
    final missingReturn = scenario.missing;
    testWidgets(
      'safety selection requires both legs and compares return alternatives ($scenario)',
      (tester) async {
        final app = AppController(
          MemoryRepository(AppData(pet: const PetProfile(name: '몽이'))),
        );
        await app.load();
        final start = GeoSample(37.5, 127, 5, DateTime.now());
        final source = FakeLocation(start);
        final session = WalkSession(app, source: source)..current = start;
        final maps = SafetyMaps(missingReturn, sameOutward: scenario.same);
        final key = GlobalKey<WalkingPageState>();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: WalkingPage(
                key: key,
                controller: app,
                session: session,
                maps: maps,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final target = PlaceInfo(
          id: 'target',
          name: '목적지 공원',
          address: '',
          category: 'park',
          location: GeoSample(37.502, 127, 0, DateTime.now()),
          fetchedAt: DateTime.now(),
        );
        await key.currentState!.routeTo(target, closeSheet: false);
        await tester.pumpAndSettle();
        final previous = key.currentState!.routes.first;
        await tester.tap(find.byTooltip('산책 정보 펼치기'));
        await tester.pumpAndSettle();
        final scroll = find
            .descendant(
              of: find.byKey(const ValueKey('walk-details-list')),
              matching: find.byType(Scrollable),
            )
            .first;
        await tester.scrollUntilVisible(
          find.text('인도 안전 정보 확인'),
          200,
          scrollable: scroll,
        );
        final button = find.text('안전 우선 경로 찾기');
        expect(button, findsOneWidget);
        await tester.ensureVisible(button);
        await tester.tap(button);
        await tester.pumpAndSettle();
        expect(maps.queries, 2);
        if (missingReturn) {
          expect(key.currentState!.routes.first, same(previous));
          expect(key.currentState!.plannedRoute!.safetyPreferred, false);
        } else {
          expect(key.currentState!.routes, hasLength(2));
          expect(key.currentState!.routes.first.safetyPreferred, true);
          expect(key.currentState!.plannedRoute!.safety!.complete, true);
          expect(key.currentState!.plannedRoute!.safetyPreferred, true);
          // The basemap has its own attribution. Verify the route's separate
          // source link specifically, rather than counting map credits too.
          expect(
            find.descendant(
              of: find.byType(TextButton),
              matching: find.text('© OpenStreetMap contributors'),
            ),
            findsOneWidget,
          );
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        session.dispose();
        app.dispose();
        await source.events.close();
      },
    );
  }
}

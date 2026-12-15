import 'package:flutter/material.dart';
import 'dart:io';
import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/features/exploration_page.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/exploration_catalog.dart';
import 'package:mungcation/services/walk_session.dart';
import 'package:mungcation/services/local_repository.dart';
import 'package:mungcation/services/backup_service.dart';
import 'package:mungcation/features/history_page.dart';
import 'package:mungcation/features/walking_page.dart';
import 'package:mungcation/widgets/walk_map.dart';
import 'walking_reroute_test.dart' show CapturingMaps;
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation, makeDraft;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final now = DateTime(2026, 11, 20, 12);
  test(
    'finishing during catalog startup waits and never pays an extra pilot-place reward',
    () async {
      final catalog = await ExplorationCatalog.load();
      final pending = Completer<ExplorationCatalog>();
      final app = AppController(
        MemoryRepository(),
        explorationLoader: () => pending.future,
      );
      await app.load();
      final loading = app.loadExploration();
      final ordinary = await app.finishWalk(
        makeDraft('ordinary-startup', now),
        now,
      );
      expect(
        ordinary!.points,
        20,
        reason:
            'Ordinary walks do not depend on the optional exploration catalog.',
      );
      final target = catalog.targets.first;
      var finished = false;
      final settlement = app
          .finishWalk(
            makeDraft(
              'startup-finish',
              now,
              visits: [Visit(target.place.id, target.place.name, now, 30)],
            ),
            now,
          )
          .then((r) {
            finished = true;
            return r;
          });
      await Future<void>.delayed(Duration.zero);
      expect(finished, false);
      pending.complete(catalog);
      await loading;
      await settlement;
      expect(app.data.exploration, contains(target.id));
      expect(app.data.coins, 60);
      app.dispose();
      final unavailable = AppController(MemoryRepository());
      await unavailable.load();
      await unavailable.finishWalk(
        makeDraft(
          'catalog-unavailable',
          now,
          visits: [Visit(target.place.id, target.place.name, now, 30)],
        ),
        now,
      );
      expect(unavailable.data.coins, 40);
      unavailable.dispose();
    },
  );
  testWidgets('map labels distinguish unvisited and collected pilot sites', (
    tester,
  ) async {
    final app = AppController(MemoryRepository());
    await app.load();
    await tester.runAsync(app.loadExploration);
    final target = app.explorationCatalog.targets.first;
    final p = target.place.location;
    final session = WalkSession(
      app,
      source: FakeLocation(
        GeoSample(p.latitude, p.longitude, 5, DateTime.now()),
      ),
    );
    session.current = GeoSample(p.latitude, p.longitude, 5, DateTime.now());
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
    expect(map.places.map((p) => p.id), contains(target.place.id));
    expect(map.placeLabels[target.place.id], '미방문 · 탐험 배지 대상');
    await app.finishWalk(
      makeDraft(
        'map-stamp',
        now,
        visits: [Visit(target.place.id, target.place.name, now, 0)],
      ),
      now,
    );
    await tester.pumpAndSettle();
    map = tester.widget<WalkMap>(find.byType(WalkMap));
    expect(map.placeLabels[target.place.id], '탐험 배지 획득');
    await tester.pumpWidget(const SizedBox.shrink());
    session.dispose();
    app.dispose();
  });
  test(
    'real file restart and backup retain birthday, equipment and collected badge',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'mungcation-exploration-',
      );
      final repo = LocalRepository(directory: directory);
      final app = AppController(repo);
      AppController? restarted;
      try {
        await repo.save(
          AppData(
            pet: PetProfile(name: '몽이', birthDate: DateTime(2020, 2, 29)),
            coins: 200,
          ),
        );
        await app.load();
        await app.loadExploration();
        await app.purchase('vest', '산책 조끼', 60);
        await app.buyFurniture('poster');
        final t = app.explorationCatalog.targets.first;
        await app.finishWalk(
          makeDraft(
            'file-exploration',
            now,
            visits: [Visit(t.place.id, t.place.name, now, 0)],
          ),
          now,
        );
        restarted = AppController(LocalRepository(directory: directory));
        await restarted.load();
        final bytes = await BackupService().encode(restarted.data);
        final restored = BackupService().decode(bytes).data;
        expect(restored.pet!.toJson()['birthDate'], '2020-02-29');
        expect(restored.equipment, contains('vest'));
        expect(restored.furniture, contains('poster'));
        expect(restored.exploration[t.id]!.walkId, 'file-exploration');
      } finally {
        app.dispose();
        restarted?.dispose();
        await directory.delete(recursive: true);
      }
    },
  );
  test(
    'pilot targets use actual published data in the two selected areas',
    () async {
      final catalog = await ExplorationCatalog.load();
      expect(catalog.targets.map((t) => t.region).toSet(), {'몽촌토성역 주변', '삼척시'});
      expect(
        catalog.targets.map((t) => t.place.name),
        containsAll(['올림픽공원', '삼척장미공원']),
      );
      expect(catalog.targets.every((t) => t.place.admission!.isAllowed), true);
      final denied = PlaceInfo(
        address: '',
        id: 'denied',
        name: '금지',
        category: 'park',
        location: GeoSample(37, 127, 0, now),
        fetchedAt: now,
      );
      expect(
        ExplorationCatalog([
          ExplorationTarget(id: 'no', region: '', badge: '', place: denied),
        ]).targets,
        isEmpty,
      );
    },
  );
  test(
    'badges require qualifying walks, survive restart and do not double pay',
    () async {
      final repo = MemoryRepository(
        AppData(dailyRewards: {RewardPolicy.day(now): 120}),
      );
      final app = AppController(repo);
      await app.load();
      await app.loadExploration();
      final target = app.explorationCatalog.targets.first;
      final visits = [Visit(target.place.id, target.place.name, now, 30)];
      await app.finishWalk(
        makeDraft('short', now, seconds: 10, visits: visits),
        now,
      );
      expect(app.data.exploration, isEmpty);
      final draft = makeDraft('explore', now, visits: visits);
      await app.finishWalk(draft, now);
      expect(app.data.exploration[target.id]!.walkId, 'explore');
      expect(app.data.coins, 20);
      await app.finishWalk(draft, now);
      expect(app.data.exploration.length, 1);
      final restarted = AppController(repo);
      await restarted.load();
      expect(restarted.data.exploration[target.id]!.walkId, 'explore');
      await restarted.deleteWalk('explore');
      expect(restarted.data.exploration, isEmpty);
      expect(restarted.data.dailyRewards[RewardPolicy.day(now)], 120);
      app.dispose();
      restarted.dispose();
    },
  );
  test('failed save cannot grant a badge', () async {
    final repo = MemoryRepository();
    final app = AppController(repo);
    await app.load();
    await app.loadExploration();
    final t = app.explorationCatalog.targets.first;
    repo.fail = true;
    await expectLater(
      app.finishWalk(
        makeDraft(
          'fail',
          now,
          visits: [Visit(t.place.id, t.place.name, now, 30)],
        ),
        now,
      ),
      throwsException,
    );
    expect(app.data.exploration, isEmpty);
    app.dispose();
  });
  testWidgets(
    'curated targets require accurate GPS dwell even without map search',
    (tester) async {
      var clock = now;
      final app = AppController(MemoryRepository());
      await app.load();
      await tester.runAsync(app.loadExploration);
      final t = app.explorationCatalog.targets.first;
      final p = t.place.location;
      final session = WalkSession(
        app,
        now: () => clock,
        source: FakeLocation(GeoSample(p.latitude, p.longitude, 5, clock)),
      );
      expect(await session.start(), true);
      expect(session.visits, isEmpty);
      clock = clock.add(const Duration(seconds: 12));
      session.accept(GeoSample(p.latitude, p.longitude, 50, clock));
      expect(session.visits, isEmpty);
      clock = clock.add(const Duration(seconds: 1));
      session.accept(GeoSample(p.latitude, p.longitude, 5, clock));
      clock = clock.add(const Duration(seconds: 11));
      session.accept(GeoSample(p.latitude, p.longitude, 5, clock));
      expect(session.visits.map((v) => v.id), contains(t.place.id));
      expect(session.places, isEmpty);
      session.dispose();
      app.dispose();
    },
  );
  testWidgets(
    'collection shows locked conditions, sources and unlocked history',
    (tester) async {
      tester.view.physicalSize = const Size(320, 700);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final app = AppController(MemoryRepository());
      await app.load();
      await tester.runAsync(app.loadExploration);
      await tester.pumpWidget(
        MaterialApp(home: ExplorationPage(controller: app)),
      );
      await tester.pumpAndSettle();
      expect(find.text('탐험 도감'), findsOneWidget);
      expect(find.textContaining('미획득'), findsWidgets);
      final target = app.explorationCatalog.targets.first;
      await app.finishWalk(
        makeDraft(
          'walk-collect',
          now,
          visits: [Visit(target.place.id, target.place.name, now, 30)],
        ),
        now,
      );
      await tester.pumpAndSettle();
      expect(find.text('획득한 산책 기록'), findsOneWidget);
      await tester.ensureVisible(find.text('획득한 산책 기록'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('획득한 산책 기록'));
      await tester.pumpAndSettle();
      expect(find.byType(WalkResultPage), findsOneWidget);
      // The map deliberately consumes drags over its viewport. Scroll the
      // record from its lower text area, as a user does, rather than dragging
      // the Scrollable's centre (which can land inside the interactive map).
      final badge = find.text('이 산책에서 획득한 탐험 배지');
      for (var i = 0; i < 12 && badge.hitTestable().evaluate().isEmpty; i++) {
        await tester.dragFrom(const Offset(300, 620), const Offset(0, -180));
        await tester.pumpAndSettle();
      }
      expect(badge.hitTestable(), findsOneWidget);
      expect(find.text('이 산책에서 획득한 탐험 배지'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await app.deleteAllLocationData();
      expect(app.data.exploration, isEmpty);
      app.dispose();
    },
  );
}

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/core/ui.dart';
import 'package:mungcation/main.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/local_repository.dart';
import 'package:mungcation/widgets/pet_room.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation, makeDraft;
import 'walking_reroute_test.dart' show CapturingMaps;

Future<AppData> savedMobileState() async {
  final directory = await Directory.systemTemp.createTemp(
    'mungcation-mobile-flow-',
  );
  final first = AppController(LocalRepository(directory: directory));
  AppController? restarted;
  try {
    await first.repository.save(
      AppData(pet: const PetProfile(name: '몽이'), coins: 100),
    );
    await first.load();
    expect(await first.purchase('cap', '모자', 50), true);
    expect(await first.purchase('ribbon', '리본', 30), true);
    final now = DateTime(2026, 11, 20, 10);
    final draft = makeDraft(
      'mobile-persistence',
      now,
      visits: [Visit('kr-park-mobile-test', '검증용 공원', now, 30)],
    );
    final result = await first.finishWalk(
      draft,
      now.add(const Duration(minutes: 2)),
    );
    expect(result!.points, 50);
    expect(first.data.coins, 70);
    // A new controller and repository read the real JSON file, rather than
    // sharing the previous in-memory AppData instance.
    restarted = AppController(LocalRepository(directory: directory));
    await restarted.load();
    expect(restarted.data.pet!.name, '몽이');
    expect(restarted.data.coins, 70);
    expect(restarted.data.equipment, containsAll(['cap', 'ribbon']));
    expect(restarted.data.owned, containsAll(['cap', 'ribbon']));
    expect(restarted.data.xp, 20);
    expect(restarted.data.wallet.length, first.data.wallet.length);
    await restarted.finishWalk(draft, now.add(const Duration(minutes: 2)));
    expect(restarted.data.coins, 70);
    expect(restarted.data.realWalks.length, 1);
    return restarted.data;
  } finally {
    first.dispose();
    restarted?.dispose();
    await directory.delete(recursive: true);
  }
}

Future<void> verifyMobileFlow(
  WidgetTester tester, {
  bool phoneViewport = true,
}) async {
  if (phoneViewport) {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  }
  final restored = (await tester.runAsync(savedMobileState))!;
  final source = FakeLocation(GeoSample(37.5, 127, 5, DateTime.now()));
  await tester.pumpWidget(
    MungcationApp(
      repository: MemoryRepository(restored),
      locationSource: source,
      maps: CapturingMaps(),
    ),
  );
  await tester.pumpAndSettle();
  final room = find.byType(PetRoom);
  expect(
    tester.widget<PetRoom>(room).equipment,
    containsAll(['cap', 'ribbon']),
  );
  expect(Theme.of(tester.element(room)).colorScheme.primary, forest);
  for (final item in ['cap', 'ribbon']) {
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is CustomPaint &&
            widget.painter is AccessoryPainter &&
            (widget.painter as AccessoryPainter).item == item,
      ),
      findsOneWidget,
    );
  }
  await tester.tap(room);
  await tester.pump(const Duration(milliseconds: 100));
  final heart = find.descendant(of: room, matching: find.byType(Opacity)).last;
  expect(tester.widget<Opacity>(heart).opacity, greaterThan(0));
  await tester.pumpAndSettle();
  for (final tab in ['아이템 상점', '마이', '홈']) {
    await tester.tap(find.text(tab));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }
  expect(
    tester.widget<PetRoom>(room).equipment,
    containsAll(['cap', 'ribbon']),
  );
  await tester.pumpWidget(const SizedBox());
  await source.events.close();
}

void main() {
  testWidgets(
    'profile, wallet, equipment and idempotent rewards survive a repository restart and render on home',
    verifyMobileFlow,
  );
}

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mungcation/main.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/local_repository.dart';
import 'package:mungcation/services/web_repository.dart';
import 'package:mungcation/services/walk_session.dart';
import 'package:mungcation/widgets/pet_room.dart';
import 'walk_test.dart' show makeDraft, FakeLocation;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });

  test(
    'hidden browser pauses GPS even if an old record enables background mode',
    () async {
      final repo = WebRepository();
      await repo.save(
        AppData(pet: const PetProfile(name: 'QA'), backgroundLocation: true),
      );
      final app = AppController(repo);
      await app.load();
      final now = DateTime(2026, 11, 30, 10);
      final source = FakeLocation(GeoSample(37.5, 127, 5, now));
      final session = WalkSession(app, source: source, now: () => now);
      addTearDown(() async {
        session.dispose();
        await source.events.close();
        app.dispose();
      });
      expect(await session.start(), true, reason: session.error);
      session.didChangeAppLifecycleState(AppLifecycleState.hidden);
      await Future<void>.delayed(Duration.zero);
      expect(session.status, kIsWeb ? WalkStatus.paused : WalkStatus.recording);
      await session.pause();
    },
  );

  test(
    'a new browser starts with registration, never an unlabelled demo dog',
    () async {
      final data = await WebRepository().load();
      expect(data.pet, isNull);
      expect(data.realWalks, isEmpty);
    },
  );

  test(
    'browser storage preserves registration, equipment, rewards and history after restart',
    () async {
      final first = AppController(WebRepository());
      await first.load();
      // Test-only balance and GPS fixture; never seeded into the real application.
      await first.update(
        (d) => d.copyWith(pet: const PetProfile(name: 'QA'), coins: 100),
      );
      expect(await first.purchase('cap', '모자', 50), true);
      expect(await first.purchase('ribbon', '리본', 30), true);
      final now = DateTime(2026, 11, 30, 10);
      final draft = makeDraft('browser-fixture', now);
      final record = await first.finishWalk(
        draft,
        now.add(const Duration(minutes: 2)),
      );
      expect(record, isNotNull);
      final balance = first.data.coins;
      await first.finishWalk(draft, now.add(const Duration(minutes: 2)));
      expect(
        first.data.coins,
        balance,
        reason: 'Refresh/retry must not award twice',
      );
      first.dispose();
      final second = AppController(WebRepository());
      await second.load();
      expect(second.data.pet!.name, 'QA');
      expect(second.data.owned, containsAll(['cap', 'ribbon']));
      expect(second.data.equipment, containsAll(['cap', 'ribbon']));
      expect(second.data.coins, balance);
      expect(second.data.realWalks.single.id, 'browser-fixture');
      expect(second.data.wallet.where((e) => e.amount > 0).length, 2);
      second.dispose();
    },
  );

  testWidgets(
    'registration opens the shared pixel room and survives app restart',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(MungcationApp(repository: WebRepository()));
      await tester.pumpAndSettle();
      expect(find.text('멍케이션에 오신 걸 환영해요'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField).first, 'QA');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('기본 캐릭터로 시작하기'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('기본 캐릭터로 시작하기'));
      await tester.pumpAndSettle();
      expect(find.byType(PetRoom), findsWidgets);
      expect((await WebRepository().load()).pet!.name, 'QA');
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(MungcationApp(repository: WebRepository()));
      await tester.pumpAndSettle();
      expect(find.byType(PetRoom), findsWidgets);
      expect(find.text('멍케이션에 오신 걸 환영해요'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('the default browser entry uses browser storage', (tester) async {
    // The default native repository is checked separately by mobile tests.
    await tester.pumpWidget(const MungcationApp());
    final shell = tester.widget<Shell>(find.byType(Shell));
    expect(
      shell.repository,
      kIsWeb ? isA<WebRepository>() : isA<LocalRepository>(),
    );
    if (kIsWeb) await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
  });
}

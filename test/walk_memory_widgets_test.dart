import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/media_store.dart';
import 'package:mungcation/widgets/walk_memory_panel.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_memory_test.dart' show memoryRecord;

class MemoryCamera extends MediaStore {
  String? result, recovered;
  bool fail = false;
  int captures = 0;
  void Function()? afterPick;
  @override
  Future<String?> pick(ImageSource source) async {
    expect(source, ImageSource.camera);
    captures++;
    afterPick?.call();
    if (fail) throw StateError('permission denied');
    return result;
  }

  @override
  Future<String?> recoverLostPhoto() async => recovered;
  @override
  Future<void> delete(String name) async {}
}

void main() {
  testWidgets(
    'finish photo prompt scrolls on a small phone at double text size',
    (tester) async {
      tester.view.physicalSize = const Size(280, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = AppController(
        MemoryRepository(AppData(realWalks: [memoryRecord()])),
      );
      await app.load();
      final camera = MemoryCamera();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: WalkMemoryPanel(
                record: app.data.realWalks.single,
                controller: app,
                media: camera,
                offerPhoto: true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('사진 없이 마치기'),
        100,
        scrollable: find
            .descendant(
              of: find.byType(BottomSheet),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.text('사진 없이 마치기'));
      await tester.pumpAndSettle();
      expect(camera.captures, 0);
      expect(app.data.realWalks.length, 1);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    },
  );
  testWidgets('picked photo stays retryable when attachment save fails', (
    tester,
  ) async {
    final repo = MemoryRepository(
      AppData(coins: 20, realWalks: [memoryRecord()]),
    );
    final camera = MemoryCamera()
      ..result = 'retry.jpg'
      ..afterPick = () => repo.fail = true;
    final app = AppController(repo, media: camera);
    await app.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: WalkMemoryPanel(
              record: app.data.realWalks.single,
              controller: app,
              media: camera,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('추억 사진 찍기'));
    await tester.pumpAndSettle();
    expect(app.data.realWalks.single.photo, '');
    expect(app.data.realWalks.single.photoPending, true);
    expect(find.text('사진 저장 다시 시도'), findsOneWidget);
    repo.fail = false;
    await tester.tap(find.text('사진 저장 다시 시도'));
    await tester.pumpAndSettle();
    expect(app.data.realWalks.single.photo, 'retry.jpg');
    expect(app.data.realWalks.single.photoPending, false);
    expect(app.data.coins, 20);
    expect(camera.captures, 1);
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });
  for (final scenario in [
    'cancel',
    'denied',
    'photo',
    'recover',
    'save-failure',
  ]) {
    testWidgets('memory panel $scenario preserves saved walk and rewards', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final camera = MemoryCamera()
        ..fail = scenario == 'denied'
        ..result = scenario == 'photo' || scenario == 'save-failure'
            ? 'memory.jpg'
            : null
        ..recovered = scenario == 'recover' ? 'recovered.jpg' : null;
      final repo = MemoryRepository(
        AppData(
          coins: 20,
          realWalks: [memoryRecord(pending: scenario == 'recover')],
        ),
      );
      final app = AppController(repo, media: camera);
      await app.load();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WalkMemoryPanel(
              record: app.data.realWalks.single,
              controller: app,
              media: camera,
              offerPhoto: scenario != 'recover',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      if (scenario != 'recover') {
        await tester.tap(find.text('사진 촬영'));
        await tester.pumpAndSettle();
      }
      if (scenario == 'save-failure') {
        // First photo can be saved; a second attachment failure must not delete it.
        repo.fail = true;
        await tester.tap(find.text('사진 다시 찍기'));
        await tester.pumpAndSettle();
        expect(find.textContaining('저장하지 못'), findsWidgets);
      }
      final record = app.data.realWalks.single;
      expect(app.data.coins, 20);
      expect(record.points, 20);
      expect(find.textContaining('몽이와 함께 산책했어요'), findsOneWidget);
      expect(
        record.photo,
        scenario == 'recover'
            ? 'recovered.jpg'
            : scenario == 'photo' || scenario == 'save-failure'
            ? 'memory.jpg'
            : '',
      );
      if (scenario == 'denied')
        expect(find.textContaining('카메라 권한'), findsOneWidget);
      expect(record.photoPending, false);
      await tester.pumpWidget(const SizedBox());
      app.dispose();
    });
  }
  testWidgets('skipping the finish photo never opens the camera', (
    tester,
  ) async {
    final camera = MemoryCamera();
    final app = AppController(
      MemoryRepository(AppData(realWalks: [memoryRecord()])),
    );
    await app.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WalkMemoryPanel(
            record: app.data.realWalks.single,
            controller: app,
            media: camera,
            offerPhoto: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('사진 없이 마치기'));
    await tester.pumpAndSettle();
    expect(camera.captures, 0);
    expect(app.data.realWalks.single.photo, '');
    await tester.pumpWidget(const SizedBox());
    app.dispose();
  });
}

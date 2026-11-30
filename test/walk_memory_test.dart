import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/backup_service.dart';
import 'package:mungcation/services/media_store.dart';
import 'controller_test.dart' show MemoryRepository;
import 'additional_features_test.dart' show picture;

WalkRecord memoryRecord({String photo = '', bool pending = false}) {
  final date = DateTime(2026, 11, 23, 15);
  return WalkRecord(
    id: 'memory',
    startedAt: date,
    endedAt: date,
    seconds: 60,
    points: 20,
    xp: 30,
    petName: '몽이',
    photo: photo,
    photoPending: pending,
    samples: [GeoSample(37.5, 127, 5, date)],
    visits: [Visit('park', '우리 공원', date, 30)],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'camera recovery belongs only to the last requested walk, not list order',
    () async {
      final newer = memoryRecord();
      final older = WalkRecord.fromJson(newer.toJson()..['id'] = 'older');
      final repo = MemoryRepository(AppData(realWalks: [newer, older]));
      final app = AppController(repo);
      await app.load();
      await app.setWalkPhotoPending('memory', true);
      await app.setWalkPhotoPending('older', true);
      final restored = AppController(repo);
      await restored.load();
      expect(
        restored.data.realWalks.where((w) => w.photoPending).map((w) => w.id),
        ['older'],
      );
      expect(await app.setWalkPhotoPending('missing', true), false);
      expect(
        app.data.realWalks.where((w) => w.photoPending).single.id,
        'older',
      );
      app.dispose();
      restored.dispose();
    },
  );
  test('a photo without a recorded real location never invents a map pin', () {
    final old = memoryRecord(photo: 'photo.jpg');
    final json = old.toJson()..['samples'] = [];
    expect(WalkRecord.fromJson(json).memoryPlace, isNull);
    expect(WalkRecord.fromJson(json).photo, 'photo.jpg');
  });
  test(
    'finishing a walk snapshots the dog name before later profile edits',
    () async {
      final start = DateTime(2026, 11, 23, 15);
      final app = AppController(
        MemoryRepository(AppData(pet: const PetProfile(name: '몽이'))),
      );
      await app.load();
      final draft = WalkDraft(
        id: 'new',
        startedAt: start,
        seconds: 120,
        samples: [
          GeoSample(37.5, 127, 5, start),
          GeoSample(37.502, 127, 5, start.add(const Duration(minutes: 2))),
        ],
        visits: [],
      );
      final saved = await app.finishWalk(
        draft,
        start.add(const Duration(minutes: 2)),
      );
      expect(saved!.petName, '몽이');
      await app.update((d) => d.copyWith(pet: const PetProfile(name: '초코')));
      expect(
        (await app.finishWalk(
          draft,
          start.add(const Duration(minutes: 3)),
        ))!.petName,
        '몽이',
      );
      expect(app.data.realWalks.length, 1);
      app.dispose();
    },
  );
  test('old records load without a photo or invented dog name', () {
    final json = memoryRecord().toJson()
      ..remove('petName')
      ..remove('photo')
      ..remove('photoPending');
    final old = WalkRecord.fromJson(json);
    expect(old.photo, '');
    expect(old.petName, '');
    expect(old.photoPending, false);
    expect(old.memoryPlace, isNull);
  });
  test(
    'photo attachment survives restart and profile rename without rewarding again',
    () async {
      final repo = MemoryRepository(
        AppData(
          pet: const PetProfile(name: '다른 이름'),
          coins: 80,
          xp: 60,
          realWalks: [memoryRecord()],
        ),
      );
      final app = AppController(repo);
      await app.load();
      final walletBefore = app.data.wallet.map((e) => e.toJson()).toList();
      expect(await app.setWalkPhoto('memory', 'memory.jpg'), true);
      final restored = AppController(repo);
      await restored.load();
      final walk = restored.data.realWalks.single;
      expect(walk.photo, 'memory.jpg');
      expect(walk.memoryCaption, contains('2026년 11월 23일'));
      expect(walk.memoryCaption, contains('몽이'));
      expect(walk.memoryCaption, isNot(contains('다른 이름')));
      expect(restored.data.coins, 80);
      expect(restored.data.xp, 60);
      expect(
        restored.data.wallet.map((e) => e.toJson()).toList(),
        walletBefore,
      );
      expect(walk.memoryPlace!.category, 'memory');
      expect(walk.memoryPlace!.isMapDiscoverable, false);
      expect(await app.setWalkPhoto('missing', 'memory.jpg'), false);
      expect(await app.setWalkPhoto('memory', '../private.jpg'), false);
      app.dispose();
      restored.dispose();
    },
  );
  test(
    'failed photo save preserves old photo and recoverable pending state',
    () async {
      final repo = MemoryRepository(
        AppData(realWalks: [memoryRecord(photo: 'old.jpg')]),
      );
      final app = AppController(repo);
      await app.load();
      await app.setWalkPhotoPending('memory', true);
      repo.fail = true;
      await expectLater(app.setWalkPhoto('memory', 'new.jpg'), throwsException);
      expect(app.data.realWalks.single.photo, 'old.jpg');
      expect(app.data.realWalks.single.photoPending, true);
      app.dispose();
    },
  );
  test(
    'backup renames memory photos and deletion removes only unreferenced photos',
    () async {
      final root = await Directory.systemTemp.createTemp('walk-memory-');
      addTearDown(() => root.delete(recursive: true));
      final media = MediaStore(root: root);
      final bytes = await picture();
      await (await media.resolve('shared.png')).writeAsBytes(bytes);
      final repo = MemoryRepository(
        AppData(
          pet: const PetProfile(name: '몽이', photo: 'shared.png'),
          realWalks: [memoryRecord(photo: 'shared.png', pending: true)],
        ),
      );
      final app = AppController(repo, media: media);
      await app.load();
      final backup = BackupService(media: media, temporaryRoot: root);
      final decoded = backup.decode(await backup.encode(app.data));
      expect(decoded.media.keys, contains('shared.png'));
      await backup.restore(decoded, app);
      final restored = app.data.realWalks.single;
      expect(restored.photo, app.data.pet!.photo);
      expect(restored.photo, isNot('shared.png'));
      expect(restored.photoPending, false);
      expect(await (await media.resolve(restored.photo)).exists(), true);
      await app.deleteWalk(restored.id);
      expect(
        await (await media.resolve(restored.photo)).exists(),
        true,
        reason: 'Profile still references this photo',
      );
      await (await media.resolve('only_walk.png')).writeAsBytes(bytes);
      await app.update(
        (d) => d.copyWith(realWalks: [memoryRecord(photo: 'only_walk.png')]),
      );
      repo.fail = true;
      await expectLater(app.deleteWalk('memory'), throwsException);
      expect(await (await media.resolve('only_walk.png')).exists(), true);
      repo.fail = false;
      await app.deleteAllLocationData();
      expect(await (await media.resolve('only_walk.png')).exists(), false);
      app.dispose();
    },
  );
}

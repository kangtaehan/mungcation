import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mungcation/core/walk_rules.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/local_repository.dart';
import 'package:mungcation/services/walk_session.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'real outdoor walk unlocks one designated exploration badge',
    (tester) async {
      expect(Platform.isAndroid || Platform.isIOS, true);
      const id = String.fromEnvironment('EXPLORATION_SITE_ID');
      expect(
        id,
        isNotEmpty,
        reason: 'Choose an actual designated site before running.',
      );
      final directory = await Directory.systemTemp.createTemp(
        'mungcation-outdoor-exploration-',
      );
      final repo = LocalRepository(directory: directory);
      final app = AppController(repo);
      final session = WalkSession(app);
      try {
        // A dedicated test store preserves all actual app/user data.
        await repo.save(AppData(pet: const PetProfile(name: '야외 검증')));
        await app.load();
        await app.loadExploration();
        final target = app.explorationCatalog.targets.singleWhere(
          (t) => t.id == id,
        );
        expect(await session.start(), true, reason: session.error);
        final deadline = DateTime.now().add(const Duration(minutes: 10));
        while (DateTime.now().isBefore(deadline) &&
            (session.meters < WalkRules.minimumMeters ||
                session.seconds < WalkRules.minimumSeconds ||
                !session.visits.any((v) => v.id == target.place.id))) {
          await Future<void>.delayed(const Duration(seconds: 2));
        }
        expect(session.meters, greaterThanOrEqualTo(WalkRules.minimumMeters));
        expect(
          session.visits.any((v) => v.id == target.place.id),
          true,
          reason:
              'Walk in the permitted area near the published point with accurate GPS. Do not enter restricted lawns or roads.',
        );
        final snapshot = session.snapshot();
        final result = await session.finish();
        expect(result, isNotNull, reason: session.error);
        expect(app.data.exploration[target.id]!.walkId, result!.id);
        final balance = app.data.coins;
        await app.finishWalk(snapshot, DateTime.now());
        expect(app.data.coins, balance);
        expect(app.data.exploration.length, 1);
      } finally {
        session.dispose();
        app.dispose();
        await directory.delete(recursive: true);
      }
    },
    timeout: const Timeout(Duration(minutes: 12)),
  );
}

import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/pet_admission.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/walk_session.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'published pet denial cannot earn a park visit after accurate GPS dwell',
    () async {
      var now = DateTime(2026, 11, 20, 10);
      final source = FakeLocation(GeoSample(37.5, 127, 5, now));
      final app = AppController(MemoryRepository());
      await app.load();
      final session = WalkSession(app, source: source, now: () => now);
      final park = PlaceInfo(
        id: 'restricted-park',
        name: '출입 제한 공원',
        address: '',
        category: 'park',
        location: source.fix,
        fetchedAt: now,
        admission: const PetAdmission(
          status: PetAdmissionStatus.notAllowed,
          sourceName: '공원 관리기관',
          sourceUrl: 'https://example.org/park-rule',
        ),
      );
      session.places = [park];
      await session.start();
      now = now.add(const Duration(seconds: 11));
      session.accept(GeoSample(37.5, 127, 5, now));
      expect(park.rewardEligible, false);
      expect(session.visits, isEmpty);
      session.dispose();
      app.dispose();
      await source.events.close();
    },
  );
}

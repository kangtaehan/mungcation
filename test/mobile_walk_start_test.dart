import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/walk_session.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation;

class CountingLocation extends FakeLocation {
  int watches = 0;
  CountingLocation(super.fix);
  @override
  Stream<GeoSample> watch({required bool background}) {
    watches++;
    return super.watch(background: background);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'invalid, stale and mock first fixes cannot start a real walk or persist a draft',
    () async {
      final now = DateTime(2026, 11, 20, 10);
      for (final fix in [
        GeoSample(37.5, 127, 5, now, mocked: true),
        GeoSample(37.5, 127, 5, now.subtract(const Duration(minutes: 2))),
        GeoSample(37.5, 127, 5, now.add(const Duration(minutes: 2))),
        GeoSample(double.nan, 127, 5, now),
      ]) {
        final app = AppController(MemoryRepository());
        await app.load();
        final source = CountingLocation(fix);
        final session = WalkSession(app, source: source, now: () => now);
        expect(await session.start(), false);
        expect(session.status, WalkStatus.idle);
        expect(session.hasWalk, false);
        expect(app.data.draft, isNull);
        expect(source.watches, 0);
        expect(session.error, isNotNull);
        session.dispose();
        app.dispose();
        await source.events.close();
      }
    },
  );
  test(
    'a bad resume fix preserves the paused walk until a fresh real fix arrives',
    () async {
      final now = DateTime(2026, 11, 20, 10);
      final app = AppController(MemoryRepository());
      await app.load();
      final source = CountingLocation(GeoSample(37.5, 127, 5, now));
      final session = WalkSession(app, source: source, now: () => now);
      expect(await session.start(), true);
      await session.pause();
      final samples = session.samples;
      source.fix = GeoSample(37.6, 127, 5, now, mocked: true);
      await session.resume();
      expect(session.status, WalkStatus.paused);
      expect(session.samples, samples);
      expect(source.watches, 1);
      expect(session.error, isNotNull);
      source.fix = GeoSample(37.5, 127, 5, now);
      await session.resume();
      expect(session.status, WalkStatus.recording);
      expect(source.watches, 2);
      session.dispose();
      app.dispose();
      await source.events.close();
    },
  );
}

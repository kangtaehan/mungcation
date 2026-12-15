import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/first_launch_location.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/walk_session.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation;

class StartupLocationSource extends FakeLocation {
  int calls = 0;
  Completer<void>? held;
  StartupLocationSource() : super(GeoSample(37.44, 129.16, 5, DateTime.now()));
  @override
  Future<GeoSample> prepare({required bool background}) async {
    calls++;
    expect(background, isFalse);
    await held?.future;
    return super.prepare(background: background);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  for (final denied in [false, true]) {
    test(
      'first launch requests foreground location once, denied=$denied',
      () async {
        final app = AppController(MemoryRepository());
        await app.load();
        final source = StartupLocationSource()..denied = denied;
        final session = WalkSession(app, source: source);
        await FirstLaunchLocation(enabled: true).requestOnce(session);
        expect(source.calls, 1);
        expect(session.current == null, denied);
        await FirstLaunchLocation(enabled: true).requestOnce(session);
        expect(source.calls, 1);
        expect(app.data.draft, isNull);
        session.dispose();
        app.dispose();
        await source.events.close();
      },
    );
  }
  test('startup and map share an in-flight GPS permission request', () async {
    final app = AppController(MemoryRepository());
    await app.load();
    final source = StartupLocationSource()..held = Completer<void>();
    final session = WalkSession(app, source: source);
    final first = session.locate();
    final second = session.locate();
    expect(source.calls, 1);
    source.held!.complete();
    expect(await first, isTrue);
    expect(await second, isTrue);
    expect(source.calls, 1);
    session.dispose();
    app.dispose();
    await source.events.close();
  });
}

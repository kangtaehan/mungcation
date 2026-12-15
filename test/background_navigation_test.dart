import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/features/walking_page.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/walk_session.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation;
import 'walking_reroute_test.dart' show CapturingMaps;
import 'navigation_voice_test.dart' show FakeNavigationSpeaker;

class BackgroundLocation extends FakeLocation {
  final watched = <bool>[];
  BackgroundLocation(super.fix);
  @override
  Stream<GeoSample> watch({required bool background}) {
    watched.add(background);
    return super.watch(background: background);
  }
}

void main() {
  test(
    'background setting save failure keeps original preference and draft',
    () async {
      final repository = MemoryRepository(
        AppData(pet: const PetProfile(name: '몽이')),
      );
      final app = AppController(repository);
      await app.load();
      final source = BackgroundLocation(
        GeoSample(37.5, 127, 5, DateTime.now()),
      );
      final session = WalkSession(app, source: source);
      await session.start();
      final draftId = app.data.draft!.id;
      repository.fail = true;
      expect(await session.configureBackgroundLocation(true), isFalse);
      expect(app.data.backgroundLocation, isFalse);
      expect(app.data.draft!.id, draftId);
      expect(session.status, WalkStatus.paused);
      expect(session.error, isNotNull);
      session.dispose();
      app.dispose();
      await source.events.close();
    },
  );
  for (final background in [true, false]) {
    testWidgets(
      'lock screen voice follows background opt-in ($background), mute stops it',
      (tester) async {
        final app = AppController(
          MemoryRepository(
            AppData(
              pet: const PetProfile(name: '몽이'),
              backgroundLocation: background,
            ),
          ),
        );
        await app.load();
        final current = GeoSample(37.5, 127, 5, DateTime.now());
        final source = BackgroundLocation(current);
        final session = WalkSession(app, source: source)..current = current;
        final speaker = FakeNavigationSpeaker();
        final key = GlobalKey<WalkingPageState>();
        final maps = CapturingMaps();
        Future<void> mount(bool visible) async {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: WalkingPage(
                  key: key,
                  controller: app,
                  session: session,
                  maps: maps,
                  visible: visible,
                  navigationSpeaker: speaker,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
        }

        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          session.dispose();
          app.dispose();
          await source.events.close();
        });
        await mount(true);
        await key.currentState!.routeTo(
          PlaceInfo(
            id: 'p',
            name: '공원',
            address: '',
            category: 'park',
            location: GeoSample(37.51, 127, 0, DateTime.now()),
            fetchedAt: DateTime.now(),
          ),
          closeSheet: false,
        );
        await session.start();
        await key.currentState!.voice.setEnabled(true);
        key.currentState!.updateVoice();
        await tester.pumpAndSettle();
        final stops = speaker.stops;
        await tester.runAsync(() async {
          session.didChangeAppLifecycleState(AppLifecycleState.paused);
          key.currentState!.didChangeAppLifecycleState(
            AppLifecycleState.paused,
          );
          await Future<void>.delayed(Duration.zero);
        });
        await tester.pump();
        await mount(false);
        expect(session.isRecording, background);
        if (background) {
          expect(speaker.stops, stops);
        } else {
          expect(speaker.stops, greaterThan(stops));
        }
        expect(session.backgroundTrackingActive, background);
        if (background) {
          final requests = maps.requests.length;
          await tester.runAsync(() async {
            session.current = GeoSample(37.5, 127.003, 5, DateTime.now());
            key.currentState!.handleNavigationUpdate();
            await Future<void>.delayed(Duration.zero);
          });
          expect(
            maps.requests.length,
            greaterThan(requests),
            reason: 'background rerouting must not require a rendered frame',
          );
        }
        await key.currentState!.voice.setEnabled(false);
        expect(speaker.stops, greaterThan(stops));
        expect(session.isRecording, background);
        await tester.runAsync(session.pause);
        expect(session.backgroundTrackingActive, isFalse);
      },
    );
  }
  test('denied background permission leaves the same draft paused', () async {
    final app = AppController(
      MemoryRepository(AppData(pet: const PetProfile(name: '몽이'))),
    );
    await app.load();
    final source = BackgroundLocation(GeoSample(37.5, 127, 5, DateTime.now()));
    final session = WalkSession(app, source: source);
    await session.start();
    final draftId = app.data.draft!.id;
    source.denied = true;
    expect(await session.configureBackgroundLocation(true), isFalse);
    expect(session.status, WalkStatus.paused);
    expect(session.backgroundTrackingActive, isFalse);
    expect(app.data.draft!.id, draftId);
    expect(session.error, contains('권한'));
    session.dispose();
    app.dispose();
    await source.events.close();
  });
  test(
    'background option restarts only active GPS and preserves the draft',
    () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      final app = AppController(
        MemoryRepository(AppData(pet: const PetProfile(name: '몽이'))),
      );
      await app.load();
      final source = BackgroundLocation(
        GeoSample(37.5, 127, 5, DateTime.now()),
      );
      final session = WalkSession(app, source: source);
      await session.start();
      final draftId = app.data.draft!.id;
      expect(await session.configureBackgroundLocation(true), isTrue);
      expect(source.watched, [false, true]);
      expect(app.data.draft!.id, draftId);
      expect(session.backgroundTrackingActive, isTrue);
      await session.pause();
      expect(await session.configureBackgroundLocation(false), isTrue);
      expect(session.status, WalkStatus.paused);
      session.dispose();
      app.dispose();
      await source.events.close();
    },
  );
}

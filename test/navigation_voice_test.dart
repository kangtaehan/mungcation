import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/navigation_voice.dart';
import 'package:mungcation/services/walk_navigation.dart';

class FakeNavigationSpeaker implements NavigationSpeaker {
  final texts = <String>[];
  int stops = 0;
  bool ready = true, fail = false;
  Completer<bool>? setup;
  @override
  Future<bool> prepare() async => setup == null ? ready : setup!.future;
  @override
  Future<void> speak(String text) async {
    if (fail) throw StateError('engine');
    texts.add(text);
  }

  @override
  Future<void> stop() async {
    stops++;
  }
}

void main() {
  var clock = DateTime(2026, 12, 2, 12);
  setUp(() => clock = DateTime(2026, 12, 2, 12));
  test(
    'only a nearby structured maneuver can speak a left or right turn',
    () async {
      final speaker = FakeNavigationSpeaker();
      final voice = NavigationVoice(speaker, now: () => clock);
      final point = GeoSample(37.44, 129.16, 5, clock);
      final turn = RouteTurn(
        atMeters: 0,
        location: point,
        instruction: '왼쪽으로 이동하세요.',
      );
      final route = WalkingRoute(
        '길',
        100,
        120,
        [point, GeoSample(37.441, 129.16, 0, clock)],
        [],
        turns: [turn],
      );
      await voice.setEnabled(true);
      await voice.update(
        route,
        WalkGuidance(
          remainingMeters: 100,
          remainingSeconds: 120,
          instruction: '',
          offRoute: false,
          nextTurn: turn,
          turnMeters: 10,
        ),
        point,
        active: true,
      );
      expect(speaker.texts.single, contains('왼쪽'));
      await voice.repeat();
      expect(speaker.texts, hasLength(1));
      clock = clock.add(const Duration(seconds: 3));
      await voice.repeat();
      expect(speaker.texts, hasLength(2));
      voice.dispose();
    },
  );
  test('GPS updates during pending setup do not cancel enabling', () async {
    final speaker = FakeNavigationSpeaker()..setup = Completer<bool>();
    final voice = NavigationVoice(speaker, now: () => clock);
    final enabling = voice.setEnabled(true);
    await Future<void>.delayed(Duration.zero);
    await voice.update(null, null, null, active: true);
    speaker.setup!.complete(true);
    await enabling;
    expect(voice.enabled, isTrue);
    voice.dispose();
  });
  GeoSample gps({double accuracy = 5, bool mocked = false}) =>
      GeoSample(37.44, 129.16, accuracy, clock, mocked: mocked);
  WalkingRoute route() => WalkingRoute(
    '경로',
    500,
    600,
    [gps(), GeoSample(37.445, 129.16, 0, clock)],
    ['임의 비례 안내문'],
  );
  const guidance = WalkGuidance(
    remainingMeters: 500,
    remainingSeconds: 600,
    instruction: '좌회전이라고 추정하지 않는다',
    offRoute: false,
  );

  test('voice is opt-in, deduplicates, and stops when paused', () async {
    final speaker = FakeNavigationSpeaker();
    final voice = NavigationVoice(speaker, now: () => clock);
    await voice.update(route(), guidance, gps(), active: true);
    expect(speaker.texts, isEmpty);
    await voice.setEnabled(true);
    for (var i = 0; i < 5; i++) {
      await voice.update(route(), guidance, gps(), active: true);
      clock = clock.add(const Duration(seconds: 1));
    }
    expect(speaker.texts, hasLength(1));
    expect(speaker.texts.single, isNot(contains('좌회전')));
    await voice.update(route(), guidance, gps(), active: false);
    expect(speaker.stops, greaterThan(0));
    clock = clock.add(const Duration(seconds: 10));
    await voice.update(route(), guidance, gps(), active: true);
    expect(speaker.texts, hasLength(2));
    voice.dispose();
  });
  test('poor, stale and mocked GPS cannot trigger spoken navigation', () async {
    final speaker = FakeNavigationSpeaker();
    final voice = NavigationVoice(speaker, now: () => clock);
    await voice.setEnabled(true);
    for (final point in [
      gps(accuracy: 90),
      gps(mocked: true),
      GeoSample(37.44, 129.16, 5, clock.subtract(const Duration(minutes: 2))),
    ]) {
      await voice.update(route(), guidance, point, active: true);
    }
    expect(speaker.texts, isEmpty);
    voice.dispose();
  });
  test(
    'off-route warning interrupts once and does not repeat each GPS tick',
    () async {
      final speaker = FakeNavigationSpeaker();
      final voice = NavigationVoice(speaker, now: () => clock);
      await voice.setEnabled(true);
      const off = WalkGuidance(
        remainingMeters: 500,
        remainingSeconds: 600,
        instruction: '',
        offRoute: true,
      );
      await voice.update(route(), off, gps(), active: true);
      clock = clock.add(const Duration(seconds: 2));
      await voice.update(route(), off, gps(), active: true);
      expect(speaker.texts, hasLength(1));
      expect(speaker.texts.single, contains('벗어'));
      voice.dispose();
    },
  );
  test(
    'disable during delayed voice setup never re-enables or speaks',
    () async {
      final speaker = FakeNavigationSpeaker()..setup = Completer<bool>();
      final voice = NavigationVoice(speaker, now: () => clock);
      final enabling = voice.setEnabled(true);
      await voice.setEnabled(false);
      speaker.setup!.complete(true);
      await enabling;
      expect(voice.enabled, isFalse);
      await voice.update(route(), guidance, gps(), active: true);
      expect(speaker.texts, isEmpty);
      voice.dispose();
    },
  );
  test(
    'missing engine and speech failure stay visible without crashing',
    () async {
      final speaker = FakeNavigationSpeaker()..ready = false;
      final voice = NavigationVoice(speaker, now: () => clock);
      await voice.setEnabled(true);
      expect(voice.enabled, isFalse);
      expect(voice.error, isNotNull);
      speaker.ready = true;
      speaker.fail = true;
      await voice.setEnabled(true);
      await voice.update(route(), guidance, gps(), active: true);
      expect(voice.error, isNotNull);
      expect(voice.enabled, isFalse);
      voice.dispose();
    },
  );
}

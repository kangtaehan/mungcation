import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/dog_navigation.dart';

void main() {
  final now = DateTime(2026, 12, 2, 12);
  GeoSample sample(
    double lat,
    double lon,
    int seconds, {
    double accuracy = 5,
    bool mocked = false,
    bool gap = false,
  }) => GeoSample(
    lat,
    lon,
    accuracy,
    now.add(Duration(seconds: seconds)),
    mocked: mocked,
    breakBefore: gap,
  );

  test('movement bearing faces real travel, never planned destination', () {
    final heading = DogNavigationHeading();
    expect(heading.update(sample(37.44, 129.16, 0)), isNull);
    expect(heading.update(sample(37.44015, 129.16, 10)), closeTo(0, .1));
    expect(heading.update(sample(37.44015, 129.1602, 20)), closeTo(90, .1));
  });

  test('stationary jitter keeps bearing and accumulates short steps', () {
    final heading = DogNavigationHeading();
    heading.update(sample(37.44, 129.16, 0));
    expect(heading.update(sample(37.44002, 129.16, 2)), isNull);
    expect(heading.update(sample(37.44010, 129.16, 10)), closeTo(0, .1));
    expect(heading.update(sample(37.44011, 129.16, 11)), closeTo(0, .1));
  });

  test(
    'poor, mocked, reordered, fast and disconnected GPS cannot turn dog',
    () {
      final heading = DogNavigationHeading();
      heading.update(sample(37.44, 129.16, 0));
      heading.update(sample(37.44015, 129.16, 10));
      for (final bad in [
        sample(37.44, 129.17, 11, accuracy: 100),
        sample(37.44, 129.17, 11, mocked: true),
        sample(37.44, 129.17, 5),
        sample(37.44, 129.17, 11),
      ]) {
        expect(heading.update(bad), closeTo(0, .1));
      }
      expect(heading.update(sample(37.45, 129.17, 80, gap: true)), isNull);
      expect(heading.update(sample(37.45015, 129.17, 90)), closeTo(0, .1));
    },
  );

  test('long signal gap clears stale direction; angle uses shortest turn', () {
    final heading = DogNavigationHeading();
    heading.update(sample(37.44, 129.16, 0));
    heading.update(sample(37.44015, 129.16, 10));
    expect(heading.update(sample(37.45, 129.17, 120)), isNull);
    expect(shortestHeadingDelta(359, 1), 2);
    expect(shortestHeadingDelta(1, 359), -2);
  });
}

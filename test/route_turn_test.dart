import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/route_turns.dart';
import 'package:mungcation/services/walk_navigation.dart';

void main() {
  final now = DateTime(2026, 12, 2);
  GeoSample p(double lat) => GeoSample(lat, 129.16, 5, now);
  test(
    'turns require actual provider maneuver coordinates and known modifier',
    () {
      final turns = osrmRouteTurns([
        {
          'steps': [
            {
              'distance': 100,
              'maneuver': {
                'type': 'depart',
                'location': [129.16, 37.44],
              },
            },
            {
              'distance': 100,
              'maneuver': {
                'type': 'turn',
                'modifier': 'left',
                'location': [129.16, 37.441],
              },
            },
            {
              'distance': 20,
              'maneuver': {
                'type': 'turn',
                'modifier': 'unknown',
                'location': [129.16, 37.442],
              },
            },
            {
              'distance': 20,
              'maneuver': {
                'type': 'turn',
                'modifier': 'right',
                'location': [999, 999],
              },
            },
          ],
        },
      ], now);
      expect(turns, hasLength(1));
      expect(turns.single.atMeters, 100);
      expect(turns.single.instruction, contains('왼쪽'));
    },
  );
  test(
    'next turn uses progress; reversed fallback never invents return turns',
    () {
      final turn = RouteTurn(
        atMeters: 100,
        location: p(37.441),
        instruction: '왼쪽으로 이동하세요.',
      );
      final route = WalkingRoute(
        '길',
        222,
        300,
        [p(37.44), p(37.442)],
        [''],
        turns: [turn],
      );
      final navigator = WalkNavigator(route, origin: p(37.44));
      final guidance = navigator.update(p(37.4408));
      expect(guidance.nextTurn, turn);
      expect(guidance.turnMeters, inInclusiveRange(0, 30));
      expect(navigator.update(p(37.4415)).nextTurn, isNull);
      expect(roundTripRoute(route).turns, hasLength(1));
    },
  );
}

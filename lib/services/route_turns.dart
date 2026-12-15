import '../core/korea.dart';
import '../models/walk_data.dart';

/// Only structured provider maneuvers; never infer turns from street names.
List<RouteTurn> osrmRouteTurns(List legs, DateTime time) {
  final turns = <RouteTurn>[];
  double offset = 0;
  var count = 0;
  for (final leg in legs) {
    if (leg is! Map || leg['steps'] is! List) continue;
    for (final step in leg['steps'] as List) {
      if (++count > 5000 || step is! Map) return const [];
      final distance = step['distance'];
      if (distance is! num || !distance.isFinite || distance < 0)
        return const [];
      final maneuver = step['maneuver'];
      if (maneuver is Map) {
        final location = maneuver['location'];
        final modifier = maneuver['modifier'];
        final type = maneuver['type'];
        final instruction = switch (modifier) {
          'left' => '왼쪽으로 이동하세요.',
          'right' => '오른쪽으로 이동하세요.',
          'slight left' => '왼쪽 갈림길로 이동하세요.',
          'slight right' => '오른쪽 갈림길로 이동하세요.',
          'sharp left' => '왼쪽으로 크게 돌아 이동하세요.',
          'sharp right' => '오른쪽으로 크게 돌아 이동하세요.',
          _ => null,
        };
        if (const [
              'turn',
              'fork',
              'end of road',
              'continue',
              'merge',
            ].contains(type) &&
            instruction != null &&
            location is List &&
            location.length == 2 &&
            location[0] is num &&
            location[1] is num) {
          final point = GeoSample(
            (location[1] as num).toDouble(),
            (location[0] as num).toDouble(),
            0,
            time,
          );
          if (point.valid &&
              isInKorea(point.latitude, point.longitude) &&
              turns.length < 256) {
            turns.add(
              RouteTurn(
                atMeters: offset,
                location: point,
                instruction: instruction,
              ),
            );
          }
        }
      }
      offset += distance.toDouble();
    }
  }
  return turns;
}

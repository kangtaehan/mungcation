import 'dart:math' as math;
import '../models/walk_data.dart';

/// View-only movement bearing. Never affects recorded distance or rewards.
/// No compass/destination bearing is invented when GPS direction is unknown.
class DogNavigationHeading {
  GeoSample? _anchor;
  double? value;

  double? update(GeoSample sample) {
    if (!sample.valid || sample.mocked || sample.accuracy > 25) return value;
    final previous = _anchor;
    if (previous != null && !sample.time.isAfter(previous.time)) return value;
    if (previous == null ||
        sample.breakBefore ||
        sample.time.difference(previous.time).inSeconds > 45) {
      _anchor = sample;
      return value = null;
    }
    final meters = distanceBetween(previous, sample);
    final seconds = sample.time.difference(previous.time).inMilliseconds / 1000;
    if (meters / seconds > 4) return value;
    if (meters < math.max(8, math.max(previous.accuracy, sample.accuracy))) {
      return value;
    }
    final lat1 = previous.latitude * math.pi / 180;
    final lat2 = sample.latitude * math.pi / 180;
    final lon = (sample.longitude - previous.longitude) * math.pi / 180;
    value =
        (math.atan2(
                  math.sin(lon) * math.cos(lat2),
                  math.cos(lat1) * math.sin(lat2) -
                      math.sin(lat1) * math.cos(lat2) * math.cos(lon),
                ) *
                180 /
                math.pi +
            360) %
        360;
    _anchor = sample;
    return value;
  }
}

double shortestHeadingDelta(double from, double to) =>
    (to - from + 540) % 360 - 180;

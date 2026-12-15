import 'dart:math' as math;
import 'package:flutter/painting.dart';

/// Observes pointers without claiming Flutter's gesture arena, leaving native
/// pinch/rotation intact. Only a parallel two-finger vertical drag changes tilt.
class MapTiltGesture {
  final _points = <int, Offset>{};
  Offset? _startCenter, _startVector;
  bool _invalid = false;

  void down(int id, Offset point) {
    _points[id] = point;
    if (_points.length > 2) _invalid = true;
    if (_points.length == 2 && !_invalid) {
      final p = _points.values.toList();
      _startCenter = (p[0] + p[1]) / 2;
      _startVector = p[1] - p[0];
      if (_startVector!.distance < 24) _invalid = true;
    }
  }

  void move(int id, Offset point) {
    if (_points.containsKey(id)) _points[id] = point;
  }

  /// true = flat, false = 3D, null = another gesture or insufficient travel.
  bool? up(int id) {
    bool? result;
    if (_points.containsKey(id) &&
        _points.length == 2 &&
        !_invalid &&
        _startCenter != null &&
        _startVector != null) {
      final p = _points.values.toList();
      final vector = p[1] - p[0];
      final shift = (p[0] + p[1]) / 2 - _startCenter!;
      final scale = vector.distance / _startVector!.distance;
      final angle =
          (vector.direction - _startVector!.direction + math.pi) %
              (2 * math.pi) -
          math.pi;
      if ((scale - 1).abs() <= .12 &&
          angle.abs() <= .15 &&
          shift.dy.abs() >= 32 &&
          shift.dx.abs() <= shift.dy.abs() * .5) {
        result = shift.dy < 0;
      }
      _invalid = true; // One decision per gesture, before either finger leaves.
    }
    _points.remove(id);
    _resetIfEmpty();
    return result;
  }

  void cancel(int id) {
    _invalid = true;
    _points.remove(id);
    _resetIfEmpty();
  }

  void _resetIfEmpty() {
    if (_points.isEmpty) {
      _invalid = false;
      _startCenter = _startVector = null;
    }
  }
}

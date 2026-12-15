import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/widgets/map_tilt_gesture.dart';

void main() {
  MapTiltGesture start() => MapTiltGesture()
    ..down(1, const Offset(100, 150))
    ..down(2, const Offset(200, 150));
  test('two fingers upward select flat, downward select 3D, emit once', () {
    final up = start()
      ..move(1, const Offset(100, 90))
      ..move(2, const Offset(200, 90));
    expect(up.up(1), true);
    expect(up.up(2), isNull);
    final down = start()
      ..move(1, const Offset(100, 210))
      ..move(2, const Offset(200, 210));
    expect(down.up(2), false);
  });
  test(
    'pinch, rotation, single finger, third finger and cancel never change view',
    () {
      final pinch = start()
        ..move(1, const Offset(60, 90))
        ..move(2, const Offset(240, 90));
      expect(pinch.up(1), isNull);
      final rotate = start()
        ..move(1, const Offset(110, 60))
        ..move(2, const Offset(190, 120));
      expect(rotate.up(1), isNull);
      final single = MapTiltGesture()
        ..down(1, const Offset(10, 100))
        ..move(1, const Offset(10, 20));
      expect(single.up(1), isNull);
      final third = start()
        ..down(3, const Offset(250, 150))
        ..up(3)
        ..move(1, const Offset(100, 90))
        ..move(2, const Offset(200, 90));
      expect(third.up(1), isNull);
      final cancel = start()..cancel(1);
      expect(cancel.up(2), isNull);
    },
  );
}

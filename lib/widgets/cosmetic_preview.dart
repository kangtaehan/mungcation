import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'pet_room.dart';

/// Crops the exact equipment layer used on the dog, without changing its art.
class CosmeticPreview extends StatelessWidget {
  final String item, name;
  const CosmeticPreview({super.key, required this.item, required this.name});
  @override
  Widget build(BuildContext context) => Semantics(
    label: '$name 미리보기',
    image: true,
    child: CustomPaint(
      size: const Size(80, 64),
      painter: CosmeticPreviewPainter(item),
    ),
  );
}

class CosmeticPreviewPainter extends CustomPainter {
  final String item;
  const CosmeticPreviewPainter(this.item);
  Rect get bounds => switch (item) {
    'cap' => const Rect.fromLTRB(365, 130, 479, 180),
    'crown' => const Rect.fromLTRB(369, 109, 455, 173),
    'ribbon' => const Rect.fromLTRB(453, 174, 504, 204),
    'glasses' => const Rect.fromLTRB(364, 202, 466, 230),
    'necklace' => const Rect.fromLTRB(374, 280, 457, 309),
    'vest' => const Rect.fromLTRB(377, 302, 476, 390),
    _ => const Rect.fromLTWH(0, 0, 869, 515),
  };
  @override
  void paint(Canvas canvas, Size size) {
    final crop = bounds.inflate(6);
    final scale = math.min(size.width / crop.width, size.height / crop.height);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate(
      (size.width - crop.width * scale) / 2,
      (size.height - crop.height * scale) / 2,
    );
    canvas.scale(scale);
    canvas.translate(-crop.left, -crop.top);
    AccessoryPainter(item).paint(canvas, const Size(869, 515));
    canvas.restore();
  }

  @override
  bool shouldRepaint(CosmeticPreviewPainter oldDelegate) =>
      item != oldDelegate.item;
}

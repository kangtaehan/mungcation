import 'package:flutter/material.dart';

/// Keeps forms and lists readable on unfolded phones without stretching art.
class PhoneContent extends StatelessWidget {
  final Widget child;
  const PhoneContent({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 720),
      child: child,
    ),
  );
}

/// Reflows cards using available logical width and the user's actual text size.
/// It never disables accessibility text scaling or imposes fixed card heights.
class AdaptiveTiles extends StatelessWidget {
  final List<Widget> children;
  final double minItemWidth, gap;
  final int maxColumns;
  const AdaptiveTiles({
    super.key,
    required this.children,
    this.minItemWidth = 88,
    this.gap = 8,
    this.maxColumns = 3,
  });
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scale = (MediaQuery.textScalerOf(context).scale(16) / 16).clamp(
        1.0,
        double.infinity,
      );
      final columns =
          ((constraints.maxWidth + gap) / (minItemWidth * scale + gap))
              .floor()
              .clamp(1, maxColumns);
      final width = ((constraints.maxWidth - gap * (columns - 1)) / columns)
          .clamp(0.0, double.infinity);
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

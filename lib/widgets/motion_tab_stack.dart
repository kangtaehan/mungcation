import 'package:flutter/material.dart';

/// Retains visited screens while leaving unused screens unbuilt. The map can
/// stay mounted and stationary while a noninteractive veil fades away.
class MotionTabStack extends StatefulWidget {
  final int index;
  final List<WidgetBuilder> builders;
  final Set<int> eagerIndices, stationaryIndices;
  const MotionTabStack({
    super.key,
    required this.index,
    required this.builders,
    this.eagerIndices = const {},
    this.stationaryIndices = const {},
  });
  @override
  State<MotionTabStack> createState() => _MotionTabStackState();
}

class _MotionTabStackState extends State<MotionTabStack>
    with SingleTickerProviderStateMixin {
  late final Set<int> _visited = {widget.index, ...widget.eagerIndices};
  late final AnimationController _entry = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    value: 0,
  );
  late final Animation<double> _opacity = _entry
      .drive(CurveTween(curve: Curves.easeOutCubic))
      .drive(Tween(begin: .88, end: 1.0));
  bool _reduced = false;
  late final Animation<double> _veil = _entry.drive(
    Tween(begin: .22, end: 0.0).chain(CurveTween(curve: Curves.easeOutCubic)),
  );
  Animation<Offset> _slide = const AlwaysStoppedAnimation(Offset.zero);

  @override
  void initState() {
    super.initState();
    _entry.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = MediaQuery.disableAnimationsOf(context);
    if (_reduced) _entry.value = 1;
  }

  @override
  void didUpdateWidget(MotionTabStack oldWidget) {
    super.didUpdateWidget(oldWidget);
    _visited.addAll(widget.eagerIndices);
    _visited.add(widget.index);
    if (oldWidget.index != widget.index) {
      _slide = _entry.drive(
        Tween(
          begin: Offset(widget.index > oldWidget.index ? .025 : -.025, 0),
          end: Offset.zero,
        ).chain(CurveTween(curve: Curves.easeOutCubic)),
      );
      if (_reduced) {
        _entry.value = 1;
      } else {
        _entry.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _entry.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    assert(widget.index >= 0 && widget.index < widget.builders.length);
    return Stack(
      fit: StackFit.expand,
      children: [
        IndexedStack(
          index: widget.index,
          sizing: StackFit.expand,
          children: [
            for (var i = 0; i < widget.builders.length; i++)
              if (!_visited.contains(i))
                const SizedBox.shrink()
              else
                TickerMode(
                  key: ValueKey(i),
                  enabled: i == widget.index,
                  child: ExcludeFocus(
                    excluding: i != widget.index,
                    child: FadeTransition(
                      opacity:
                          i == widget.index &&
                              !widget.stationaryIndices.contains(i)
                          ? _opacity
                          : const AlwaysStoppedAnimation(1),
                      child: SlideTransition(
                        position:
                            i == widget.index &&
                                !widget.stationaryIndices.contains(i)
                            ? _slide
                            : const AlwaysStoppedAnimation(Offset.zero),
                        child: RepaintBoundary(
                          child: Builder(builder: widget.builders[i]),
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        ),
        if (!_reduced && widget.stationaryIndices.contains(widget.index))
          IgnorePointer(
            child: FadeTransition(
              key: const ValueKey('map-entry-veil'),
              opacity: _veil,
              child: ColoredBox(
                color: Theme.of(context).scaffoldBackgroundColor,
              ),
            ),
          ),
      ],
    );
  }
}

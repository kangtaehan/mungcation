import 'package:flutter/material.dart';
import '../core/ui.dart';

/// Space covered by the mobile information sheet, for visible map controls.
class MapSheetInset extends InheritedWidget {
  final double bottom;
  final double top;
  const MapSheetInset({
    super.key,
    required this.bottom,
    this.top = 0,
    required super.child,
  });
  static double topOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MapSheetInset>()?.top ?? 0;
  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<MapSheetInset>()?.bottom ?? 0;
  @override
  bool updateShouldNotify(MapSheetInset oldWidget) =>
      oldWidget.bottom != bottom || oldWidget.top != top;
}

/// A large map with a compact search surface and independently scrollable details.
class MapExplorerLayout extends StatefulWidget {
  final Widget map, search, filters;
  final List<Widget> children;
  const MapExplorerLayout({
    super.key,
    required this.map,
    required this.search,
    required this.filters,
    required this.children,
  });

  @override
  State<MapExplorerLayout> createState() => _MapExplorerLayoutState();
}

class _MapExplorerLayoutState extends State<MapExplorerLayout> {
  final sheet = DraggableScrollableController();
  final desktopScroll = ScrollController();
  double sheetFraction = .38;
  final searchOverlay = GlobalKey();
  double searchHeight = 132;

  @override
  void initState() {
    super.initState();
    sheet.addListener(updateInset);
  }

  void updateInset() {
    if (sheet.isAttached && sheet.size != sheetFraction)
      setState(() => sheetFraction = sheet.size);
  }

  @override
  void dispose() {
    sheet.dispose();
    desktopScroll.dispose();
    super.dispose();
  }

  Widget details(ScrollController controller, {bool mobile = false}) =>
      ListView(
        key: const ValueKey('walk-details-list'),
        controller: controller,
        padding: EdgeInsets.fromLTRB(20, mobile ? 0 : 12, 20, 28),
        children: [...widget.children],
      );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      // A draggable sheet cannot retain a useful handle + body when a short
      // landscape window or the keyboard leaves very little vertical space.
      if (constraints.maxHeight < 360) {
        return ListView(
          key: const ValueKey('walk-details-list'),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            widget.search,
            const SizedBox(height: 10),
            widget.filters,
            const SizedBox(height: 12),
            SizedBox(
              height: 180,
              child: MapSheetInset(bottom: 0, child: widget.map),
            ),
            const SizedBox(height: 12),
            ...widget.children,
          ],
        );
      }
      if (constraints.maxWidth >= 900) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 360,
              child: ColoredBox(
                color: paper,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                      child: widget.search,
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: widget.filters,
                    ),
                    const SizedBox(height: 8),
                    Expanded(child: details(desktopScroll)),
                  ],
                ),
              ),
            ),
            Expanded(child: widget.map),
          ],
        );
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final box = searchOverlay.currentContext?.findRenderObject();
        if (box is RenderBox &&
            box.hasSize &&
            (box.size.height + 12 - searchHeight).abs() > .5)
          setState(() => searchHeight = box.size.height + 12);
      });
      return Stack(
        children: [
          Positioned.fill(
            child: MapSheetInset(
              bottom: constraints.maxHeight * sheetFraction,
              top: searchHeight,
              child: widget.map,
            ),
          ),
          Positioned(
            top: 12,
            left: 16,
            right: 72,
            child: Column(
              key: searchOverlay,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                widget.search,
                const SizedBox(height: 10),
                widget.filters,
              ],
            ),
          ),
          DraggableScrollableSheet(
            controller: sheet,
            initialChildSize: sheetFraction.clamp(.18, .9).toDouble(),
            minChildSize: .18,
            maxChildSize: .9,
            snap: true,
            snapSizes: const [.18, .38, .9],
            shouldCloseOnMinExtent: false,
            builder: (context, scroll) => DecoratedBox(
              decoration: const BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x160D2917),
                    blurRadius: 24,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(28),
                ),
                child: Column(
                  children: [
                    Center(
                      child: IconButton(
                        tooltip: sheetFraction > .6 ? '산책 정보 접기' : '산책 정보 펼치기',
                        onPressed: () {
                          if (sheet.isAttached) {
                            sheet.animateTo(
                              sheetFraction > .6 ? .38 : .9,
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeOutCubic,
                            );
                          }
                        },
                        icon: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: hairline,
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: details(scroll, mobile: true)),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

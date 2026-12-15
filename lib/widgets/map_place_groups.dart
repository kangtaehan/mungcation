import 'package:flutter/material.dart';
import '../core/ui.dart';
import '../models/walk_data.dart';

/// Presentation only: original places and their visit/reward identities survive.
class MapPlaceGroup {
  final List<PlaceInfo> members;
  final Offset anchor;
  const MapPlaceGroup(this.members, this.anchor);
}

List<MapPlaceGroup> groupMapPlaces(
  List<PlaceInfo> places,
  List<Offset> positions, {
  double width = 220,
  double height = 110,
  Rect? viewport,
}) {
  assert(places.length == positions.length);
  final groups = <MapPlaceGroup>[];
  final indices = List.generate(places.length, (i) => i);
  if (viewport != null) {
    indices.sort((a, b) {
      final visibleA = viewport.contains(positions[a]);
      final visibleB = viewport.contains(positions[b]);
      return visibleA == visibleB
          ? a.compareTo(b)
          : visibleA
          ? -1
          : 1;
    });
  }
  for (final i in indices) {
    final position = positions[i];
    if (!position.dx.isFinite || !position.dy.isFinite) continue;
    final place = places[i];
    // Photos remain at their actual capture coordinate with their own date/name.
    final index = place.category == 'memory'
        ? -1
        : groups.indexWhere(
            (g) =>
                g.members.first.category != 'memory' &&
                (g.anchor.dx - position.dx).abs() < width &&
                (g.anchor.dy - position.dy).abs() < height,
          );
    if (index < 0) {
      groups.add(MapPlaceGroup([place], position));
    } else {
      groups[index].members.add(place);
    }
  }
  return groups;
}

class MapPlaceGroupButton extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  const MapPlaceGroupButton({
    super.key,
    required this.count,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => Semantics(
    label: '가까운 장소 $count곳, 목록 열기',
    button: true,
    excludeSemantics: true,
    onTap: onTap,
    child: Material(
      color: paper,
      shape: const StadiumBorder(side: BorderSide(color: forest, width: 2)),
      elevation: 2,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.place_outlined, size: 22),
                const SizedBox(width: 6),
                Text(
                  '$count곳',
                  style: const TextStyle(
                    color: forest,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

Future<void> showMapPlaceGroup(
  BuildContext context,
  List<PlaceInfo> places, {
  ValueChanged<String>? onPlace,
}) => showModalBottomSheet<void>(
  context: context,
  sheetAnimationStyle: modalMotion(context),
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (sheet) => SafeArea(
    child: SizedBox(
      height: MediaQuery.sizeOf(sheet).height * .65,
      child: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Text(
              '주변 장소 ${places.length}곳',
              style: Theme.of(sheet).textTheme.titleLarge,
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 8, 20, 12),
            child: Text('지도를 확대하거나 목록에서 장소를 선택해 주세요.'),
          ),
          for (var i = 0; i < places.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 8,
              ),
              leading: const Icon(Icons.place_outlined),
              title: Text(places[i].displayName),
              subtitle: places[i].address.isEmpty
                  ? null
                  : Text(places[i].address),
              trailing: const Icon(Icons.chevron_right),
              onTap: onPlace == null
                  ? null
                  : () {
                      Navigator.pop(sheet);
                      onPlace(places[i].id);
                    },
            ),
          ],
        ],
      ),
    ),
  ),
);

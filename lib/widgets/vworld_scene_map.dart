import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../core/ui.dart';
import '../models/walk_data.dart';
import '../services/android_map_configuration.dart';
import '../services/dog_navigation.dart';
import '../services/vworld_scene_driver.dart';
import '../services/garden_scene_driver.dart';
import '../services/vworld_scene_protocol.dart';
import '../services/source_link.dart';
import 'android_walk_map.dart' show PixelDogMarkerPainter, PixelPlaceMarker;
import 'map_explorer_layout.dart';
import 'map_path_data.dart';
import 'map_place_groups.dart';

/// Shared vector-map overlays. The legacy type name remains for saved callers.
class VWorldSceneMap extends StatefulWidget {
  final AndroidMapEndpoints endpoints;
  final GeoSample? current;
  final List<GeoSample> samples, route;
  final List<PlaceInfo> places;
  final Map<String, String> placeLabels;
  final ValueChanged<String>? onPlace;
  final VoidCallback onFlat;
  final bool navigationActive, focusPlaces, overview;
  final int centerRequest, focusRequest;
  final String? instruction;
  final Color routeColor;
  final VWorldSceneDriver Function()? driverFactory;
  final Future<String> Function(AndroidMapEndpoints)? documentLoader;
  final bool garden;
  const VWorldSceneMap({
    super.key,
    required this.endpoints,
    required this.current,
    required this.samples,
    required this.route,
    required this.places,
    required this.onFlat,
    this.onPlace,
    this.placeLabels = const {},
    this.navigationActive = false,
    this.focusPlaces = false,
    this.overview = false,
    this.centerRequest = 0,
    this.focusRequest = 0,
    this.instruction,
    this.routeColor = forest,
    this.driverFactory,
    this.documentLoader,
    this.garden = false,
  });
  @override
  State<VWorldSceneMap> createState() => _VWorldSceneMapState();
}

class _VWorldSceneMapState extends State<VWorldSceneMap> {
  late VWorldSceneDriver driver;
  final heading = DogNavigationHeading();
  final projection = ValueNotifier<SceneProjection?>(null);
  Timer? timeout;
  bool ready = false, failed = false, following = true;
  bool gardenFlat = true;
  bool syncing = false, dirty = false;
  int sequence = 0, generation = 0, center = 0;
  Offset? pointer;
  @override
  void initState() {
    super.initState();
    initialize();
  }

  Future<void> initialize() async {
    final request = ++generation;
    driver = widget.driverFactory?.call() ?? GardenSceneDriver();
    timeout?.cancel();
    timeout = Timer(const Duration(seconds: 45), () => fail(request));
    var stage = 'document';
    try {
      final document = await (widget.documentLoader ?? (_) async => '')(
        widget.endpoints,
      );
      if (!mounted || generation != request) return;
      stage = 'driver';
      await driver.load(
        document,
        (raw) => receive(raw, request),
        () => fail(request),
      );
    } catch (error) {
      if (kDebugMode)
        debugPrint('VWorld3D init failure: $stage ${error.runtimeType}');
      fail(request);
    }
  }

  void fail(int request) {
    if (mounted && generation == request) setState(() => failed = true);
  }

  void receive(String raw, int request) {
    if (!mounted || generation != request || raw.length > 100000) return;
    try {
      final message = jsonDecode(raw);
      if (message is! Map) return;
      if (message['type'] == 'ready') {
        if (kDebugMode) debugPrint('VWorld3D: ready');
        timeout?.cancel();
        setState(() {
          ready = true;
          failed = false;
        });
        sync();
      } else if (widget.garden &&
          message['type'] == 'view' &&
          message['flat'] is bool) {
        setState(() => gardenFlat = message['flat']);
      } else if (message['type'] == 'error') {
        if (kDebugMode) {
          const codes = {
            'script',
            'engine',
            'buildings',
            'initialize',
            'sdk',
            'render',
            'projection',
          };
          debugPrint(
            'VWorld3D: ${codes.contains(message['code']) ? message['code'] : 'engine'}',
          );
        }
        fail(request);
      } else if (message['type'] == 'projection') {
        final value = SceneProjection.parse(raw, widget.places.length);
        if (value != null &&
            value.sequence == sequence &&
            value.places.length == widget.places.length &&
            value != projection.value)
          projection.value = value;
      }
    } catch (_) {}
  }

  Future<void> sync() async {
    dirty = true;
    if (!ready || syncing) return;
    syncing = true;
    final request = generation, activeDriver = driver;
    try {
      while (dirty && mounted && request == generation) {
        dirty = false;
        if (widget.current != null) heading.update(widget.current!);
        await activeDriver.update(
          vworldSceneUpdate(
            current: widget.current,
            samples: widget.samples,
            route: widget.route,
            places: widget.places,
            navigation: widget.navigationActive,
            sequence: ++sequence,
            heading: heading.value,
            centerRequest: widget.centerRequest + center,
            focusRequest: widget.focusRequest,
            focusPlaces: widget.focusPlaces,
            overview: widget.overview,
            reduceMotion: MediaQuery.disableAnimationsOf(context),
            routeColor:
                '#${widget.routeColor.toARGB32().toRadixString(16).substring(2)}',
          ),
        );
      }
    } catch (_) {
      fail(request);
    } finally {
      if (request == generation) syncing = false;
    }
  }

  @override
  void didUpdateWidget(VWorldSceneMap old) {
    super.didUpdateWidget(old);
    if ((!old.navigationActive && widget.navigationActive) ||
        old.centerRequest != widget.centerRequest)
      following = true;
    if (old.endpoints.tiles != widget.endpoints.tiles) {
      retry();
      return;
    }
    final a = old.current, b = widget.current;
    final fix =
        a?.latitude != b?.latitude ||
        a?.longitude != b?.longitude ||
        a?.accuracy != b?.accuracy ||
        a?.mocked != b?.mocked;
    final placesChanged = !listEquals(old.places, widget.places);
    if (fix ||
        !sameMapPath(old.route, widget.route) ||
        !sameMapPath(old.samples, widget.samples) ||
        placesChanged ||
        old.navigationActive != widget.navigationActive ||
        old.focusPlaces != widget.focusPlaces ||
        old.overview != widget.overview ||
        old.centerRequest != widget.centerRequest ||
        old.focusRequest != widget.focusRequest ||
        old.routeColor != widget.routeColor)
      sync();
  }

  Future<void> retry() async {
    generation++;
    timeout?.cancel();
    await driver.dispose();
    if (!mounted) return;
    setState(() {
      ready = failed = syncing = dirty = false;
      projection.value = null;
    });
    initialize();
  }

  void recenter() {
    setState(() {
      following = true;
      center++;
    });
    sync();
  }

  @override
  void dispose() {
    generation++;
    timeout?.cancel();
    unawaited(driver.dispose());
    projection.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final top = MapSheetInset.topOf(context).clamp(0.0, box.maxHeight);
      final bottom = MapSheetInset.of(context).clamp(0.0, box.maxHeight - top);
      final visible = math.max(0.0, box.maxHeight - top - bottom);
      return ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: paper),
            Positioned(
              top: top,
              bottom: bottom,
              left: 0,
              right: 0,
              child: Listener(
                onPointerDown: (e) => pointer = e.position,
                onPointerMove: (e) {
                  if (following &&
                      pointer != null &&
                      (e.position - pointer!).distance > 8) {
                    setState(() => following = false);
                    unawaited(driver.command('stopFollowing'));
                  }
                },
                onPointerUp: (_) => pointer = null,
                onPointerCancel: (_) => pointer = null,
                child: driver.view(),
              ),
            ),
            ValueListenableBuilder<SceneProjection?>(
              valueListenable: projection,
              builder: (context, value, _) {
                if (value == null ||
                    value.sequence != sequence ||
                    value.places.length != widget.places.length)
                  return const SizedBox.shrink();
                final width = (box.maxWidth - 32).clamp(80.0, 220.0);
                final selected = <PlaceInfo>[], points = <Offset>[];
                for (var i = 0; i < value.places.length; i++) {
                  final p = value.places[i];
                  if (p == null) continue;
                  selected.add(widget.places[i]);
                  points.add(p + Offset(0, top));
                }
                final groups = groupMapPlaces(
                  selected,
                  points,
                  width: width + 8,
                  height: MediaQuery.textScalerOf(context).scale(110),
                  viewport: Rect.fromLTWH(0, top, box.maxWidth, visible),
                );
                return Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    if (value.dog case final dog?)
                      Positioned(
                        left: dog.dx - 26,
                        top: dog.dy + top - 26,
                        child: IgnorePointer(
                          child: Semantics(
                            label: widget.navigationActive
                                ? '안내 중인 강아지 위치'
                                : '내 위치',
                            child: SizedBox(
                              key: const ValueKey('scene-dog'),
                              width: 52,
                              height: 52,
                              child: CustomPaint(
                                painter: PixelDogMarkerPainter(
                                  rear: widget.navigationActive,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    for (final group in groups)
                      if (group.members.length > 1)
                        Positioned(
                          left: group.anchor.dx - 55,
                          top: group.anchor.dy - 24,
                          width: 110,
                          height: 48,
                          child: MapPlaceGroupButton(
                            count: group.members.length,
                            onTap: () => showMapPlaceGroup(
                              context,
                              group.members,
                              onPlace: widget.onPlace,
                            ),
                          ),
                        )
                      else
                        for (final place in group.members)
                          Positioned(
                            left: group.anchor.dx - width / 2,
                            top:
                                group.anchor.dy -
                                PixelPlaceMarker.heightFor(
                                  context,
                                  place,
                                  widget.placeLabels[place.id],
                                  width,
                                ),
                            width: width,
                            child: GestureDetector(
                              onTap: () => widget.onPlace?.call(place.id),
                              child: PixelPlaceMarker(
                                place: place,
                                width: width,
                                subtitle: widget.placeLabels[place.id],
                              ),
                            ),
                          ),
                  ],
                );
              },
            ),
            if (widget.instruction != null && visible > 200)
              Positioned(
                top: top + 8,
                left: 12,
                right: 72,
                child: IgnorePointer(
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(widget.instruction!, maxLines: 3),
                    ),
                  ),
                ),
              ),
            if (visible > 160)
              Positioned(
                top: top + 8,
                right: 8,
                child: Column(
                  children: [
                    IconButton.filledTonal(
                      tooltip: '내 위치',
                      onPressed: recenter,
                      icon: const Icon(Icons.my_location),
                    ),
                    IconButton.filledTonal(
                      tooltip: widget.garden
                          ? (gardenFlat ? '3D 지도 보기' : '평면 지도 보기')
                          : '브이월드 평면 보기',
                      onPressed: widget.garden
                          ? () => driver.command('toggleFlat')
                          : widget.onFlat,
                      icon: Icon(
                        widget.garden && gardenFlat
                            ? Icons.view_in_ar_outlined
                            : Icons.map_outlined,
                      ),
                    ),
                    if (!widget.navigationActive) ...[
                      IconButton.filledTonal(
                        tooltip: '지도 확대',
                        onPressed: () => driver.command('zoomIn'),
                        icon: const Icon(Icons.add),
                      ),
                      IconButton.filledTonal(
                        tooltip: '지도 축소',
                        onPressed: () => driver.command('zoomOut'),
                        icon: const Icon(Icons.remove),
                      ),
                    ],
                  ],
                ),
              ),
            if (widget.navigationActive && visible > 160)
              Positioned(
                left: 12,
                bottom: bottom + 32,
                child: FilledButton.icon(
                  onPressed: following
                      ? () {
                          setState(() => following = false);
                          driver.command('stopFollowing');
                        }
                      : recenter,
                  icon: Icon(
                    following ? Icons.explore_outlined : Icons.pets_outlined,
                  ),
                  label: Text(following ? '지도 둘러보기' : '강아지 따라가기'),
                ),
              ),
            Positioned(
              bottom: bottom + 2,
              left: 12,
              right: 12,
              child: Center(
                child: Material(
                  color: paper,
                  child: InkWell(
                    onTap: () async {
                      try {
                        await openSourceLink(
                          widget.garden
                              ? 'https://www.openstreetmap.org/copyright'
                              : widget.endpoints.attributionUrl,
                        );
                      } catch (_) {}
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Text(
                        widget.garden
                            ? '© OpenStreetMap · OpenMapTiles · OpenFreeMap'
                            : widget.endpoints.attribution,
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (!ready && !failed)
              Positioned(
                top: top + 12,
                left: 12,
                right: 72,
                child: IgnorePointer(
                  child: Card(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        widget.garden
                            ? '가든 지도를 준비하고 있어요.'
                            : '브이월드 입체 지도를 준비하고 있어요.',
                      ),
                    ),
                  ),
                ),
              ),
            if (failed)
              Positioned(
                top: top,
                bottom: bottom,
                left: 0,
                right: 0,
                child: ColoredBox(
                  color: paper,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            widget.garden
                                ? '가든 지도를 열지 못했어요. 연결을 확인하고 다시 시도해 주세요.'
                                : '브이월드 건물 3D를 열지 못했어요. 다른 제공자로 전환하지 않아요.',
                            textAlign: TextAlign.center,
                          ),
                          TextButton(
                            onPressed: retry,
                            child: Text(
                              widget.garden ? '가든 지도 재시도' : '브이월드 3D 재시도',
                            ),
                          ),
                          if (!widget.garden)
                            TextButton(
                              onPressed: widget.onFlat,
                              child: const Text('브이월드 평면 보기'),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
    },
  );
}

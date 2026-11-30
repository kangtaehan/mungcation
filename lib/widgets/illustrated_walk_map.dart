import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import '../core/ui.dart';
import '../models/walk_data.dart';
import '../services/illustrated_map_style.dart';
import '../services/source_link.dart';
import 'android_walk_map.dart';
import 'map_explorer_layout.dart';
import 'map_place_groups.dart';

/// Native mobile renderer only. Location tracking remains owned by WalkSession.
class IllustratedWalkMap extends StatefulWidget {
  final List<GeoSample> samples, route;
  final List<PlaceInfo> places;
  final Map<String, String> placeLabels;
  final GeoSample? current;
  final ValueChanged<String>? onPlace;
  final VoidCallback onFallback;
  final int centerRequest;
  final bool fit, showBadge;
  final Color routeColor;
  const IllustratedWalkMap({
    super.key,
    required this.samples,
    required this.route,
    required this.places,
    required this.placeLabels,
    required this.current,
    required this.onPlace,
    required this.onFallback,
    required this.centerRequest,
    required this.fit,
    required this.showBadge,
    required this.routeColor,
  });

  @override
  State<IllustratedWalkMap> createState() => _IllustratedWalkMapState();
}

class _IllustratedWalkMapState extends State<IllustratedWalkMap> {
  ml.MapLibreMapController? controller;
  bool ready = false, updating = false, dirty = false, flat = false;
  bool slow = false;
  Color? lastRouteColor;
  Timer? timeout;
  bool projecting = false, projectionDirty = false;
  Size? viewport;
  Map<String, Offset> placePositions = {};
  List<Offset> pawPositions = [];
  final hitBoxes = <String, Rect>{};
  final groupActions = <String, List<PlaceInfo>>{};
  int? tapPointer;
  Offset? tapStart;
  Duration tapTime = Duration.zero;

  void markerDown(PointerDownEvent event) {
    if (tapPointer == event.pointer) return;
    if (tapPointer != null) {
      tapStart = null;
      return;
    }
    tapPointer = event.pointer;
    tapStart = event.position;
    tapTime = event.timeStamp;
  }

  void markerMove(PointerMoveEvent event) {
    if (event.pointer == tapPointer &&
        tapStart != null &&
        (event.position - tapStart!).distance > 8)
      tapStart = null;
  }

  void markerUp(PointerUpEvent event) {
    if (event.pointer != tapPointer) return;
    final start = tapStart;
    tapPointer = null;
    tapStart = null;
    if (start == null ||
        (event.position - start).distance > 8 ||
        event.timeStamp - tapTime > const Duration(milliseconds: 700))
      return;
    final box = context.findRenderObject() as RenderBox;
    final position = box.globalToLocal(event.position);
    for (final entry in hitBoxes.entries.toList().reversed) {
      if (entry.value.contains(position)) {
        final members = groupActions[entry.key];
        if (members != null) {
          unawaited(
            showMapPlaceGroup(context, members, onPlace: widget.onPlace),
          );
        } else {
          widget.onPlace?.call(entry.key);
        }
        break;
      }
    }
  }

  Offset screenOffset(math.Point point) {
    final ratio = defaultTargetPlatform == TargetPlatform.android
        ? MediaQuery.devicePixelRatioOf(context)
        : 1.0;
    return Offset(point.x / ratio, point.y / ratio);
  }

  // Project actual coordinates through the SDK; never infer map geometry.
  // One request at a time coalesces fast camera/GPS updates.
  Future<void> project() async {
    projectionDirty = true;
    if (!ready || projecting || !mounted) return;
    projecting = true;
    try {
      while (projectionDirty && mounted) {
        projectionDirty = false;
        final places = widget.places.where((p) => p.location.valid).toList();
        final paws = trackOverlays(widget.samples).footprints;
        final locations = [...places.map((p) => p.location), ...paws];
        final projected = locations.isEmpty
            ? <math.Point>[]
            : await controller!
                  .toScreenLocationBatch(locations.map(point))
                  .timeout(const Duration(seconds: 5));
        if (!mounted) return;
        if (projectionDirty) continue;
        if (projected.length != locations.length)
          throw StateError('Incomplete map projection');
        final offsets = projected.map(screenOffset).toList();
        setState(() {
          placePositions = {
            for (var i = 0; i < places.length; i++)
              if (offsets[i].dx.isFinite && offsets[i].dy.isFinite)
                places[i].id: offsets[i],
          };
          pawPositions = offsets
              .skip(places.length)
              .where((p) => p.dx.isFinite && p.dy.isFinite)
              .toList();
        });
      }
    } catch (_) {
      if (mounted) setState(() => slow = true);
    } finally {
      projecting = false;
    }
  }

  List<Widget> markers(BuildContext context, Size size) {
    hitBoxes.clear();
    groupActions.clear();
    final area = Offset.zero & size;
    final width = math.min(178.0, math.max(48.0, size.width - 16));
    final visiblePlaces = widget.places
        .where((p) => placePositions.containsKey(p.id))
        .toList();
    final groups = groupMapPlaces(
      visiblePlaces,
      visiblePlaces.map((p) => placePositions[p.id]!).toList(),
      width: width + 8,
      viewport: area,
      height: MediaQuery.textScalerOf(context).scale(100),
    );
    return [
      for (final p in pawPositions)
        if (area.inflate(10).contains(p))
          Positioned(
            left: p.dx - 9,
            top: p.dy - 9,
            child: const IgnorePointer(
              child: Icon(Icons.pets, size: 18, color: forest),
            ),
          ),
      for (final group in groups)
        if (group.members.length == 1)
          ...placeMarker(
            context,
            group.members.single,
            group.anchor,
            width,
            area,
          )
        else
          ...groupMarker(group, area),
    ];
  }

  List<Widget> groupMarker(MapPlaceGroup group, Rect area) {
    final rect = Rect.fromCenter(center: group.anchor, width: 112, height: 52);
    if (!rect.overlaps(area)) return const [];
    final id = 'map-group:${group.members.first.id}';
    hitBoxes[id] = rect.intersect(area);
    groupActions[id] = group.members;
    return [
      Positioned.fromRect(
        rect: rect,
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: markerDown,
          onPointerMove: markerMove,
          onPointerUp: markerUp,
          onPointerCancel: (_) {
            tapPointer = null;
            tapStart = null;
          },
          child: Semantics(
            button: true,
            label: '가까운 장소 ${group.members.length}곳, 목록 열기',
            onTap: () => showMapPlaceGroup(
              context,
              group.members,
              onPlace: widget.onPlace,
            ),
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: MapPlaceGroupButton(
                  count: group.members.length,
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  List<Widget> placeMarker(
    BuildContext context,
    PlaceInfo place,
    Offset position,
    double width,
    Rect area,
  ) {
    final subtitle = widget.placeLabels[place.id];
    final height = PixelPlaceMarker.heightFor(context, place, subtitle, width);
    final rect = Rect.fromLTWH(
      position.dx - width / 2,
      position.dy + 15.5 - height,
      width,
      height,
    );
    if (!rect.overlaps(area)) return const [];
    hitBoxes[place.id] = rect.intersect(area);
    return [
      Positioned.fromRect(
        rect: rect,
        child: Semantics(
          button: true,
          excludeSemantics: true,
          label: [
            PixelPlaceMarker.labelFor(place),
            place.mapSubtitle(subtitle),
          ].whereType<String>().join(', '),
          onTap: widget.onPlace == null
              ? null
              : () => widget.onPlace!(place.id),
          // A translucent Listener observes taps without entering the gesture
          // arena or blocking native map panning beneath the card.
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerDown: markerDown,
            onPointerMove: markerMove,
            onPointerUp: markerUp,
            onPointerCancel: (event) {
              if (event.pointer == tapPointer) {
                tapPointer = null;
                tapStart = null;
              }
            },
            child: IgnorePointer(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: PixelPlaceMarker(
                  place: place,
                  subtitle: subtitle,
                  width: width,
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }

  late final Map<String, dynamic> overlayStyle = _style();
  // Register GeoJSON through the SDK API: its Android implementation disables
  // synchronous updates to work around maplibre-native#4326's icon atlas bug.
  late final String style = jsonEncode(illustratedMapStyle());

  ml.LatLng point(GeoSample p) => ml.LatLng(p.latitude, p.longitude);
  List<GeoSample> get boundsPoints =>
      (widget.route.isNotEmpty
              ? widget.route
              : widget.samples.isNotEmpty
              ? widget.samples
              : [
                  if (widget.current != null) widget.current!,
                  ...widget.places.map((p) => p.location),
                ])
          .where((p) => p.valid)
          .toList();
  GeoSample? get initial =>
      widget.current?.valid == true ? widget.current : boundsPoints.firstOrNull;

  @override
  void initState() {
    super.initState();
    // Select the TextureView composition path before creating the native view.
    // Flutter UI can then composite above the native map consistently.
    ml.MapLibreMap.useHybridComposition = true;
    timeout = Timer(const Duration(seconds: 15), () {
      if (mounted && !ready) setState(() => slow = true);
    });
  }

  Map<String, dynamic> _style() {
    final result = illustratedMapStyle();
    final sources = result['sources'] as Map<String, dynamic>;
    for (final id in ['route', 'track', 'paws', 'places', 'current']) {
      sources[id] = {
        'type': 'geojson',
        'data': {'type': 'FeatureCollection', 'features': <dynamic>[]},
      };
    }
    (result['layers'] as List<Map<String, dynamic>>).addAll(<
      Map<String, dynamic>
    >[
      for (final id in ['route', 'track'])
        {
          'id': id,
          'type': 'line',
          'source': id,
          'layout': {'line-cap': 'round', 'line-join': 'round'},
          'paint': {
            'line-color': id == 'route'
                ? '#${widget.routeColor.toARGB32().toRadixString(16).substring(2)}'
                : '#205C40',
            'line-width': id == 'route' ? 5 : 6,
            if (id == 'route') 'line-dasharray': [2, 1.5],
          },
        },
      {
        'id': 'current',
        'type': 'circle',
        'source': 'current',
        'paint': {
          'circle-radius': 9,
          'circle-color': '#205C40',
          'circle-stroke-color': '#FFFEFB',
          'circle-stroke-width': 4,
        },
      },
    ]);
    return result;
  }

  Future<void> loaded() async {
    final map = controller;
    if (!mounted || map == null) return;
    try {
      for (final id in ['route', 'track', 'paws', 'places', 'current']) {
        await map.addGeoJsonSource(id, {
          'type': 'FeatureCollection',
          'features': <dynamic>[],
        });
      }
      for (final layer
          in overlayStyle['layers'] as List<Map<String, dynamic>>) {
        if (!(layer['source'] is String) || layer['source'] == 'openmaptiles')
          continue;
        final properties = <String, dynamic>{
          ...?layer['paint'] as Map<String, dynamic>?,
          ...?layer['layout'] as Map<String, dynamic>?,
        };
        final ml.LayerProperties definition = switch (layer['type']) {
          'line' => ml.LineLayerProperties.fromJson(properties),
          'circle' => ml.CircleLayerProperties.fromJson(properties),
          'symbol' => ml.SymbolLayerProperties.fromJson(properties),
          _ => throw StateError('Unsupported walk overlay layer'),
        };
        await map.addLayer(
          layer['source'] as String,
          layer['id'] as String,
          definition,
          enableInteraction: false,
        );
      }
      if (!mounted) return;
      timeout?.cancel();
      setState(() {
        ready = true;
        slow = false;
      });
      await updateData();
      if (widget.fit || widget.route.isNotEmpty) {
        await fit();
      } else if (widget.current?.valid == true) {
        await center();
      }
    } catch (error, stack) {
      assert(() {
        debugPrint('Native map initialization failed: ${error.runtimeType}');
        debugPrintStack(stackTrace: stack, maxFrames: 8);
        return true;
      }());
      if (mounted) setState(() => slow = true);
    }
  }

  Map<String, dynamic> points(Iterable<GeoSample> samples) => {
    'type': 'FeatureCollection',
    'features': [
      for (final p in samples.where((p) => p.valid))
        {
          'type': 'Feature',
          'properties': <String, dynamic>{},
          'geometry': {
            'type': 'Point',
            'coordinates': [p.longitude, p.latitude],
          },
        },
    ],
  };

  Future<void> updateData() async {
    dirty = true;
    if (!ready || updating || !mounted) return;
    updating = true;
    try {
      while (dirty && mounted) {
        dirty = false;
        if (lastRouteColor != widget.routeColor) {
          final color = widget.routeColor;
          await controller!.setLayerProperties(
            'route',
            ml.LineLayerProperties(
              lineColor:
                  '#${color.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}',
              lineWidth: 5,
              lineDasharray: [2, 1.5],
              lineCap: 'round',
              lineJoin: 'round',
            ),
          );
          lastRouteColor = color;
        }
        final data = <String, Map<String, dynamic>>{
          'route': illustratedPathData(widget.route),
          'track': illustratedPathData(widget.samples),
          'paws': points(trackOverlays(widget.samples).footprints),
          'current': points([if (widget.current != null) widget.current!]),
          'places': {
            'type': 'FeatureCollection',
            'features': [
              for (final p in widget.places.where((p) => p.location.valid))
                {
                  'type': 'Feature',
                  'properties': {
                    'placeId': p.id,
                    'icon': pixelPlaceKind(p).name,
                    'label': [
                      PixelPlaceMarker.labelFor(p),
                      if (p.mapSubtitle(widget.placeLabels[p.id])
                          case final text?)
                        text,
                    ].join('\n'),
                  },
                  'geometry': {
                    'type': 'Point',
                    'coordinates': [p.location.longitude, p.location.latitude],
                  },
                },
            ],
          },
        };
        for (final entry in data.entries) {
          if (!mounted) return;
          await controller!.setGeoJsonSource(entry.key, entry.value);
        }
      }
      await project();
    } catch (error, stack) {
      assert(() {
        debugPrint('Native map overlay failed: ${error.runtimeType}');
        debugPrintStack(stackTrace: stack, maxFrames: 8);
        return true;
      }());
      if (mounted) setState(() => slow = true);
    } finally {
      updating = false;
    }
  }

  Future<void> camera(
    Future<dynamic> Function(ml.MapLibreMapController) action,
  ) async {
    if (!ready || controller == null) return;
    try {
      await action(controller!);
      await project();
    } catch (_) {
      if (mounted) setState(() => slow = true);
    }
  }

  Future<void> center() => camera(
    (map) => map.animateCamera(
      ml.CameraUpdate.newCameraPosition(
        ml.CameraPosition(
          target: widget.current?.valid == true
              ? point(widget.current!)
              : map.cameraPosition?.target ?? const ml.LatLng(37.515, 127.112),
          zoom: 17,
          tilt: flat ? 0 : 45,
          bearing: flat ? 0 : -25,
        ),
      ),
    ),
  );

  Future<void> fit() async {
    final points = boundsPoints;
    if (points.length < 2) {
      await center();
      return;
    }
    final south = points.map((p) => p.latitude).reduce(math.min);
    final north = points.map((p) => p.latitude).reduce(math.max);
    final west = points.map((p) => p.longitude).reduce(math.min);
    final east = points.map((p) => p.longitude).reduce(math.max);
    if (south == north && west == east) {
      await center();
      return;
    }
    await camera(
      (map) => map.animateCamera(
        ml.CameraUpdate.newLatLngBounds(
          ml.LatLngBounds(
            southwest: ml.LatLng(south, west),
            northeast: ml.LatLng(north, east),
          ),
          left: 40,
          right: 60,
          top: 90,
          bottom: 45,
        ),
      ),
    );
    if (mounted) setState(() => flat = true);
  }

  void zoom(double delta) => camera(
    (map) => map.animateCamera(
      ml.CameraUpdate.zoomTo(
        ((map.cameraPosition?.zoom ?? 16) + delta).clamp(3, 19),
      ),
    ),
  );

  @override
  void didUpdateWidget(IllustratedWalkMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    updateData();
    if (oldWidget.centerRequest != widget.centerRequest ||
        oldWidget.current == null && widget.current != null)
      center();
    else if (oldWidget.route != widget.route && widget.route.isNotEmpty ||
        widget.fit && oldWidget.places != widget.places)
      fit();
  }

  @override
  void dispose() {
    timeout?.cancel();
    // MapLibreMap owns its controller and disposes it with the platform view.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final bottom = MapSheetInset.of(
        context,
      ).clamp(0.0, math.max(0.0, box.maxHeight - 70)).toDouble();
      final nextViewport = Size(box.maxWidth, box.maxHeight - bottom);
      if (nextViewport != viewport) {
        viewport = nextViewport;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) project();
        });
      }
      return Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.only(bottom: bottom),
              child: ml.MapLibreMap(
                styleString: style,
                initialCameraPosition: ml.CameraPosition(
                  target: initial == null
                      ? const ml.LatLng(37.515, 127.112)
                      : point(initial!),
                  zoom: 16.5,
                  tilt: 45,
                  bearing: -25,
                ),
                trackCameraPosition: true,
                annotationOrder: const [],
                compassEnabled: false,
                minMaxZoomPreference: const ml.MinMaxZoomPreference(3, 19),
                onMapCreated: (map) => controller = map,
                onStyleLoadedCallback: loaded,
                onCameraMove: (_) => project(),
                onCameraIdle: project,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: bottom,
            child: ClipRect(
              child: Stack(children: markers(context, nextViewport)),
            ),
          ),
          Positioned(
            right: 12,
            bottom: bottom + 38,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                PixelMapButton(
                  tooltip: flat ? '입체 보기' : '평면 보기',
                  icon: flat ? Icons.view_in_ar_rounded : Icons.map_outlined,
                  onPressed: () {
                    setState(() => flat = !flat);
                    camera(
                      (map) => map.animateCamera(
                        ml.CameraUpdate.newCameraPosition(
                          ml.CameraPosition(
                            target: map.cameraPosition!.target,
                            zoom: map.cameraPosition!.zoom,
                            tilt: flat ? 0 : 45,
                            bearing: flat ? 0 : -25,
                          ),
                        ),
                      ),
                    );
                  },
                ),
                if (box.maxHeight - bottom > 240) ...[
                  const SizedBox(height: 7),
                  PixelMapControls(
                    onZoomIn: () => zoom(1),
                    onZoomOut: () => zoom(-1),
                    onCenter: center,
                  ),
                ] else
                  PixelMapButton(
                    tooltip: '현재 위치로 이동',
                    icon: Icons.my_location_rounded,
                    onPressed: center,
                  ),
              ],
            ),
          ),
          Positioned(
            left: 8,
            right: 64,
            bottom: bottom + 4,
            child: Material(
              color: const Color(0xEFFFFEFB),
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                onTap: () async {
                  try {
                    await openSourceLink('https://openfreemap.org/');
                  } catch (_) {}
                },
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Text(
                    'OpenFreeMap · © OpenMapTiles · © OpenStreetMap',
                    style: TextStyle(fontSize: 9, color: mutedInk),
                  ),
                ),
              ),
            ),
          ),
          if (slow)
            Positioned(
              left: 12,
              right: 12,
              top: 100,
              child: Material(
                color: paper,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('입체 지도 연결이 원활하지 않아요.'),
                      TextButton(
                        onPressed: widget.onFallback,
                        child: const Text('기본 지도로 보기'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          if (!slow)
            Positioned(
              left: 12,
              bottom: bottom + 33,
              child: ActionChip(
                label: const Text('기본 지도'),
                avatar: const Icon(Icons.layers_outlined, size: 16),
                onPressed: widget.onFallback,
              ),
            ),
        ],
      );
    },
  );
}

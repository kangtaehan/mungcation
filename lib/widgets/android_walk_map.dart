import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import '../core/korea.dart';
import '../core/ui.dart';
import '../models/walk_data.dart';
import '../services/android_map_configuration.dart';
import '../services/dog_navigation.dart';
import '../services/source_link.dart';
import 'map_explorer_layout.dart';
import 'map_place_groups.dart';
import 'map_camera_focus.dart';
import 'map_path_data.dart';

class TrackOverlays {
  final List<List<GeoSample>> segments;
  final List<GeoSample> footprints;
  const TrackOverlays(this.segments, this.footprints);
}

TrackOverlays trackOverlays(List<GeoSample> samples) {
  final segments = <List<GeoSample>>[], paws = <GeoSample>[];
  var current = <GeoSample>[];
  GeoSample? lastPaw;
  for (final point in samples) {
    if (!point.valid || point.breakBefore) {
      if (current.isNotEmpty) segments.add(current);
      current = [];
      lastPaw = null;
    }
    if (!point.valid) continue;
    current.add(point);
    if (lastPaw == null || distanceBetween(lastPaw, point) >= 20) {
      paws.add(point);
      lastPaw = point;
    }
  }
  if (current.isNotEmpty) segments.add(current);
  return TrackOverlays(
    segments,
    paws.length > 400 ? paws.sublist(paws.length - 400) : paws,
  );
}

List<GeoSample> spacedRoutePaws(
  List<GeoSample> samples, {
  double spacing = 80,
  int limit = 120,
}) {
  final valid = samples.where((sample) => sample.valid).toList();
  if (valid.isEmpty) return const [];
  final paws = <GeoSample>[valid.first];
  var last = valid.first;
  for (final sample in valid.skip(1)) {
    if (distanceBetween(last, sample) < spacing) continue;
    paws.add(sample);
    last = sample;
    if (paws.length >= limit) break;
  }
  return paws;
}

class AndroidWalkMap extends StatefulWidget {
  final List<GeoSample> samples, route;
  final List<PlaceInfo> places;
  final Map<String, String> placeLabels;
  final GeoSample? current;
  final ValueChanged<String>? onPlace;
  final int centerRequest;
  final int focusRequest;
  final bool fit;
  final bool focusPlaces;
  final bool navigationActive;
  final String? navigationLabel;
  final bool showBadge;
  final Color routeColor;
  final AndroidMapConfiguration? configuration;
  final TileProvider? tileProvider;
  final http.Client? tileClient;
  const AndroidWalkMap({
    super.key,
    this.samples = const [],
    this.route = const [],
    this.places = const [],
    this.placeLabels = const {},
    this.current,
    this.onPlace,
    this.centerRequest = 0,
    this.focusRequest = 0,
    this.fit = false,
    this.focusPlaces = false,
    this.navigationActive = false,
    this.navigationLabel,
    this.showBadge = true,
    this.routeColor = const Color(0xFF28734E),
    this.configuration,
    this.tileProvider,
    this.tileClient,
  });
  @override
  State<AndroidWalkMap> createState() => _AndroidWalkMapState();
}

class _AndroidWalkMapState extends State<AndroidWalkMap>
    with SingleTickerProviderStateMixin {
  static const nearbyZoom = 17.0;
  static final koreaMapBounds = LatLngBounds(
    const LatLng(koreaSouth, koreaWest),
    const LatLng(koreaNorth, koreaEast),
  );
  final controller = MapController();
  late final AndroidMapConfiguration configuration =
      widget.configuration ?? AndroidMapConfiguration.instance;
  bool ready = false;
  String? failedTiles;
  int retry = 0;
  Size viewport = Size.zero;
  bool focusQueued = false;
  bool following = true;
  DogNavigationHeading heading = DogNavigationHeading();
  late final AnimationController cameraMotion;
  VoidCallback? cameraTick;

  TrackOverlays? _overlays;
  List<GeoSample>? _routePaws;
  List<Polyline>? _polylines;
  MapOptions? _options;

  List<Polyline> paths(TrackOverlays overlays) => _polylines ??= [
    for (final segment in overlays.segments.where((s) => s.length > 1))
      Polyline(
        points: segment.map(point).toList(),
        color: forest,
        strokeWidth: 5,
      ),
    if (widget.route.length > 1) ...[
      Polyline(
        points: widget.route.where((p) => p.valid).map(point).toList(),
        color: const Color(0xFFFFF1D2),
        strokeWidth: 9,
      ),
      Polyline(
        points: widget.route.where((p) => p.valid).map(point).toList(),
        color: widget.routeColor,
        strokeWidth: 5,
        pattern: StrokePattern.dashed(segments: [10, 4]),
      ),
    ],
  ];

  @override
  void initState() {
    super.initState();
    cameraMotion = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
    );
  }

  bool get navigating => widget.navigationActive && widget.route.length > 1;
  Offset get dogAnchor {
    final top = MapSheetInset.topOf(context).clamp(0.0, viewport.height);
    final bottom = (viewport.height - MapSheetInset.of(context)).clamp(
      top,
      viewport.height,
    );
    return Offset(viewport.width / 2, top + (bottom - top) * .7);
  }

  void followDog({bool animate = true}) {
    final current = widget.current;
    if (!ready ||
        !navigating ||
        !following ||
        viewport.isEmpty ||
        current == null ||
        !current.valid ||
        current.mocked ||
        current.accuracy > 25)
      return;
    heading.update(current);
    cameraMotion.stop();
    if (cameraTick != null) cameraMotion.removeListener(cameraTick!);
    final camera = controller.camera;
    final anchor = dogAnchor;
    final from = camera.screenOffsetToLatLng(anchor);
    final target = point(current);
    final rotation = camera.rotation;
    final turn = shortestHeadingDelta(rotation, -(heading.value ?? 0));
    void apply(double t) {
      controller.rotate(rotation + turn * t);
      controller.move(
        LatLng(
          from.latitude + (target.latitude - from.latitude) * t,
          from.longitude + (target.longitude - from.longitude) * t,
        ),
        camera.zoom + (18 - camera.zoom) * t,
        offset: anchor - Offset(viewport.width / 2, viewport.height / 2),
      );
    }

    if (!animate || MediaQuery.disableAnimationsOf(context)) {
      apply(1);
    } else {
      cameraTick = () =>
          apply(Curves.easeOutCubic.transform(cameraMotion.value));
      cameraMotion.addListener(cameraTick!);
      cameraMotion.forward(from: 0);
    }
  }

  void stopFollowing() {
    if (!navigating || !following) return;
    cameraMotion.stop();
    setState(() => following = false);
  }

  MapCameraFrame? frame({bool center = false, bool search = false}) =>
      mapCameraFrame(
        viewport: viewport,
        obscured: EdgeInsets.only(
          top: MapSheetInset.topOf(context),
          bottom: MapSheetInset.of(context),
        ),
        current: widget.current,
        places: center
            ? const []
            : widget.places.map((p) => p.location).toList(),
        route: center || search ? const [] : widget.route,
        samples: center || search ? const [] : widget.samples,
        focusPlaces: !center && widget.focusPlaces,
        overview: !center && widget.fit,
      );

  void queueFocus() {
    if (!ready || focusQueued) return;
    focusQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      focusQueued = false;
      if (mounted) fit();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MapSheetInset.of(context);
    MapSheetInset.topOf(context);
    queueFocus();
  }

  LatLng point(GeoSample p) => LatLng(p.latitude, p.longitude);
  bool inMapBounds(GeoSample p) =>
      p.valid && isInKorea(p.latitude, p.longitude);
  List<LatLng> get boundsPoints => widget.route.isNotEmpty
      ? widget.route.where(inMapBounds).map(point).toList()
      : widget.samples.isNotEmpty
      ? widget.samples.where(inMapBounds).map(point).toList()
      : [
          if (widget.current != null && inMapBounds(widget.current!))
            point(widget.current!),
          ...widget.places
              .where((p) => inMapBounds(p.location))
              .map((p) => point(p.location)),
        ];
  void fit({bool center = false, bool search = false}) {
    if (!ready || !mounted) return;
    if (navigating && following && !search) {
      followDog();
      return;
    }
    cameraMotion.stop();
    controller.rotate(0);
    final target = frame(center: center, search: search);
    if (target != null) {
      controller.fitCamera(
        CameraFit.bounds(
          bounds: LatLngBounds(
            LatLng(target.south, target.west),
            LatLng(target.north, target.east),
          ),
          padding: target.padding,
          maxZoom: 19,
        ),
      );
    }
  }

  void zoom(double change) {
    if (!ready) return;
    stopFollowing();
    controller.move(
      controller.camera.center,
      (controller.camera.zoom + change).clamp(3, 19).toDouble(),
    );
  }

  @override
  void didUpdateWidget(AndroidWalkMap old) {
    super.didUpdateWidget(old);
    final trackChanged = !sameMapPath(old.samples, widget.samples);
    final routeChanged = !sameMapPath(old.route, widget.route);
    if (trackChanged) _overlays = null;
    if (routeChanged) _routePaws = null;
    if (trackChanged || routeChanged || old.routeColor != widget.routeColor)
      _polylines = null;
    if (old.navigationActive != widget.navigationActive) {
      cameraMotion.stop();
      heading = DogNavigationHeading();
      following = true;
      fit();
      return;
    }
    if (navigating) {
      if (old.focusRequest != widget.focusRequest) {
        following = false;
        fit(search: true);
        return;
      }
      final recenter = old.centerRequest != widget.centerRequest;
      if (recenter) following = true;
      if (recenter ||
          !sameCameraPoints(
            [if (old.current != null) old.current!],
            [if (widget.current != null) widget.current!],
          ) ||
          old.current?.accuracy != widget.current?.accuracy ||
          old.current?.mocked != widget.current?.mocked)
        followDog();
      return;
    }
    if (old.centerRequest != widget.centerRequest)
      fit(center: true);
    else if ((!sameCameraPoints(old.route, widget.route) &&
            widget.route.isNotEmpty) ||
        old.focusPlaces != widget.focusPlaces ||
        old.focusRequest != widget.focusRequest ||
        !sameCameraPoints(
          old.places.map((p) => p.location).toList(),
          widget.places.map((p) => p.location).toList(),
        ))
      fit();
    else if (old.current == null && widget.current != null)
      fit(center: true);
  }

  @override
  void dispose() {
    cameraMotion.dispose();
    controller.dispose();
    super.dispose();
  }

  Future<void> open(String url) async {
    try {
      await openSourceLink(url);
    } catch (_) {
      if (mounted) feedback(context, '링크를 열지 못했어요.');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: configuration,
    builder: (context, _) {
      if (configuration.enforceVWorld && !configuration.canDisplayVWorld)
        return ColoredBox(
          color: paper,
          child: Center(
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.map_outlined, color: forest),
                    const SizedBox(height: 8),
                    const Text(
                      '브이월드 연결 설정이 필요해요.',
                      textAlign: TextAlign.center,
                    ),
                    const Text('다른 지도로 전환하지 않아요.', textAlign: TextAlign.center),
                    TextButton(
                      onPressed: configuration.load,
                      child: const Text('재시도'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      final generation = retry;
      final config = configuration.value,
          overlays = _overlays ??= trackOverlays(widget.samples),
          routePaws = _routePaws ??= spacedRoutePaws(widget.route),
          points = boundsPoints;
      final start = widget.current != null && inMapBounds(widget.current!)
          ? point(widget.current!)
          : points.isNotEmpty
          ? points.first
          : const LatLng(36.4, 127.8);
      return LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest;
          if (size != viewport) {
            viewport = size;
            queueFocus();
          }
          final initialFrame = _options == null ? frame() : null;
          final markerWidth = (constraints.maxWidth - 32).clamp(80.0, 220.0);
          return Stack(
            children: [
              FlutterMap(
                mapController: controller,
                options: _options ??= MapOptions(
                  initialCenter: start,
                  initialZoom:
                      widget.current != null && inMapBounds(widget.current!)
                      ? nearbyZoom
                      : points.isEmpty
                      ? 6
                      : 16,
                  minZoom: 6,
                  maxZoom: 19,
                  cameraConstraint: CameraConstraint.containCenter(
                    bounds: koreaMapBounds,
                  ),
                  initialCameraFit: initialFrame != null
                      ? CameraFit.bounds(
                          bounds: LatLngBounds(
                            LatLng(initialFrame.south, initialFrame.west),
                            LatLng(initialFrame.north, initialFrame.east),
                          ),
                          padding: initialFrame.padding,
                          maxZoom: 19,
                        )
                      : null,
                  onMapReady: () {
                    ready = true;
                    fit();
                  },
                  onPositionChanged: (_, hasGesture) {
                    if (hasGesture) stopFollowing();
                  },
                ),
                children: [
                  _BasemapTiles(
                    key: ValueKey('${config.tiles}-$retry'),
                    endpoints: config,
                    tileProvider: widget.tileProvider,
                    client: widget.tileClient,
                    errorTileCallback: (tile, error, stack) {
                      if (generation != retry) return;
                      if (failedTiles != config.tiles) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (mounted &&
                              generation == retry &&
                              configuration.value.tiles == config.tiles)
                            setState(() => failedTiles = config.tiles);
                        });
                        WidgetsBinding.instance.ensureVisualUpdate();
                      }
                    },
                  ),
                  PolylineLayer(polylines: paths(overlays)),
                  Builder(
                    builder: (context) {
                      final camera = MapCamera.of(context);
                      final validPlaces = widget.places
                          .where((p) => p.location.valid)
                          .toList();
                      final groups = groupMapPlaces(
                        validPlaces,
                        validPlaces
                            .map(
                              (p) => camera.latLngToScreenOffset(
                                point(p.location),
                              ),
                            )
                            .toList(),
                        width: markerWidth + 8,
                        viewport: Offset.zero & camera.nonRotatedSize,
                        height: MediaQuery.textScalerOf(context).scale(110),
                      );
                      return MarkerLayer(
                        rotate: true,
                        markers: [
                          for (final paw in overlays.footprints)
                            Marker(
                              point: point(paw),
                              width: 20,
                              height: 20,
                              child: const IgnorePointer(
                                child: Icon(
                                  Icons.pets,
                                  size: 17,
                                  color: Color(0xFFB8794E),
                                ),
                              ),
                            ),
                          for (final paw in routePaws)
                            Marker(
                              point: point(paw),
                              width: 18,
                              height: 18,
                              child: const IgnorePointer(
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Color(0xCCFFF8E9),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.pets,
                                    size: 12,
                                    color: forest,
                                  ),
                                ),
                              ),
                            ),
                          if (widget.current?.valid == true)
                            Marker(
                              point: point(widget.current!),
                              width: navigating ? 64 : 48,
                              height: navigating ? 64 : 48,
                              child: Semantics(
                                label: navigating
                                    ? '산책 중인 강아지 위치'
                                    : '마지막으로 받은 위치',
                                child: TweenAnimationBuilder<double>(
                                  key: ValueKey(widget.current!.time),
                                  tween: Tween(begin: .82, end: 1),
                                  duration: navigating
                                      ? Duration.zero
                                      : const Duration(milliseconds: 550),
                                  curve: Curves.elasticOut,
                                  builder: (context, scale, child) =>
                                      Transform.scale(
                                        scale: scale,
                                        child: child,
                                      ),
                                  child: DecoratedBox(
                                    key: navigating
                                        ? const ValueKey('navigation-dog')
                                        : null,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFFFF4D8),
                                      shape: BoxShape.circle,
                                      border: Border.fromBorderSide(
                                        BorderSide(
                                          color: Colors.white,
                                          width: 3,
                                        ),
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Color(0x66205C40),
                                          offset: Offset(3, 4),
                                        ),
                                      ],
                                    ),
                                    child: CustomPaint(
                                      painter: PixelDogMarkerPainter(
                                        rear: navigating,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          for (final group in groups)
                            if (group.members.length > 1)
                              Marker(
                                point: point(group.members.first.location),
                                width: 112,
                                height: 52,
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
                                Marker(
                                  point: point(place.location),
                                  width: markerWidth,
                                  height: PixelPlaceMarker.heightFor(
                                    context,
                                    place,
                                    widget.placeLabels[place.id],
                                    markerWidth,
                                  ),
                                  alignment: Alignment.bottomCenter,
                                  child: GestureDetector(
                                    onTap: () => widget.onPlace?.call(place.id),
                                    child: Semantics(
                                      label:
                                          '${place.displayName}, ${place.rewardEligible ? '공원 방문 최대 30포인트' : '장소 상세'}',
                                      button: true,
                                      child: PixelPlaceMarker(
                                        place: place,
                                        width: markerWidth,
                                        subtitle: widget.placeLabels[place.id],
                                      ),
                                    ),
                                  ),
                                ),
                        ],
                      );
                    },
                  ),
                ],
              ),
              if (widget.showBadge)
                const Positioned(
                  top: 12,
                  left: 12,
                  child: IgnorePointer(child: MungcationMapBadge()),
                ),
              Positioned(
                top: MapSheetInset.topOf(context) + 12,
                right: 12,
                child: PixelMapControls(
                  onZoomIn: () => zoom(1),
                  onZoomOut: () => zoom(-1),
                  onCenter: () {
                    if (navigating) setState(() => following = true);
                    fit(center: widget.current?.valid == true);
                  },
                ),
              ),
              if (navigating)
                if (failedTiles != config.tiles &&
                    widget.navigationLabel != null &&
                    size.height -
                            MapSheetInset.topOf(context) -
                            MapSheetInset.of(context) >
                        200)
                  Positioned(
                    top: MapSheetInset.topOf(context) + 12,
                    left: 12,
                    right: 76,
                    child: IgnorePointer(
                      child: Material(
                        color: paper,
                        elevation: 2,
                        borderRadius: BorderRadius.circular(16),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(
                            widget.navigationLabel!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: forest,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              if (navigating)
                Positioned(
                  left: 12,
                  bottom: MapSheetInset.of(context) + 40,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: (size.width - 24).clamp(0, 260),
                    ),
                    child: FilledButton.icon(
                      onPressed: () {
                        if (following) {
                          stopFollowing();
                        } else {
                          setState(() => following = true);
                          followDog();
                        }
                      },
                      icon: Icon(
                        following
                            ? Icons.explore_outlined
                            : Icons.pets_outlined,
                      ),
                      label: Text(following ? '지도 둘러보기' : '강아지 따라가기'),
                    ),
                  ),
                ),
              if (failedTiles == config.tiles)
                Positioned(
                  top: widget.showBadge ? 0 : 185,
                  left: 0,
                  right: 72,
                  child: Material(
                    color: const Color(0xFFFFF4DF),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              config.isVWorld
                                  ? '브이월드 연결에 실패했어요. 재시도해 주세요.'
                                  : '지도 타일을 불러오지 못했어요.',
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(() {
                              failedTiles = null;
                              retry++;
                            }),
                            child: const Text('재시도'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Positioned(
                bottom: MapSheetInset.of(context) + 6,
                left: widget.showBadge ? 0 : 16,
                right: widget.showBadge ? 0 : 72,
                child: Material(
                  color: Colors.white.withValues(alpha: .95),
                  child: Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 10,
                    children: [
                      InkWell(
                        onTap: () => open(config.attributionUrl),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: 7,
                            horizontal: 3,
                          ),
                          child: Text(
                            config.attribution,
                            style: const TextStyle(fontSize: 10, color: ink),
                          ),
                        ),
                      ),
                      if (!config.isVWorld &&
                          Uri.tryParse(config.tiles)?.host ==
                              'tile.openstreetmap.org')
                        InkWell(
                          onTap: () =>
                              open('https://www.openstreetmap.org/fixthemap'),
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: 7,
                              horizontal: 3,
                            ),
                            child: Text(
                              '지도 수정 안내',
                              style: TextStyle(fontSize: 10, color: ink),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      );
    },
  );
}

/// Keep a single network client per layer; TileLayer owns its disposal.
class _BasemapTiles extends StatefulWidget {
  final AndroidMapEndpoints endpoints;
  final TileProvider? tileProvider;
  final http.Client? client;
  final ErrorTileCallBack errorTileCallback;
  const _BasemapTiles({
    super.key,
    required this.endpoints,
    this.tileProvider,
    this.client,
    required this.errorTileCallback,
  });
  @override
  State<_BasemapTiles> createState() => _BasemapTilesState();
}

class _BasemapTilesState extends State<_BasemapTiles> {
  late final TileProvider provider =
      widget.tileProvider ??
      NetworkTileProvider(
        httpClient: widget.client,
        cachingProvider: widget.endpoints.cacheTilesOnDisk
            ? BuiltInMapCachingProvider.getOrCreateInstance(
                maxCacheSize: 64 * 1024 * 1024,
              )
            : const DisabledMapCachingProvider(),
      );
  @override
  Widget build(BuildContext context) => TileLayer(
    urlTemplate: widget.endpoints.tiles,
    userAgentPackageName: 'com.mungcation.mungcation',
    maxNativeZoom: 19,
    tileProvider: provider,
    keepBuffer: 0,
    panBuffer: 0,
    errorTileCallback: widget.errorTileCallback,
  );
}

enum PixelPlaceKind {
  memory,
  park,
  cafe,
  hospital,
  stay,
  restaurant,
  civic,
  shopping,
  pet,
}

PixelPlaceKind pixelPlaceKind(PlaceInfo place) {
  final explicit = switch (place.category) {
    'memory' => PixelPlaceKind.memory,
    'park' => PixelPlaceKind.park,
    'cafe' => PixelPlaceKind.cafe,
    'restaurant' => PixelPlaceKind.restaurant,
    'civic' => PixelPlaceKind.civic,
    'shopping' => PixelPlaceKind.shopping,
    'hospital' => PixelPlaceKind.hospital,
    _ => null,
  };
  if (explicit != null) return explicit;
  final value = '${place.category} ${place.displayName}'.toLowerCase();
  if (place.rewardEligible || value.contains('공원') || value.contains('park')) {
    return PixelPlaceKind.park;
  }
  if (value.contains('병원') || value.contains('동물') || value.contains('vet')) {
    return PixelPlaceKind.hospital;
  }
  if (value.contains('숙소') ||
      value.contains('호텔') ||
      value.contains('펜션') ||
      value.contains('stay')) {
    return PixelPlaceKind.stay;
  }
  if (value.contains('카페') || value.contains('cafe')) {
    return PixelPlaceKind.cafe;
  }
  if (value.contains('식당') ||
      value.contains('음식') ||
      value.contains('restaurant')) {
    return PixelPlaceKind.restaurant;
  }
  return PixelPlaceKind.pet;
}

class PixelPlaceMarker extends StatelessWidget {
  final PlaceInfo place;
  final String? subtitle;
  final double width;
  const PixelPlaceMarker({
    super.key,
    required this.place,
    this.subtitle,
    this.width = 178,
  });
  static const nameStyle = TextStyle(
    fontSize: 12,
    height: 1.25,
    fontWeight: FontWeight.w600,
  );
  static const subtitleStyle = TextStyle(
    fontSize: 9,
    height: 1.25,
    color: Color(0xFF5F625E),
    fontWeight: FontWeight.w700,
  );

  static String labelFor(PlaceInfo place) =>
      place.rewardEligible ? '${place.displayName} · +30P' : place.displayName;

  static double heightFor(
    BuildContext context,
    PlaceInfo place,
    String? subtitle,
    double width,
  ) {
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: DefaultTextStyle.of(context).style.merge(style),
        ),
        textDirection: Directionality.of(context),
        textAlign: TextAlign.center,
        textScaler: MediaQuery.textScalerOf(context),
        locale: Localizations.maybeLocaleOf(context),
      )..layout(maxWidth: width - 16);
      final height = painter.height;
      painter.dispose();
      return height;
    }

    final detail = place.mapSubtitle(subtitle);
    return measure(labelFor(place), nameStyle) +
        (detail == null ? 0 : measure(detail, subtitleStyle)) +
        45;
  }

  @override
  Widget build(BuildContext context) {
    final kind = pixelPlaceKind(place);
    final detail = place.mapSubtitle(subtitle);
    final (icon, color) = switch (kind) {
      PixelPlaceKind.memory => (Icons.photo_camera_outlined, forest),
      PixelPlaceKind.park => (Icons.park, const Color(0xFF28734E)),
      PixelPlaceKind.cafe => (Icons.local_cafe, const Color(0xFFB8794E)),
      PixelPlaceKind.hospital => (
        Icons.local_hospital,
        const Color(0xFFD65F5F),
      ),
      PixelPlaceKind.stay => (Icons.bed, const Color(0xFF6B6FA9)),
      PixelPlaceKind.restaurant => (Icons.restaurant, const Color(0xFFD8893B)),
      PixelPlaceKind.civic => (
        Icons.account_balance_outlined,
        const Color(0xFF6B6FA9),
      ),
      PixelPlaceKind.shopping => (
        Icons.shopping_cart_outlined,
        const Color(0xFF9A6848),
      ),
      PixelPlaceKind.pet => (Icons.pets, forest),
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: width,
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: color.withValues(alpha: .15)),
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .07),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                labelFor(place),
                softWrap: true,
                textAlign: TextAlign.center,
                style: nameStyle.copyWith(color: color),
              ),
              if (detail != null)
                Text(
                  detail,
                  softWrap: true,
                  textAlign: TextAlign.center,
                  style: subtitleStyle,
                ),
            ],
          ),
        ),
        Container(
          width: 31,
          height: 31,
          decoration: BoxDecoration(
            color: color,
            border: Border.all(color: Colors.white, width: 3),
            shape: BoxShape.circle,
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 6,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Icon(
            place.category != 'memory' && place.admission?.isAllowed == true
                ? Icons.pets
                : place.isEphemeral
                ? Icons.place_outlined
                : icon,
            color: Colors.white,
            size: 18,
          ),
        ),
      ],
    );
  }
}

class MungcationMapBadge extends StatelessWidget {
  const MungcationMapBadge({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xF2FFFFFF),
      borderRadius: BorderRadius.circular(20),
      boxShadow: const [
        BoxShadow(
          color: Color(0x22000000),
          blurRadius: 10,
          offset: Offset(0, 3),
        ),
      ],
    ),
    child: const Padding(
      padding: EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.pets, size: 16, color: forest),
          SizedBox(width: 5),
          Text(
            '멍케이션 지도',
            style: TextStyle(
              color: forest,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    ),
  );
}

class PixelMapControls extends StatelessWidget {
  final VoidCallback onZoomIn, onZoomOut, onCenter;
  const PixelMapControls({
    super.key,
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onCenter,
  });

  @override
  Widget build(BuildContext context) => Column(
    children: [
      PixelMapButton(tooltip: '확대', icon: Icons.add, onPressed: onZoomIn),
      const SizedBox(height: 7),
      PixelMapButton(tooltip: '축소', icon: Icons.remove, onPressed: onZoomOut),
      const SizedBox(height: 7),
      PixelMapButton(
        tooltip: '현재 위치로 이동',
        icon: Icons.my_location_rounded,
        onPressed: onCenter,
      ),
    ],
  );
}

class PixelMapButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  const PixelMapButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xF5FFFFFF),
    shape: const CircleBorder(),
    elevation: 1,
    shadowColor: const Color(0x18000000),
    child: IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
      icon: Icon(icon, color: forest, size: 21),
    ),
  );
}

class PixelDogMarkerPainter extends CustomPainter {
  final bool rear;
  const PixelDogMarkerPainter({this.rear = false});

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.shortestSide / 8;
    final dark = Paint()..color = const Color(0xFF3D2B22);
    final fur = Paint()..color = const Color(0xFFC77A43);
    final cream = Paint()..color = const Color(0xFFFFD59B);
    void block(double x, double y, double w, double h, Paint paint) => canvas
        .drawRect(Rect.fromLTWH(x * unit, y * unit, w * unit, h * unit), paint);
    if (rear) {
      block(2, 1, 4, 3, dark);
      block(1, 1, 1, 3, dark);
      block(6, 1, 1, 3, dark);
      block(2, 1, 4, 3, fur);
      block(2, 4, 4, 2, dark);
      block(2.5, 4, 3, 2, fur);
      block(2, 6, 1, 1, dark);
      block(5, 6, 1, 1, dark);
      block(3.5, 4, 1, 2, cream);
      return;
    }
    block(2, 2, 4, 4, dark);
    block(1, 2, 2, 3, dark);
    block(5, 2, 2, 3, dark);
    block(2.5, 2.5, 3, 3, fur);
    block(2.5, 4.5, 2, 1, cream);
    block(3, 3, .7, .7, dark);
    block(4.6, 3, .7, .7, dark);
    block(3.8, 4.1, .7, .7, dark);
  }

  @override
  bool shouldRepaint(covariant PixelDogMarkerPainter oldDelegate) =>
      oldDelegate.rear != rear;
}

class PixelMapTexturePainter extends CustomPainter {
  const PixelMapTexturePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x11205C40)
      ..strokeWidth = 1;
    const step = 12.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

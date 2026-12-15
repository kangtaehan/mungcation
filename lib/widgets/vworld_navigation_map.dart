import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import '../core/ui.dart';
import '../models/walk_data.dart';
import '../services/android_map_configuration.dart';
import '../services/dog_navigation.dart';
import 'map_path_data.dart';
import '../services/vworld_navigation_style.dart';
import '../services/source_link.dart';
import 'android_walk_map.dart' show PixelDogMarkerPainter;
import 'map_explorer_layout.dart';

/// Native 3D camera over VWorld. SDK failure never changes the map provider.
class VWorldNavigationMap extends StatefulWidget {
  final AndroidMapEndpoints endpoints;
  final GeoSample? current;
  final List<GeoSample> samples, route;
  final String? instruction;
  final Color routeColor;
  final VoidCallback onFlat;
  final int centerRequest;
  const VWorldNavigationMap({
    super.key,
    required this.endpoints,
    required this.current,
    required this.samples,
    required this.route,
    required this.onFlat,
    this.instruction,
    this.centerRequest = 0,
    this.routeColor = forest,
  });
  @override
  State<VWorldNavigationMap> createState() => _VWorldNavigationMapState();
}

class _VWorldNavigationMapState extends State<VWorldNavigationMap> {
  ml.MapLibreMapController? controller;
  final heading = DogNavigationHeading();
  bool ready = false, failed = false, following = true;
  bool syncing = false,
      dirty = false,
      projecting = false,
      projectionDirty = false;
  int generation = 0;
  Timer? timeout;
  Size viewport = Size.zero;
  EdgeInsets insets = EdgeInsets.zero;
  final dog = ValueNotifier<Offset?>(null);
  Offset? pointer;
  Widget? _nativeMap;
  bool _routeDirty = true,
      _trackDirty = true,
      _cameraDirty = true,
      _insetsDirty = true;
  bool _routeStyleDirty = false;
  ml.LatLng point(GeoSample p) => ml.LatLng(p.latitude, p.longitude);

  @override
  void initState() {
    super.initState();
    ml.MapLibreMap.useHybridComposition = true;
    startTimeout();
  }

  void startTimeout() {
    timeout?.cancel();
    timeout = Timer(const Duration(seconds: 15), () {
      if (mounted && !ready) setState(() => failed = true);
    });
  }

  Future<void> loaded() async {
    final map = controller, request = generation;
    if (map == null) return;
    try {
      for (final id in ['route', 'track']) {
        await map.addGeoJsonSource(id, mapPathData(const []));
        await map.addLineLayer(
          id,
          id,
          ml.LineLayerProperties(
            lineColor: id == 'route'
                ? '#${widget.routeColor.toARGB32().toRadixString(16).substring(2)}'
                : '#B8794E',
            lineWidth: id == 'route' ? 6 : 4,
            lineCap: 'round',
            lineJoin: 'round',
          ),
          enableInteraction: false,
        );
      }
      if (!mounted || request != generation) return;
      timeout?.cancel();
      setState(() {
        ready = true;
        failed = false;
      });
      await sync();
    } catch (_) {
      if (mounted && request == generation) setState(() => failed = true);
    }
  }

  Future<void> project() async {
    projectionDirty = true;
    if (!ready || projecting) return;
    projecting = true;
    final map = controller, request = generation;
    try {
      while (projectionDirty &&
          mounted &&
          map != null &&
          request == generation) {
        projectionDirty = false;
        final current = widget.current;
        if (current == null || !current.valid) {
          dog.value = null;
          break;
        }
        final values = await map
            .toScreenLocationBatch([point(current)])
            .timeout(const Duration(seconds: 3));
        if (!mounted || request != generation) return;
        if (projectionDirty) continue;
        final ratio = defaultTargetPlatform == TargetPlatform.android
            ? MediaQuery.devicePixelRatioOf(context)
            : 1.0;
        final p = values.single;
        dog.value = p.x.isFinite && p.y.isFinite
            ? Offset(p.x / ratio, p.y / ratio)
            : null;
      }
    } catch (_) {
      if (mounted && request == generation) dog.value = null;
    } finally {
      if (request == generation) projecting = false;
    }
  }

  Future<void> sync() async {
    dirty = true;
    if (!ready || syncing) return;
    syncing = true;
    final map = controller, request = generation;
    try {
      while (dirty && mounted && map != null && request == generation) {
        dirty = false;
        if (_routeDirty) {
          _routeDirty = false;
          await map.setGeoJsonSource('route', mapPathData(widget.route));
        }
        if (_routeStyleDirty) {
          _routeStyleDirty = false;
          await map.setLayerProperties(
            'route',
            ml.LineLayerProperties(
              lineColor:
                  '#${widget.routeColor.toARGB32().toRadixString(16).substring(2)}',
            ),
          );
        }
        if (_trackDirty) {
          _trackDirty = false;
          await map.setGeoJsonSource('track', mapPathData(widget.samples));
        }
        if (!mounted || request != generation) return;
        if (_insetsDirty) {
          _insetsDirty = false;
          await map.updateContentInsets(insets);
        }
        final current = widget.current;
        final moveCamera = _cameraDirty;
        _cameraDirty = false;
        if (moveCamera &&
            following &&
            current != null &&
            current.valid &&
            !current.mocked &&
            current.accuracy <= 25) {
          heading.update(current);
          await map.animateCamera(
            ml.CameraUpdate.newCameraPosition(
              ml.CameraPosition(
                target: point(current),
                zoom: 18,
                tilt: 50,
                bearing: heading.value ?? 0,
              ),
            ),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 400),
          );
        }
        await project();
      }
    } catch (_) {
      if (mounted && request == generation) setState(() => failed = true);
    } finally {
      if (request == generation) syncing = false;
    }
  }

  @override
  void didUpdateWidget(VWorldNavigationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.endpoints.tiles != widget.endpoints.tiles) {
      retry();
      return;
    }
    _routeDirty |= !sameMapPath(oldWidget.route, widget.route);
    _trackDirty |= !sameMapPath(oldWidget.samples, widget.samples);
    _routeStyleDirty |= oldWidget.routeColor != widget.routeColor;
    final previous = oldWidget.current, current = widget.current;
    final fixChanged =
        previous?.latitude != current?.latitude ||
        previous?.longitude != current?.longitude ||
        previous?.mocked != current?.mocked ||
        ((previous?.accuracy ?? double.infinity) > 25) !=
            ((current?.accuracy ?? double.infinity) > 25);
    if (!identical(previous, current) && current != null)
      heading.update(current);
    _cameraDirty |= fixChanged;
    if (oldWidget.centerRequest != widget.centerRequest) {
      following = true;
      _cameraDirty = true;
    }
    if (_routeDirty || _trackDirty || _routeStyleDirty || _cameraDirty) sync();
  }

  @override
  void dispose() {
    timeout?.cancel();
    generation++;
    dog.dispose();
    super.dispose();
  }

  void retry() {
    setState(() {
      generation++;
      ready = false;
      failed = false;
      controller = null;
      syncing = projecting = dirty = projectionDirty = false;
      _routeDirty = _trackDirty = _cameraDirty = _insetsDirty = true;
      _routeStyleDirty = false;
      _nativeMap = null;
      dog.value = null;
    });
    startTimeout();
  }

  Widget nativeMap() {
    final request = generation;
    final current = widget.current;
    return _nativeMap ??= ml.MapLibreMap(
      key: ValueKey(generation),
      styleString: jsonEncode(vworldNavigationStyle(widget.endpoints)),
      initialCameraPosition: ml.CameraPosition(
        target: current != null && current.valid
            ? point(current)
            : const ml.LatLng(37.44, 129.16),
        zoom: 18,
        tilt: 50,
      ),
      trackCameraPosition: true,
      compassEnabled: false,
      annotationOrder: const [],
      minMaxZoomPreference: const ml.MinMaxZoomPreference(6, 19),
      onMapCreated: (value) {
        if (mounted && request == generation) controller = value;
      },
      onStyleLoadedCallback: () {
        if (request == generation) loaded();
      },
      onCameraMove: (_) {
        if (request == generation) project();
      },
      onCameraIdle: () {
        if (request == generation) project();
      },
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final top = MapSheetInset.topOf(context).clamp(0.0, box.maxHeight);
      final bottom = MapSheetInset.of(context).clamp(0.0, box.maxHeight - top);
      final visible = math.max(0.0, box.maxHeight - top - bottom);
      final nextInsets = EdgeInsets.only(
        top: top + visible * .4,
        bottom: bottom,
      );
      if (viewport != box.biggest || nextInsets != insets) {
        viewport = box.biggest;
        insets = nextInsets;
        _insetsDirty = _cameraDirty = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) sync();
        });
      }
      return ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            Listener(
              onPointerDown: (event) => pointer = event.position,
              onPointerMove: (event) {
                if (following &&
                    pointer != null &&
                    (event.position - pointer!).distance > 8) {
                  setState(() => following = false);
                }
              },
              onPointerUp: (_) => pointer = null,
              onPointerCancel: (_) => pointer = null,
              child: nativeMap(),
            ),
            ValueListenableBuilder<Offset?>(
              valueListenable: dog,
              builder: (context, p, _) => p == null
                  ? const SizedBox.shrink()
                  : Positioned(
                      left: p.dx - 30,
                      top: p.dy - 30,
                      child: IgnorePointer(
                        child: Semantics(
                          label: '3D 지도 위 강아지 위치',
                          child: SizedBox(
                            width: 60,
                            height: 60,
                            child: CustomPaint(
                              painter: PixelDogMarkerPainter(rear: true),
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
            Positioned(
              top: top + 8,
              right: 8,
              child: IconButton.filledTonal(
                tooltip: '평면 지도 보기',
                onPressed: widget.onFlat,
                icon: const Icon(Icons.map_outlined),
              ),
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
                      child: Text(
                        widget.instruction!,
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
            Positioned(
              bottom: bottom + 36,
              left: 12,
              right: 12,
              child: Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: () {
                    setState(() => following = !following);
                    _cameraDirty = true;
                    sync();
                  },
                  icon: Icon(
                    following ? Icons.explore_outlined : Icons.pets_outlined,
                  ),
                  label: Text(following ? '지도 둘러보기' : '강아지 따라가기'),
                ),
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
                        await openSourceLink(widget.endpoints.attributionUrl);
                      } catch (_) {}
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(6),
                      child: Text(
                        widget.endpoints.attribution,
                        style: const TextStyle(fontSize: 10),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            if (failed)
              Positioned.fill(
                child: ColoredBox(
                  color: paper,
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            '브이월드 3D 보기를 열지 못했어요. 다른 지도로 전환하지 않아요.',
                            textAlign: TextAlign.center,
                          ),
                          TextButton(
                            onPressed: retry,
                            child: const Text('브이월드 재시도'),
                          ),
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

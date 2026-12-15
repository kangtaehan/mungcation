import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'garden_map_style.dart';
import 'vworld_scene_driver.dart';
import '../widgets/map_tilt_gesture.dart';

/// Native map operations are isolated so camera/projection tests need no GPU.
abstract interface class GardenMapPort {
  Future<void> path(String id, Map<String, dynamic> data, String color);
  Future<void> camera(
    double lat,
    double lon,
    double zoom,
    double tilt,
    double bearing,
    Duration duration,
  );
  Future<void> bounds(List<List<double>> points, Duration duration);
  Future<List<Offset>> project(List<List<double>> points);
  Future<void> zoom(bool inward);
  Future<void> cancelCamera();
  Future<void> tilt(double value, Duration duration);
}

class _NativeGardenPort implements GardenMapPort {
  final ml.MapLibreMapController map;
  final double Function() pixelRatio;
  final initialized = <String>{};
  bool? _buildingsVisible;
  _NativeGardenPort(this.map, this.pixelRatio);

  Future<void> _buildings(bool visible) async {
    if (_buildingsVisible == visible) return;
    await map.setLayerVisibility('garden-buildings', visible);
    _buildingsVisible = visible;
  }

  @override
  Future<void> path(String id, Map<String, dynamic> data, String color) async {
    if (initialized.add(id)) {
      await map.addGeoJsonSource(id, data);
      await map.addLineLayer(
        id,
        id,
        ml.LineLayerProperties(
          lineColor: color,
          lineWidth: id == 'route' ? 6 : 4,
          lineCap: 'round',
          lineJoin: 'round',
        ),
        enableInteraction: false,
      );
    } else {
      await map.setGeoJsonSource(id, data);
      await map.setLayerProperties(
        id,
        ml.LineLayerProperties(lineColor: color),
      );
    }
  }

  @override
  Future<void> camera(
    double lat,
    double lon,
    double zoom,
    double tilt,
    double bearing,
    Duration duration,
  ) async {
    await _buildings(tilt > 0);
    final update = ml.CameraUpdate.newCameraPosition(
      ml.CameraPosition(
        target: ml.LatLng(lat, lon),
        zoom: zoom,
        tilt: tilt,
        bearing: bearing,
      ),
    );
    if (duration == Duration.zero) {
      await map.moveCamera(update);
    } else {
      await map.animateCamera(update, duration: duration);
      // maplibre_gl 0.27.1 completes when movement starts (immediately on iOS).
      // Await the requested duration before beginning the second stage.
      await Future<void>.delayed(duration);
    }
  }

  @override
  Future<void> bounds(List<List<double>> points, Duration duration) async {
    await _buildings(false);
    final lats = points.map((p) => p[1]), lons = points.map((p) => p[0]);
    final update = ml.CameraUpdate.newLatLngBounds(
      ml.LatLngBounds(
        southwest: ml.LatLng(lats.reduce(math.min), lons.reduce(math.min)),
        northeast: ml.LatLng(lats.reduce(math.max), lons.reduce(math.max)),
      ),
      left: 32,
      top: 32,
      right: 32,
      bottom: 32,
    );
    if (duration == Duration.zero) {
      await map.moveCamera(update);
    } else {
      await map.animateCamera(update, duration: duration);
    }
  }

  @override
  Future<List<Offset>> project(List<List<double>> points) async {
    final result = await map
        .toScreenLocationBatch(points.map((p) => ml.LatLng(p[1], p[0])))
        .timeout(const Duration(seconds: 3));
    final ratio = pixelRatio();
    return result.map((p) => Offset(p.x / ratio, p.y / ratio)).toList();
  }

  @override
  Future<void> zoom(bool inward) async {
    await map.animateCamera(
      inward ? ml.CameraUpdate.zoomIn() : ml.CameraUpdate.zoomOut(),
    );
  }

  @override
  Future<void> cancelCamera() async {
    final position = map.cameraPosition;
    if (position != null)
      await map.moveCamera(ml.CameraUpdate.newCameraPosition(position));
  }

  @override
  Future<void> tilt(double value, Duration duration) async {
    final p = map.cameraPosition;
    if (p != null)
      await camera(
        p.target.latitude,
        p.target.longitude,
        p.zoom,
        value,
        p.bearing,
        duration,
      );
  }
}

/// Reuses the app's bounded scene protocol and Flutter marker overlays.
/// No WebView, own GPS stream, photo tiles, keys or analytics are required.
class GardenSceneDriver implements VWorldSceneDriver {
  GardenMapPort? port;
  GardenSceneDriver({this.port});
  void Function(String)? _message;
  VoidCallback? _failed;
  Map<String, dynamic>? _state;
  Widget? _view;
  final _viewKey = UniqueKey();
  bool _disposed = false, _following = true, _flat = true;
  final _tiltGesture = MapTiltGesture();
  bool _projecting = false, _projectionDirty = false;
  int _flight = 0;
  double _ratio = 1;
  @override
  Future<void> load(
    String html,
    void Function(String) message,
    VoidCallback failed,
  ) async {
    _message = message;
    _failed = failed;
    if (port != null) _emit({'type': 'ready'});
  }

  void _emit(Map<String, dynamic> value) {
    if (!_disposed) _message?.call(jsonEncode(value));
  }

  @override
  Widget view() => _view ??= LayoutBuilder(
    builder: (context, box) {
      if (kIsWeb) {
        ml.MapLibreMap.webLibrarySource = ml.MapLibreJsSource.urls(
          scriptUrl: Uri.base
              .resolve('vendor/maplibre/maplibre-gl.mjs')
              .toString(),
          styleUrl: Uri.base
              .resolve('vendor/maplibre/maplibre-gl.css')
              .toString(),
        );
      }
      _ratio = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? MediaQuery.devicePixelRatioOf(context)
          : 1;
      ml.MapLibreMap.useHybridComposition = true;
      return Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (e) => _tiltGesture.down(e.pointer, e.localPosition),
        onPointerMove: (e) => _tiltGesture.move(e.pointer, e.localPosition),
        onPointerCancel: (e) => _tiltGesture.cancel(e.pointer),
        onPointerUp: (e) {
          _tiltGesture.move(e.pointer, e.localPosition);
          final flat = _tiltGesture.up(e.pointer);
          if (flat != null) unawaited(command(flat ? 'showFlat' : 'show3D'));
        },
        child: ml.MapLibreMap(
          key: _viewKey,
          styleString: jsonEncode(gardenMapStyle()),
          initialCameraPosition: const ml.CameraPosition(
            target: ml.LatLng(37.5165, 127.112),
            zoom: 16.5,
            tilt: 0,
          ),
          minMaxZoomPreference: const ml.MinMaxZoomPreference(6, 19),
          trackCameraPosition: true,
          compassEnabled: false,
          // Our parallel two-finger shove uses the user's requested up=flat
          // direction. Native pinch and rotation remain enabled and untouched.
          tiltGesturesEnabled: false,
          zoomGesturesEnabled: true,
          rotateGesturesEnabled: true,
          annotationOrder: const [],
          onMapCreated: (controller) {
            if (!_disposed) port = _NativeGardenPort(controller, () => _ratio);
          },
          onStyleLoadedCallback: () {
            if (!_disposed) _emit({'type': 'ready'});
          },
          onCameraMove: (_) => unawaited(_project()),
          onCameraIdle: () => unawaited(_project()),
        ),
      );
    },
  );
  Duration _duration(int ms) => _state?['reduceMotion'] == true
      ? Duration.zero
      : Duration(milliseconds: ms);
  Future<void> _camera(Map p, double tilt, double zoom, int ms) async {
    await port?.camera(
      (p['lat'] as num).toDouble(),
      (p['lon'] as num).toDouble(),
      zoom,
      tilt,
      (_state?['heading'] as num?)?.toDouble() ?? 0,
      _duration(ms),
    );
  }

  Map<String, dynamic> _paths(dynamic segments) => {
    'type': 'FeatureCollection',
    'features': [
      for (final segment in segments as List? ?? [])
        if ((segment as List).length > 1)
          {
            'type': 'Feature',
            'properties': <String, dynamic>{},
            'geometry': {'type': 'LineString', 'coordinates': segment},
          },
    ],
  };
  @override
  Future<void> update(Map<String, dynamic> state) async {
    if (_disposed || port == null) return;
    final previous = _state;
    _state = state;
    for (final kind in ['route', 'track']) {
      if (previous == null ||
          jsonEncode(previous[kind]) != jsonEncode(state[kind]) ||
          (kind == 'route' && previous['routeColor'] != state['routeColor'])) {
        await port!.path(
          kind,
          _paths(state[kind]),
          kind == 'route'
              ? state['routeColor'] as String? ?? '#205C40'
              : '#B8794E',
        );
        if (_disposed) return;
      }
    }
    final p = state['current'] as Map?;
    final center =
        previous == null || previous['centerRequest'] != state['centerRequest'];
    final focus =
        previous == null || previous['focusRequest'] != state['focusRequest'];
    final changed = jsonEncode(previous?['current']) != jsonEncode(p);
    final starting =
        state['navigation'] == true &&
        (previous?['navigation'] != true || center);
    if (center || starting) _following = true;
    if (starting && p != null) {
      final token = ++_flight;
      if (previous?['navigation'] != true) _flat = false;
      _emit({'type': 'view', 'flat': _flat});
      await _camera(p, 0, 17, 650);
      if (!_disposed && token == _flight && _following)
        await _camera(_state?['current'] as Map? ?? p, _flat ? 0 : 50, 18, 850);
    } else if (state['navigation'] == true &&
        p != null &&
        changed &&
        _following) {
      await _camera(p, _flat ? 0 : 50, 18, 400);
    } else if (state['navigation'] != true) {
      if (previous?['navigation'] == true) {
        _flight++;
        await port!.cancelCamera();
        _flat = true;
        _emit({'type': 'view', 'flat': true});
        await port!.tilt(0, _duration(500));
      }
      final selected = focus && state['focus'] is Map
          ? state['focus'] as Map
          : null;
      final route = (state['route'] as List? ?? [])
          .expand((e) => e as List)
          .map((p) => (p as List).map((v) => (v as num).toDouble()).toList())
          .toList();
      if (selected != null) {
        await _camera(selected, _flat ? 0 : 45, 17, 600);
      } else if (state['overview'] == true &&
          route.length > 1 &&
          jsonEncode(previous?['route']) != jsonEncode(state['route']) &&
          !center) {
        _flat = true;
        _emit({'type': 'view', 'flat': true});
        await port!.bounds(route, _duration(600));
      } else if (p != null && (center || (changed && _following))) {
        await _camera(p, _flat ? 0 : 45, 16.8, 600);
      }
    }
    await _project();
  }

  Future<void> _project() async {
    _projectionDirty = true;
    if (_projecting || _state == null || _disposed || port == null) return;
    _projecting = true;
    try {
      while (_projectionDirty && !_disposed) {
        _projectionDirty = false;
        final state = _state!;
        final points = [state['current'], ...state['places'] as List? ?? []];
        final valid = points.whereType<Map>().toList();
        final values = await port!.project(
          valid
              .map(
                (p) => [
                  (p['lon'] as num).toDouble(),
                  (p['lat'] as num).toDouble(),
                ],
              )
              .toList(),
        );
        if (_disposed) return;
        if (state != _state) {
          _projectionDirty = true;
          continue;
        }
        var index = 0;
        final projected = points.map((p) {
          if (p == null) return null;
          final point = values[index++];
          return point.dx.isFinite && point.dy.isFinite
              ? [point.dx, point.dy]
              : null;
        }).toList();
        _emit({
          'type': 'projection',
          'sequence': state['sequence'],
          'dog': projected.first,
          'places': projected.skip(1).toList(),
        });
      }
    } catch (_) {
      if (!_disposed) _failed?.call();
    } finally {
      _projecting = false;
    }
  }

  @override
  Future<void> command(String name) async {
    if (_disposed || port == null) return;
    if (name == 'stopFollowing') {
      _following = false;
      _flight++;
      await port!.cancelCamera();
    }
    if (name == 'zoomIn' || name == 'zoomOut') {
      _following = false;
      _flight++;
      await port!.zoom(name == 'zoomIn');
    }
    if (name == 'toggleFlat' || name == 'showFlat' || name == 'show3D') {
      _flat = name == 'toggleFlat' ? !_flat : name == 'showFlat';
      _flight++;
      _emit({'type': 'view', 'flat': _flat});
      await port!.tilt(_flat ? 0 : 45, _duration(500));
    }
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    _flight++;
    _state = null;
    _message = null;
    _failed = null;
    port = null;
  }
}

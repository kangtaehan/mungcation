import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;

class LoadingMapPlatform extends ml.MapLibrePlatform {
  @override
  Widget buildView(
    Map<String, dynamic> params,
    ml.OnPlatformViewCreatedCallback created,
    Set<Factory<OneSequenceGestureRecognizer>>? gestures,
  ) => const SizedBox();
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class ReadyMapPlatform extends LoadingMapPlatform {
  bool created = false;
  final sources = <String, Map<String, dynamic>>{};
  final images = <String>[];
  final imageBytes = <String, Uint8List>{};
  final registeredSources = <String>{};
  @override
  Future<void> addGeoJsonSource(
    String id,
    Map<String, dynamic> data, {
    String? promoteId,
  }) async {
    registeredSources.add(id);
    sources[id] = data;
  }

  @override
  Future<void> addLineLayer(
    String sourceId,
    String layerId,
    Map<String, dynamic> properties, {
    String? belowLayerId,
    String? sourceLayer,
    double? minzoom,
    double? maxzoom,
    dynamic filter,
    required bool enableInteraction,
  }) async {
    layers[layerId] = properties;
  }

  @override
  Future<void> addCircleLayer(
    String sourceId,
    String layerId,
    Map<String, dynamic> properties, {
    String? belowLayerId,
    String? sourceLayer,
    double? minzoom,
    double? maxzoom,
    dynamic filter,
    required bool enableInteraction,
  }) async {
    layers[layerId] = properties;
  }

  @override
  Future<void> addSymbolLayer(
    String sourceId,
    String layerId,
    Map<String, dynamic> properties, {
    String? belowLayerId,
    String? sourceLayer,
    double? minzoom,
    double? maxzoom,
    dynamic filter,
    required bool enableInteraction,
  }) async {
    layers[layerId] = properties;
  }

  final layers = <String, Map<String, dynamic>>{};
  math.Point<double> screen = const math.Point(300.0, 300.0);
  @override
  Future<List<math.Point>> toScreenLocationBatch(
    Iterable<ml.LatLng> points,
  ) async => [for (final _ in points) screen];
  final cameras = <ml.CameraUpdate>[];
  final cameraInsets = <EdgeInsets>[];
  @override
  Future<void> updateContentInsets(EdgeInsets insets, bool animated) async {
    cameraInsets.add(insets);
  }

  final sourcesReady = Completer<void>();
  @override
  Future<bool?> animateCamera(
    ml.CameraUpdate cameraUpdate, {
    Duration? duration,
  }) async {
    cameras.add(cameraUpdate);
    return true;
  }

  @override
  Future<void> setLayerProperties(
    String id,
    Map<String, dynamic> properties,
  ) async {
    layers[id] = properties;
  }

  @override
  Widget buildView(
    Map<String, dynamic> params,
    ml.OnPlatformViewCreatedCallback callback,
    Set<Factory<OneSequenceGestureRecognizer>>? gestures,
  ) {
    if (!created) {
      created = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => callback(1));
    }
    return const SizedBox();
  }

  @override
  Future<void> initPlatform(int id) async {}
  @override
  Future<void> addImage(
    String name,
    Uint8List bytes, [
    bool sdf = false,
  ]) async {
    images.add(name);
    imageBytes[name] = bytes;
  }

  @override
  Future<void> setGeoJsonSource(String id, Map<String, dynamic> data) async {
    sources[id] = data;
    if (id == 'current' && !sourcesReady.isCompleted) sourcesReady.complete();
  }

  @override
  Future<List> queryRenderedFeatures(
    math.Point<double> point,
    List<String> layers,
    List<Object>? filter,
  ) async => [
    {
      'properties': {'placeId': 'memory:memory'},
    },
  ];
}

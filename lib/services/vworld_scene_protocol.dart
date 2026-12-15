import 'dart:convert';
import 'dart:ui' show Offset;
import 'package:flutter/foundation.dart';
import '../core/korea.dart';
import '../models/walk_data.dart';
import '../widgets/map_path_data.dart';
import 'android_map_configuration.dart';

String? vworldSceneKey(AndroidMapEndpoints endpoints) {
  if (!endpoints.isVWorld || endpoints.usesVWorldProxy) return null;
  final match = RegExp(
    r'/req/wmts/1\.0\.0/([A-Za-z0-9-]{10,128})/',
  ).firstMatch(endpoints.tiles);
  return match?.group(1);
}

Map<String, dynamic> vworldSceneUpdate({
  required GeoSample? current,
  required List<GeoSample> samples,
  required List<GeoSample> route,
  required List<PlaceInfo> places,
  required bool navigation,
  required int sequence,
  double? heading,
  int centerRequest = 0,
  int focusRequest = 0,
  bool focusPlaces = false,
  bool overview = false,
  bool reduceMotion = false,
  String routeColor = '#205D47',
}) {
  Map<String, double>? point(GeoSample? p) =>
      p != null && p.valid && isInKorea(p.latitude, p.longitude)
      ? {'lat': p.latitude, 'lon': p.longitude}
      : null;
  List<dynamic> segments(List<GeoSample> path) =>
      (mapPathData(path)['features'] as List)
          .map((f) => f['geometry']['coordinates'])
          .toList();
  final fix = point(current);
  return {
    'sequence': sequence,
    'current': fix,
    'route': segments(route),
    'track': segments(samples),
    'places': places.map((p) => point(p.location)).toList(),
    'navigation':
        navigation && fix != null && !current!.mocked && current.accuracy <= 25,
    'heading': heading,
    'centerRequest': centerRequest,
    'focusRequest': focusRequest,
    'focus': focusPlaces && places.isNotEmpty
        ? point(places.first.location)
        : null,
    'overview': overview,
    'reduceMotion': reduceMotion,
    'routeColor': routeColor,
  };
}

class SceneProjection {
  final int sequence;
  final Offset? dog;
  final List<Offset?> places;
  const SceneProjection(this.sequence, this.dog, this.places);
  static SceneProjection? parse(String raw, int maxPlaces) {
    if (raw.length > 100000) return null;
    try {
      final data = jsonDecode(raw);
      if (data is! Map ||
          data['type'] != 'projection' ||
          data['sequence'] is! int ||
          data['sequence'] < 0 ||
          data['places'] is! List ||
          (data['places'] as List).length > maxPlaces)
        return null;
      Offset? point(dynamic p) {
        if (p == null) return null;
        if (p is! List ||
            p.length != 2 ||
            p.any((v) => v is! num || !v.isFinite || v.abs() > 1000000))
          throw const FormatException();
        return Offset((p[0] as num).toDouble(), (p[1] as num).toDouble());
      }

      return SceneProjection(data['sequence'], point(data['dog']), [
        for (final p in data['places']) point(p),
      ]);
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is SceneProjection &&
      sequence == other.sequence &&
      dog == other.dog &&
      listEquals(places, other.places);
  @override
  int get hashCode => Object.hash(sequence, dog, Object.hashAll(places));
}

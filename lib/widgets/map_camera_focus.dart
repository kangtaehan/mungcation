import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import '../models/walk_data.dart';
import '../core/korea.dart';

class MapCameraFrame {
  final double south, west, north, east;
  final EdgeInsets padding;
  const MapCameraFrame(
    this.south,
    this.west,
    this.north,
    this.east,
    this.padding,
  );
  Map<String, dynamic> toJson() => {
    'south': south,
    'west': west,
    'north': north,
    'east': east,
    'top': padding.top,
    'bottom': padding.bottom,
    'left': padding.left,
    'right': padding.right,
  };
}

bool sameCameraPoints(List<GeoSample> a, List<GeoSample> b) =>
    a.length == b.length &&
    List.generate(a.length, (i) => i).every(
      (i) => a[i].latitude == b[i].latitude && a[i].longitude == b[i].longitude,
    );

/// Initial location is a street-scale view. Explicit searches focus the first
/// result's local cluster; remote results do not zoom the whole country out.
/// Planned routes/history overviews always keep their complete geometry.
MapCameraFrame? mapCameraFrame({
  required Size viewport,
  EdgeInsets obscured = EdgeInsets.zero,
  GeoSample? current,
  List<GeoSample> places = const [],
  List<GeoSample> route = const [],
  List<GeoSample> samples = const [],
  bool focusPlaces = false,
  bool overview = false,
}) {
  bool usable(GeoSample p) => p.valid && isInKorea(p.latitude, p.longitude);
  final hasCurrent = current != null && usable(current);
  var points = route.where(usable).toList();
  if (points.isEmpty && overview) points = samples.where(usable).toList();
  if (points.isEmpty) {
    final valid = places.where(usable).toList();
    if ((focusPlaces || !hasCurrent) && valid.isNotEmpty) {
      points = valid
          .where((p) => distanceBetween(valid.first, p) <= 350)
          .toList();
    } else if (hasCurrent) {
      points = [current];
    }
  }
  if (points.isEmpty || viewport.isEmpty) return null;
  final horizontal = math.min(24.0, viewport.width / 5);
  var top = math.max(0.0, obscured.top) + 24,
      bottom = math.max(0.0, obscured.bottom) + 24;
  final budget = math.max(0.0, viewport.height - 96);
  if (top + bottom > budget) {
    final scale = budget / (top + bottom);
    top *= scale;
    bottom *= scale;
  }
  final padding = EdgeInsets.fromLTRB(horizontal, top, horizontal, bottom);
  final south = points.map((p) => p.latitude).reduce(math.min),
      north = points.map((p) => p.latitude).reduce(math.max);
  final west = points.map((p) => p.longitude).reduce(math.min),
      east = points.map((p) => p.longitude).reduce(math.max);
  final lat = (south + north) / 2, lon = (west + east) / 2;
  final width = math.max(1.0, viewport.width - padding.horizontal);
  final height = math.max(1.0, viewport.height - padding.vertical);
  final minLatitude = 400 * height / width / 111320;
  final minLongitude =
      400 / (111320 * math.cos(lat * math.pi / 180).abs().clamp(.01, 1));
  final halfLat = math.max(north - south, minLatitude) / 2;
  final halfLon = math.max(east - west, minLongitude) / 2;
  return MapCameraFrame(
    math.min(south, lat - halfLat),
    math.min(west, lon - halfLon),
    math.max(north, lat + halfLat),
    math.max(east, lon + halfLon),
    padding,
  );
}

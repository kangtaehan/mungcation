import '../models/walk_data.dart';

/// Geometry comparison ignores timestamps, but must retain pause/invalid gaps.
bool sameMapPath(List<GeoSample> a, List<GeoSample> b) {
  if (identical(a, b)) return true;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i].latitude != b[i].latitude ||
        a[i].longitude != b[i].longitude ||
        a[i].valid != b[i].valid ||
        a[i].breakBefore != b[i].breakBefore)
      return false;
  }
  return true;
}

Map<String, dynamic> mapPathData(List<GeoSample> points) {
  final features = <Map<String, dynamic>>[];
  var segment = <List<double>>[];
  void flush() {
    if (segment.length > 1)
      features.add({
        'type': 'Feature',
        'properties': <String, dynamic>{},
        'geometry': {'type': 'LineString', 'coordinates': segment},
      });
    segment = [];
  }

  for (final point in points) {
    if (!point.valid || point.breakBefore) flush();
    if (point.valid) segment.add([point.longitude, point.latitude]);
  }
  flush();
  return {'type': 'FeatureCollection', 'features': features};
}

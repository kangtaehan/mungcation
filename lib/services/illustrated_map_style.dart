import '../models/walk_data.dart';

/// OpenMapTiles geometry, with a deliberately quiet, warm mobile map palette.
/// A missing building height stays flat; no building/sidewalk data is invented.
Map<String, dynamic> illustratedMapStyle() => {
  'version': 8,
  'name': 'Mungcation garden',
  'glyphs': 'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf',
  'sources': <String, dynamic>{
    'openmaptiles': {
      'type': 'vector',
      'url': 'https://tiles.openfreemap.org/planet',
      'attribution':
          'OpenFreeMap · © OpenMapTiles · © OpenStreetMap contributors',
    },
  },
  'light': {
    'anchor': 'viewport',
    'color': '#fff9ed',
    'intensity': 0.35,
    'position': [1.5, 210, 35],
  },
  'layers': [
    {
      'id': 'background',
      'type': 'background',
      'paint': {'background-color': '#F5F0E5'},
    },
    _fill('landcover', 'landcover', '#DFE8CC'),
    _fill('park', 'park', '#C6DBAD'),
    _fill('water', 'water', '#A8CFDC'),
    {
      'id': 'waterway',
      'type': 'line',
      'source': 'openmaptiles',
      'source-layer': 'waterway',
      'paint': {'line-color': '#A8CFDC', 'line-width': 2},
    },
    {
      'id': 'road-edge',
      'type': 'line',
      'source': 'openmaptiles',
      'source-layer': 'transportation',
      'filter': ['!=', 'class', 'rail'],
      'layout': {'line-join': 'round', 'line-cap': 'round'},
      'paint': {
        'line-color': '#FFFEF8',
        'line-width': [
          'interpolate',
          ['linear'],
          ['zoom'],
          10,
          1,
          15,
          7,
          18,
          24,
        ],
      },
    },
    {
      'id': 'road',
      'type': 'line',
      'source': 'openmaptiles',
      'source-layer': 'transportation',
      'filter': ['!=', 'class', 'rail'],
      'layout': {'line-join': 'round', 'line-cap': 'round'},
      'paint': {
        'line-color': '#CBD2D0',
        'line-width': [
          'interpolate',
          ['linear'],
          ['zoom'],
          10,
          0.5,
          15,
          5,
          18,
          20,
        ],
      },
    },
    {
      'id': 'buildings',
      'type': 'fill-extrusion',
      'source': 'openmaptiles',
      'source-layer': 'building',
      'minzoom': 14,
      'paint': {
        'fill-extrusion-color': [
          'step',
          [
            'coalesce',
            ['get', 'render_height'],
            0,
          ],
          '#EEE5D2',
          10,
          '#DCE6DB',
          25,
          '#D3E2E9',
          60,
          '#C4D6E2',
        ],
        'fill-extrusion-height': [
          'coalesce',
          ['get', 'render_height'],
          0,
        ],
        'fill-extrusion-base': [
          'coalesce',
          ['get', 'render_min_height'],
          0,
        ],
        'fill-extrusion-opacity': 0.88,
      },
    },
    {
      'id': 'road-label',
      'type': 'symbol',
      'source': 'openmaptiles',
      'source-layer': 'transportation_name',
      'minzoom': 15,
      'layout': {
        'symbol-placement': 'line',
        'text-field': [
          'coalesce',
          ['get', 'name:ko'],
          ['get', 'name'],
          '',
        ],
        'text-font': ['Noto Sans Regular'],
        'text-size': 11,
      },
      'paint': {
        'text-color': '#727567',
        'text-halo-color': '#FFFEF8',
        'text-halo-width': 1.5,
      },
    },
    {
      'id': 'area-label',
      'type': 'symbol',
      'source': 'openmaptiles',
      'source-layer': 'place',
      'maxzoom': 15,
      'layout': {
        'text-field': [
          'coalesce',
          ['get', 'name:ko'],
          ['get', 'name'],
          '',
        ],
        'text-font': ['Noto Sans Regular'],
        'text-size': 13,
      },
      'paint': {
        'text-color': '#5E7058',
        'text-halo-color': '#FFFEF8',
        'text-halo-width': 2,
      },
    },
  ],
};

Map<String, dynamic> _fill(String id, String sourceLayer, String color) => {
  'id': id,
  'type': 'fill',
  'source': 'openmaptiles',
  'source-layer': sourceLayer,
  'paint': {'fill-color': color},
};

Map<String, dynamic> illustratedPathData(List<GeoSample> points) {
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

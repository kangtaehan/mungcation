/// A stylized map, not a photographic model or a source of measured heights.
/// Sources: https://maplibre.org/maplibre-style-spec/layers/#fill-extrusion
/// https://openfreemap.org/quick_start/ (public vector tiles and attribution).
Map<String, dynamic> gardenMapStyle() {
  final height = [
    'min',
    24,
    [
      'max',
      0,
      [
        'coalesce',
        ['get', 'render_height'],
        0,
      ],
    ],
  ];
  Map<String, dynamic> fill(String id, String color) => {
    'id': id,
    'type': 'fill',
    'source': 'openmaptiles',
    'source-layer': id,
    'paint': {'fill-color': color},
  };
  Map<String, dynamic> road(String id, String color, double width) => {
    'id': id,
    'type': 'line',
    'source': 'openmaptiles',
    'source-layer': 'transportation',
    'filter': ['!in', 'class', 'rail', 'aerialway'],
    'layout': {'line-cap': 'round', 'line-join': 'round'},
    'paint': {
      'line-color': color,
      'line-width': [
        'interpolate',
        ['linear'],
        ['zoom'],
        11,
        0.5,
        15,
        width,
        18,
        width * 3,
      ],
    },
  };
  Map<String, dynamic> label(String id, String source, double minZoom) => {
    'id': id,
    'type': 'symbol',
    'source': 'openmaptiles',
    'source-layer': source,
    'minzoom': minZoom,
    'layout': {
      'symbol-placement': source == 'transportation_name' ? 'line' : 'point',
      'text-field': [
        'coalesce',
        ['get', 'name:ko'],
        ['get', 'name'],
        '',
      ],
      'text-font': ['Noto Sans Regular'],
      'text-size': 12,
      'text-max-width': 12,
      'text-padding': 8,
    },
    'paint': {
      'text-color': '#5E6B61',
      'text-halo-color': '#FFFEFB',
      'text-halo-width': 2,
    },
  };
  return {
    'version': 8,
    'name': 'Mungcation garden',
    'metadata': {'mungcation:height': 'design-capped-24m-not-measured'},
    'glyphs': 'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf',
    'sources': {
      'openmaptiles': {
        'type': 'vector',
        'url': 'https://tiles.openfreemap.org/backup_planet',
        'attribution':
            'OpenFreeMap · © OpenMapTiles · © OpenStreetMap contributors',
      },
    },
    'light': {
      'anchor': 'viewport',
      'color': '#FFFEFB',
      'intensity': 0.25,
      'position': [1.5, 210, 35],
    },
    'layers': [
      {
        'id': 'background',
        'type': 'background',
        'paint': {'background-color': '#F5EBDD'},
      },
      fill('landcover', '#E1E9D9'),
      fill('landuse', '#E9EBDD'),
      fill('park', '#D4E4C8'),
      fill('water', '#C1DDE1'),
      road('road-outline', '#FFFEFB', 7),
      road('road', '#D5D9D3', 5),
      fill('building', '#E8DFCE'),
      {
        'id': 'garden-buildings',
        'type': 'fill-extrusion',
        'layout': {'visibility': 'none'},
        'source': 'openmaptiles',
        'source-layer': 'building',
        'minzoom': 14,
        'filter': [
          'all',
          [
            '!=',
            ['get', 'hide_3d'],
            true,
          ],
        ],
        'paint': {
          'fill-extrusion-color': '#E4D8C3',
          'fill-extrusion-height': height,
          'fill-extrusion-base': [
            'min',
            height,
            [
              'max',
              0,
              [
                'coalesce',
                ['get', 'render_min_height'],
                0,
              ],
            ],
          ],
          'fill-extrusion-opacity': 0.55,
          'fill-extrusion-vertical-gradient': true,
        },
      },
      label('area-name', 'place', 8),
      label('road-name', 'transportation_name', 15),
    ],
  };
}

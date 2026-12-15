import 'android_map_configuration.dart';

/// A pitched camera over the same VWorld raster. No fabricated building heights,
/// external style, glyph server, terrain source, or secondary basemap.
Map<String, dynamic> vworldNavigationStyle(AndroidMapEndpoints endpoints) {
  if (!endpoints.isVWorld || Uri.tryParse(endpoints.tiles)?.scheme != 'https') {
    throw ArgumentError('브이월드 HTTPS 지도만 사용할 수 있어요.');
  }
  return {
    'version': 8,
    'sources': {
      'vworld': {
        'type': 'raster',
        'tiles': [endpoints.tiles],
        'tileSize': 256,
        'volatile': true,
        'minzoom': 0,
        'maxzoom': 19,
        'attribution': endpoints.attribution,
      },
    },
    'layers': [
      {
        'id': 'paper',
        'type': 'background',
        'paint': {'background-color': '#FFFEFB'},
      },
      {
        'id': 'vworld',
        'type': 'raster',
        'source': 'vworld',
        'paint': {'raster-fade-duration': 0},
      },
    ],
  };
}

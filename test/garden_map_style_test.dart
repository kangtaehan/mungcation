import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/services/garden_map_style.dart';

void main() {
  test(
    'garden map uses warm vector geometry without photographic textures',
    () {
      final style = gardenMapStyle();
      expect(style['version'], 8);
      final sources = style['sources'] as Map;
      expect(sources.values.every((s) => s['type'] == 'vector'), true);
      expect(jsonEncode(style), isNot(contains('satellite')));
      expect(jsonEncode(style), isNot(contains('apiKey')));
      final layers = style['layers'] as List;
      expect(layers.first['paint']['background-color'], '#F5EBDD');
      final buildings = layers.singleWhere(
        (l) => l['id'] == 'garden-buildings',
      );
      expect(buildings['type'], 'fill-extrusion');
      expect(buildings['paint']['fill-extrusion-pattern'], isNull);
      expect(buildings['paint']['fill-extrusion-color'], '#E4D8C3');
      expect(buildings['paint']['fill-extrusion-opacity'], 0.55);
      expect(buildings['layout'], {'visibility': 'none'});
      expect(sources['openmaptiles']['attribution'], contains('OpenStreetMap'));
      expect(jsonEncode(layers), contains('name:ko'));
    },
  );
  test('design heights are bounded and missing height remains flat', () {
    final buildings = (gardenMapStyle()['layers'] as List).singleWhere(
      (l) => l['id'] == 'garden-buildings',
    );
    expect(buildings['paint']['fill-extrusion-height'], [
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
    ]);
    expect(buildings['filter'], [
      'all',
      [
        '!=',
        ['get', 'hide_3d'],
        true,
      ],
    ]);
  });
}

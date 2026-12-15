import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'package:mungcation/widgets/map_path_data.dart';
import 'package:mungcation/services/vworld_navigation_style.dart';
import 'android_services_test.dart' show MemoryMapSettings;

void main() {
  test('illustrated map is default and old endpoints survive reload', () async {
    final store = MemoryMapSettings()
      ..raw = jsonEncode(
        const AndroidMapEndpoints(
          routing: 'https://example.org/routed-foot',
        ).toJson(),
      );
    final config = AndroidMapConfiguration(store: store);
    await config.load();
    expect(config.illustrated, isTrue);
    await config.save(config.value, illustrated: false);
    final next = AndroidMapConfiguration(store: store);
    await next.load();
    expect(next.illustrated, isFalse);
    expect(next.value.routing, 'https://example.org/routed-foot');
    store.fail = true;
    await expectLater(
      next.save(next.value, illustrated: true),
      throwsStateError,
    );
    expect(next.illustrated, isFalse);
    config.dispose();
    next.dispose();
  });

  test('retired vector basemap is replaced by VWorld raster only', () {
    final endpoints = const AndroidMapEndpoints().withVWorldProxy(
      'https://example.com/api/vworld-tiles',
    );
    final style = vworldNavigationStyle(endpoints);
    expect(style['version'], 8);
    expect((style['sources'] as Map).keys, ['vworld']);
    expect(style['glyphs'], isNull);
    expect(jsonEncode(style), isNot(contains('fill-extrusion')));
    expect(jsonEncode(style), isNot(contains('openfreemap')));
  });

  test('vector paths preserve pause breaks and invalid coordinate gaps', () {
    final now = DateTime(2026);
    final a = GeoSample(37.5, 127, 5, now);
    final b = GeoSample(37.501, 127, 5, now);
    final c = GeoSample(37.502, 127, 5, now, breakBefore: true);
    final d = GeoSample(37.503, 127, 5, now);
    final data = mapPathData([a, b, c, d, GeoSample(999, 0, 5, now), a]);
    final features = data['features'] as List;
    expect(features, hasLength(2));
    expect(features.first['geometry']['coordinates'], [
      [127.0, 37.5],
      [127.0, 37.501],
    ]);
    expect(features.last['geometry']['coordinates'], [
      [127.0, 37.502],
      [127.0, 37.503],
    ]);
    expect(mapPathData([])['features'], isEmpty);
  });
}

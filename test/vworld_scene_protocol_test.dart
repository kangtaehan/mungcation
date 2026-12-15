import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'package:mungcation/services/vworld_scene_protocol.dart';

void main() {
  test(
    'only direct VWorld app credentials can initialize actual building SDK',
    () {
      expect(vworldSceneKey(const AndroidMapEndpoints()), isNull);
      expect(
        vworldSceneKey(
          const AndroidMapEndpoints().withVWorld('test-key-12345'),
        ),
        'test-key-12345',
      );
      expect(
        vworldSceneKey(
          const AndroidMapEndpoints().withVWorldProxy(
            'https://example.com/api/vworld-tiles',
          ),
        ),
        isNull,
      );
    },
  );
  test(
    'scene payload preserves segment gaps without profile, photo or key data',
    () {
      final now = DateTime(2026);
      final a = GeoSample(37.44, 129.16, 5, now),
          b = GeoSample(37.441, 129.16, 5, now);
      final payload = vworldSceneUpdate(
        current: a,
        samples: [a, b, b.withBreak(), a],
        route: [a, b],
        places: [],
        navigation: true,
        sequence: 2,
      );
      expect(payload['track'], hasLength(2));
      expect(payload['sequence'], 2);
      expect(payload['navigation'], true);
      expect(jsonEncode(payload), isNot(contains('apiKey')));
      expect(jsonEncode(payload), isNot(contains('photo')));
      final unsafe = vworldSceneUpdate(
        current: GeoSample(37.44, 129.16, 80, now),
        samples: [],
        route: [],
        places: [],
        navigation: true,
        sequence: 3,
      );
      expect(unsafe['navigation'], false);
    },
  );
  test(
    'untrusted projections reject malformed, nonfinite and oversized messages',
    () {
      expect(SceneProjection.parse('not-json', 0), isNull);
      expect(
        SceneProjection.parse(
          jsonEncode({
            'type': 'projection',
            'sequence': 1,
            'dog': [0, 0],
            'places': [],
          }),
          0,
        )?.sequence,
        1,
      );
      expect(
        SceneProjection.parse(
          jsonEncode({
            'type': 'projection',
            'sequence': 1,
            'dog': ['x', 0],
            'places': [],
          }),
          0,
        ),
        isNull,
      );
      expect(
        SceneProjection.parse(
          jsonEncode({
            'type': 'projection',
            'sequence': 1,
            'dog': [0, 0],
            'places': [
              [0, 0],
            ],
          }),
          0,
        ),
        isNull,
      );
      expect(SceneProjection.parse('x' * 100001, 0), isNull);
    },
  );
  testWidgets(
    'SDK document uses official VWorld 3D and preserves attribution without arbitrary hosts',
    (tester) async {
      final html = await vworldSceneDocument(
        const AndroidMapEndpoints().withVWorld('test-key-12345'),
      );
      expect(html, contains('https://map.vworld.kr/js/webglMapInit.js.do'));
      expect(html, contains('facility_build'));
      expect(html, contains('setLogoVisible(true)'));
      expect(html, contains('Content-Security-Policy'));
      expect(html, contains('requestRenderMode=false'));
      expect(html, contains('viewer.destroy()'));
      expect(html, isNot(contains('openfreemap')));
      expect(html, isNot(contains('cesium.com/ion')));
    },
  );
}

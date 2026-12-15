import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'package:mungcation/services/vworld_scene_driver.dart';
import 'package:mungcation/services/vworld_scene_protocol.dart';

/// Requires an authorized VWorld app key and a real Android/iOS WebView.
/// Fixed public QA coordinates and geometry do not create a real walk or reward.
/// This checks SDK/camera integration; building pixels still need visual review.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('actual VWorld engine retains its scene through pin and dog flight', (
    tester,
  ) async {
    final configuration = AndroidMapConfiguration.instance;
    await configuration.load();
    expect(
      vworldSceneKey(configuration.value),
      isNotNull,
      reason:
          'Supply the authorized app key through the ignored build configuration.',
    );
    final driver = MobileVWorldSceneDriver();
    final events = <Map>[];
    var failed = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: driver.view())));
    try {
      await driver.load(await vworldSceneDocument(configuration.value), (raw) {
        final message = jsonDecode(raw);
        if (message is Map) events.add(message);
      }, () => failed = true);
      Future<void> waitFor(bool Function() condition) async {
        for (var i = 0; i < 90 && !condition() && !failed; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
        expect(
          failed,
          false,
          reason: 'The native WebView must load successfully.',
        );
        expect(
          condition(),
          true,
          reason: 'VWorld did not reach the required state within 45 seconds.',
        );
      }

      await waitFor(() => events.any((e) => e['type'] == 'ready'));
      final point = GeoSample(37.5165, 127.112, 5, DateTime.now());
      final route = [point, GeoSample(37.5166, 127.112, 5, point.time)];
      await driver.update(
        vworldSceneUpdate(
          current: point,
          samples: [],
          route: [],
          places: [],
          navigation: false,
          sequence: 1,
        ),
      );
      await waitFor(
        () => events.any(
          (e) =>
              e['type'] == 'projection' &&
              e['sequence'] == 1 &&
              e['dog'] != null,
        ),
      );
      await driver.update(
        vworldSceneUpdate(
          current: point,
          samples: [],
          route: route,
          places: [],
          navigation: true,
          sequence: 2,
        ),
      );
      await waitFor(
        () => events.any((e) => e['type'] == 'camera' && e['mode'] == 'dog'),
      );
      final modes = events
          .where((e) => e['type'] == 'camera')
          .map((e) => e['mode'])
          .toList();
      expect(modes, containsAllInOrder(['centering', 'tilting', 'dog']));
      expect(events.where((e) => e['type'] == 'error'), isEmpty);
      final raw = await driver.controller.runJavaScriptReturningResult(
        'JSON.stringify({version:Cesium.VERSION,continuous:!ws3d.viewer.scene.requestRenderMode})',
      );
      dynamic state = raw is String ? jsonDecode(raw) : raw;
      if (state is String) state = jsonDecode(state);
      expect((state as Map)['continuous'], true);
      expect(state['version'], isNotEmpty);
    } finally {
      await driver.dispose();
      await tester.pumpWidget(const SizedBox());
    }
  });
}

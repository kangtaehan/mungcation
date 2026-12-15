import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/garden_scene_driver.dart';
import 'package:mungcation/services/vworld_scene_protocol.dart';

/// Requires a real Android/iOS device and OpenFreeMap connectivity.
/// Fixed public QA coordinates and geometry do not create a real walk or reward.
/// This checks SDK/camera integration; building pixels still need visual review.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'actual Garden engine retains its scene through pin and dog flight',
    (tester) async {
      final driver = GardenSceneDriver();
      final events = <Map>[];
      var failed = false;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: driver.view())));
      try {
        await driver.load('', (raw) {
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
            reason: 'The native vector style must load successfully.',
          );
          expect(
            condition(),
            true,
            reason:
                'Garden did not reach the required state within 45 seconds.',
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
        expect(find.byType(ml.MapLibreMap), findsOneWidget);
        expect(driver.port, isNotNull);
        await driver.command('showFlat');
        expect(events.where((e) => e['type'] == 'view').last['flat'], true);
        await driver.command('show3D');
        expect(events.where((e) => e['type'] == 'view').last['flat'], false);
      } finally {
        await driver.dispose();
        await tester.pumpWidget(const SizedBox());
      }
    },
  );
}

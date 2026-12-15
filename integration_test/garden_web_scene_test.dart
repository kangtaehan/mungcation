// Explicit browser integration check. Run with --platform chrome.
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mungcation/services/garden_scene_driver.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('real web vector style loads and switches between flat and 3D', (
    tester,
  ) async {
    final driver = GardenSceneDriver();
    final ready = Completer<void>();
    var failed = false;
    await driver.load('', (message) {
      if (message.contains('"type":"ready"') && !ready.isCompleted)
        ready.complete();
    }, () => failed = true);
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(width: 390, height: 700, child: driver.view()),
      ),
    );
    for (var i = 0; i < 60 && !ready.isCompleted; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 1)),
      );
      await tester.pump();
    }
    expect(
      ready.isCompleted,
      isTrue,
      reason: 'Real MapLibre vector style must load.',
    );
    expect(failed, isFalse);
    await tester.runAsync(() async {
      await driver.update({
        'sequence': 1,
        'current': {'lat': 37.5165, 'lon': 127.112},
        'route': [],
        'track': [],
        'places': [],
        'navigation': false,
        'reduceMotion': true,
        'centerRequest': 1,
      });
      await driver.command('show3D');
      await driver.command('showFlat');
    });
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await driver.dispose();
  });
}

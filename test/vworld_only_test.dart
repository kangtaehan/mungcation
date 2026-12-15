import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/features/android_map_settings_page.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'package:mungcation/widgets/walk_map.dart';
import 'package:maplibre_gl/maplibre_gl.dart' as ml;
import 'android_services_test.dart' show MemoryMapSettings;

void main() {
  testWidgets('unavailable VWorld status fits a short map and large text', (
    tester,
  ) async {
    final config = AndroidMapConfiguration(
      store: MemoryMapSettings(),
      enforceVWorld: true,
      vworldKey: '',
      vworldProxyUrl: '',
    );
    addTearDown(config.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: Scaffold(
            body: SizedBox(
              width: 220,
              height: 120,
              child: WalkMap(configuration: config),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(FlutterMap), findsNothing);
    expect(tester.takeException(), isNull);
  });
  test(
    'production uses the user-approved garden map without enforcing VWorld',
    () {
      expect(AndroidMapConfiguration.instance.enforceVWorld, false);
      expect(AndroidMapConfiguration.instance.preferGarden, true);
    },
  );
  test(
    'saved alternate provider cannot override VWorld and its data is preserved',
    () async {
      final store = MemoryMapSettings()
        ..raw = jsonEncode({
          ...const AndroidMapEndpoints().toJson(),
          'tiles': 'https://example.com/custom/{z}/{x}/{y}.png',
          'illustrated': true,
          'routing': 'https://example.com/routed-foot',
        });
      final original = store.raw;
      final config = AndroidMapConfiguration(
        store: store,
        enforceVWorld: true,
        vworldProxyUrl: 'https://example.com/api/vworld-tiles',
      );
      addTearDown(config.dispose);
      await config.load();
      expect(config.value.isVWorld, true);
      expect(config.illustrated, false);
      expect(config.value.routing, 'https://example.com/routed-foot');
      expect(store.raw, original);
      await expectLater(
        config.save(config.value.withOpenStreetMap()),
        throwsFormatException,
      );
      expect(store.raw, original);
    },
  );
  testWidgets(
    'missing VWorld setup renders an error, never OSM, MapLibre or MapKit',
    (tester) async {
      final config = AndroidMapConfiguration(
        store: MemoryMapSettings(),
        enforceVWorld: true,
        vworldKey: '',
        vworldProxyUrl: '',
      );
      addTearDown(config.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: WalkMap(configuration: config)),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(FlutterMap), findsNothing);
      expect(find.byType(ml.MapLibreMap), findsNothing);
      expect(find.byType(UiKitView), findsNothing);
      expect(find.text('브이월드 연결 설정이 필요해요.'), findsOneWidget);
      expect(find.text('재시도'), findsOneWidget);
      await tester.tap(find.text('재시도'));
      await tester.pumpAndSettle();
      expect(find.byType(FlutterMap), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'production settings cannot offer another provider or 3D switch',
    (tester) async {
      final config = AndroidMapConfiguration(
        store: MemoryMapSettings(),
        enforceVWorld: true,
        vworldProxyUrl: 'https://example.com/api/vworld-tiles',
      );
      addTearDown(config.dispose);
      await tester.pumpWidget(
        MaterialApp(home: AndroidMapSettingsPage(configuration: config)),
      );
      await tester.pumpAndSettle();
      expect(find.text('배경 지도 · 브이월드'), findsOneWidget);
      expect(find.byType(ChoiceChip), findsNothing);
      expect(find.text('기본 지도'), findsNothing);
      expect(find.text('사용자 지정'), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);
    },
  );
}

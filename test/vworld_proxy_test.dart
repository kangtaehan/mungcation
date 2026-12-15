import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/features/android_map_settings_page.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'android_services_test.dart' show MemoryMapSettings;

void main() {
  testWidgets(
    'server-managed VWorld saves without asking app users for a key',
    (tester) async {
      final store = MemoryMapSettings();
      final config = AndroidMapConfiguration(
        store: store,
        vworldProxyUrl: 'https://example.com/api/vworld-tiles',
      );
      addTearDown(config.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => AndroidMapSettingsPage(configuration: config),
                ),
              ),
              child: const Text('설정 열기'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('설정 열기'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('고급 서비스 설정'));
      await tester.tap(find.text('고급 서비스 설정'));
      await tester.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('vworld-key'), skipOffstage: false),
        findsNothing,
      );
      await tester.scrollUntilVisible(
        find.text('지도 설정 저장'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(
        tester.element(find.widgetWithText(FilledButton, '지도 설정 저장')),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      expect(find.text('지도 설정 저장').hitTestable(), findsOneWidget);
      await tester.tap(find.text('지도 설정 저장'));
      await tester.pumpAndSettle();
      expect(jsonDecode(store.raw!)['tiles'], contains('/api/vworld-tiles?'));
      expect(config.illustrated, false);
    },
  );
  const endpoint = 'https://example.com/api/vworld-tiles';
  test(
    'proxy carries XYZ coordinates but no key and disables disk caching',
    () {
      final value = const AndroidMapEndpoints().withVWorldProxy(endpoint);
      expect(value.tiles, '$endpoint?z={z}&x={x}&y={y}');
      expect(value.isVWorld, true);
      expect(value.usesVWorldProxy, true);
      expect(value.cacheTilesOnDisk, false);
      expect(value.attribution, contains('브이월드'));
      expect(
        () => const AndroidMapEndpoints().withVWorldProxy(
          'http://example.com/api/vworld-tiles',
        ),
        throwsFormatException,
      );
      expect(
        () => const AndroidMapEndpoints().withVWorldProxy(
          'https://u:p@example.com/api/vworld-tiles',
        ),
        throwsFormatException,
      );
    },
  );
  test(
    'configured VWorld proxy is the default instead of the illustrated renderer',
    () async {
      final config = AndroidMapConfiguration(
        store: MemoryMapSettings(),
        vworldProxyUrl: endpoint,
      );
      addTearDown(config.dispose);
      expect(config.value.usesVWorldProxy, true);
      expect(config.illustrated, false);
      await config.load();
      expect(config.value.tiles, contains('/api/vworld-tiles?'));
    },
  );
  test(
    'legacy stock map migrates without altering search, routing or other data',
    () async {
      final store = MemoryMapSettings();
      await store.save(
        jsonEncode({
          ...const AndroidMapEndpoints().toJson(),
          'search': 'https://example.com/search',
          'illustrated': true,
          'basemapDefaultsVersion': 1,
        }),
      );
      final config = AndroidMapConfiguration(
        store: store,
        vworldProxyUrl: endpoint,
      );
      addTearDown(config.dispose);
      await config.load();
      expect(config.value.usesVWorldProxy, true);
      expect(config.illustrated, false);
      expect(config.value.search, 'https://example.com/search');
    },
  );
  test('explicit custom basemap remains intact', () async {
    final store = MemoryMapSettings();
    await store.save(
      jsonEncode({
        ...const AndroidMapEndpoints().toJson(),
        'tiles': 'https://example.com/custom/{z}/{x}/{y}.png',
        'illustrated': false,
      }),
    );
    final config = AndroidMapConfiguration(
      store: store,
      vworldProxyUrl: endpoint,
    );
    addTearDown(config.dispose);
    await config.load();
    expect(config.value.tiles, contains('/custom/'));
  });
}

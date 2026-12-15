import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:mungcation/main.dart' show Shell;
import 'package:mungcation/main_web.dart' as web;
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/map_service.dart';
import 'package:mungcation/services/exploration_catalog.dart';
import 'pet_place_data_test.dart' show sourceAsset;

void main() {
  testWidgets(
    'real web startup discovers bundled Samcheok parks and pet places',
    (tester) async {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      if (kIsWeb) {
        // The browser widget runner does not deliver flutter/assets messages.
        // Supply the same bundled JSON used by the real service and parsers.
        final assets = <String, ByteData>{};
        for (final name in [
          'pet_tour_places.json',
          'pet_places.json',
          'pet_food_registry.json',
          'national_parks.json',
        ]) {
          final json = await sourceAsset(tester, name);
          assets['assets/data/$name'] = ByteData.sublistView(utf8.encode(json));
        }
        final messenger = tester.binding.defaultBinaryMessenger;
        messenger.setMockMessageHandler('flutter/assets', (message) async {
          final name = utf8.decode(Uint8List.sublistView(message!));
          return assets[name] ??
              await messenger.delegate.send('flutter/assets', message);
        });
        addTearDown(
          () => messenger.setMockMessageHandler('flutter/assets', null),
        );
      }
      // Shell now reads the same bundled KTO asset as nearby discovery.
      // Complete real asset I/O before entering the widget fake-async zone,
      // so a cached pending load cannot block runAsync discovery below.
      await tester.runAsync(ExplorationCatalog.load);
      await web.main();
      await tester.pumpAndSettle();
      final maps = tester.widget<Shell>(find.byType(Shell)).maps;
      expect(maps, isA<NearbyPlaceProvider>());
      final places = (await tester.runAsync(
        () => (maps as NearbyPlaceProvider).discoverNearby(
          GeoSample(37.449, 129.165, 5, DateTime.now()),
        ),
      ))!;
      expect(places.where((p) => p.hasPublicParkLocation), isNotEmpty);
      expect(
        places.where(
          (p) => !p.hasPublicParkLocation && p.admission?.isAllowed == true,
        ),
        isNotEmpty,
      );
      expect(places.every((p) => p.isMapDiscoverable), true);
      expect(
        places.every(
          (p) =>
              distanceBetween(
                GeoSample(37.449, 129.165, 5, DateTime.now()),
                p.location,
              ) <=
              8000,
        ),
        true,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );
}

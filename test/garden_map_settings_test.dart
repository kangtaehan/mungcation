import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/features/android_map_settings_page.dart';
import 'package:mungcation/services/android_map_configuration.dart';
import 'android_services_test.dart' show MemoryMapSettings;

void main() {
  testWidgets(
    'garden settings identify the vector provider and need no VWorld key',
    (tester) async {
      final config = AndroidMapConfiguration(
        store: MemoryMapSettings(),
        preferGarden: true,
        vworldKey: '',
        vworldProxyUrl: '',
      );
      addTearDown(config.dispose);
      await tester.pumpWidget(
        MaterialApp(home: AndroidMapSettingsPage(configuration: config)),
      );
      await tester.pumpAndSettle();
      expect(find.text('배경 지도 · 멍케이션 가든 3D'), findsOneWidget);
      expect(find.byKey(const ValueKey('vworld-key')), findsNothing);
      await tester.tap(find.text('지도 설정 저장'));
      await tester.pumpAndSettle();
      expect(config.error, isNull);
      expect(tester.takeException(), isNull);
    },
  );
}

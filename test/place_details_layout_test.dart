import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/features/place_details.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/pet_admission.dart';
import 'package:mungcation/services/app_controller.dart';
import 'controller_test.dart' show MemoryRepository;
import 'additional_widgets_test.dart' show FakeMaps;
import 'place_name_display_test.dart' show longNamedPark;

void main() {
  testWidgets(
    'route action precedes long conditions and all conditions remain readable',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final app = AppController(MemoryRepository(AppData()));
      await app.load();
      addTearDown(app.dispose);
      final conditions = List.filled(20, '목줄 착용, 일부 구역 제한.').join(' ');
      final place = longNamedPark().withAdmission(
        PetAdmission(
          status: PetAdmissionStatus.conditional,
          conditions: conditions,
          sourceName: '테스트 공개 자료',
          sourceUrl: 'https://example.org/policy',
        ),
      );
      String? routed;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlaceDetails(
              place: place,
              maps: FakeMaps(),
              controller: app,
              onRoute: (p) => routed = p.id,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final action = find.text('여기까지 도보 경로');
      expect(action.hitTestable(), findsOneWidget);
      await tester.tap(action);
      expect(routed, place.id);
      expect(find.text(conditions), findsOneWidget);
      expect(
        tester.getTopLeft(action).dy,
        lessThan(tester.getTopLeft(find.text(conditions)).dy),
      );
      expect(tester.takeException(), isNull);
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/pet_admission.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/saved_place.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/widgets/pet_admission_panel.dart';

PetAdmission menuPolicy(String? menu) => PetAdmission.fromJson({
  'status': 'conditional',
  'sourceName': '시설 공개 규정',
  'sourceUrl': 'https://example.org/policy',
  if (menu != null) 'petMenu': menu,
});

void main() {
  test(
    'pet menu survives serialization while legacy records remain unknown',
    () {
      const description = '강아지 전용 간식 판매 · 주문 전 직원 확인';
      final serialized = menuPolicy(description).toJson();
      expect(serialized['petMenu'], description);
      expect(
        PetAdmission.fromJson(serialized).toJson()['petMenu'],
        description,
      );
      expect(menuPolicy(null).toJson()['petMenu'], '');
      final place = PlaceInfo(
        id: 'menu-test',
        name: '공개 메뉴 확인 장소',
        address: '',
        category: 'cafe',
        location: GeoSample(37.5, 127, 0, DateTime.now()),
        fetchedAt: DateTime.now(),
        admission: menuPolicy(description),
      );
      final saved = AppData(savedPlaces: {place.id: SavedPlace(place: place)});
      final restored = AppData.fromJson(saved.toJson());
      expect(
        restored.savedPlaces[place.id]!.place.admission!.toJson()['petMenu'],
        description,
      );
    },
  );
  for (final known in [false, true]) {
    testWidgets(
      'pet menu display retains published text or says confirmation needed ($known)',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: PetAdmissionPanel(
                  policy: menuPolicy(known ? '전용 메뉴 없음' : null),
                ),
              ),
            ),
          ),
        );
        expect(find.text('반려동물 전용 메뉴'), findsOneWidget);
        expect(
          find.text(known ? '전용 메뉴 없음' : '확인 필요 · 공개된 전용 메뉴 정보가 없어요.'),
          findsOneWidget,
        );
      },
    );
  }
}

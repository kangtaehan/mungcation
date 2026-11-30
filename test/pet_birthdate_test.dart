import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/features/pet_editor.dart';
import 'package:mungcation/services/app_controller.dart';
import 'controller_test.dart' show MemoryRepository;

void main() {
  test(
    'birthday survives photo replacement and old profiles remain readable',
    () {
      final raw = const PetProfile(name: '몽이', age: 7).toJson();
      raw['birthDate'] = '2020-11-21';
      final pet = PetProfile.fromJson(raw).copyWith(photo: 'new.jpg');
      expect(pet.toJson()['birthDate'], '2020-11-21');
      expect(PetProfile.fromJson(const PetProfile(name: '구름').toJson()).age, 0);
    },
  );
  test('invalid calendar birthdays are rejected rather than normalized', () {
    final raw = const PetProfile(name: '몽이').toJson();
    raw['birthDate'] = '2021-02-29';
    expect(() => PetProfile.fromJson(raw), throwsFormatException);
  });
  test('age changes on birthday and leap-day ages are calendar based', () {
    final pet = PetProfile(name: '몽이', birthDate: DateTime(2020, 2, 29));
    expect(pet.ageAt(DateTime(2026, 2, 28)), 5);
    expect(pet.ageAt(DateTime(2026, 3, 1)), 6);
    expect(const PetProfile(name: '구름', age: 9).ageAt(DateTime(2030)), 9);
  });
  testWidgets('editor selects and saves an optional birthday', (tester) async {
    final repo = MemoryRepository(
      AppData(
        pet: PetProfile(name: '몽이', birthDate: DateTime(2020, 2, 29)),
      ),
    );
    final app = AppController(repo);
    await app.load();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: PetEditor(controller: app)),
      ),
    );
    expect(find.text('2020-02-29'), findsOneWidget);
    await tester.tap(find.text('생년월일 (선택)'));
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tester.tap(find.text('15'));
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(find.text('2020-02-15'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('기본 캐릭터로 시작하기'),
      400,
      scrollable: find
          .descendant(
            of: find.byType(PetEditor),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await tester.tap(find.text('기본 캐릭터로 시작하기'));
    await tester.pumpAndSettle();
    final restarted = AppController(repo);
    await restarted.load();
    expect(restarted.data.pet!.toJson()['birthDate'], '2020-02-15');
    app.dispose();
    restarted.dispose();
  });
}

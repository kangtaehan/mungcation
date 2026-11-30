import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/widgets/pet_room.dart';
import 'controller_test.dart' show MemoryRepository;

void main() {
  testWidgets('clothing and wall decoration persist and render real layers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final repo = MemoryRepository(
      AppData(pet: const PetProfile(name: '몽이'), coins: 200),
    );
    final app = AppController(repo);
    await app.load();
    expect(await app.purchase('vest', '산책 조끼', 60), true);
    expect(await app.buyFurniture('poster'), true);
    final restored = AppData.fromJson(app.data.toJson());
    expect(restored.coins, 110);
    expect(restored.equipment, contains('vest'));
    expect(restored.furniture, contains('poster'));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PetRoom(
            equipped: restored.equipped,
            equipment: restored.equipment,
            furniture: restored.furniture,
            name: '몽이',
          ),
        ),
      ),
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is CustomPaint &&
            w.painter is AccessoryPainter &&
            (w.painter as AccessoryPainter).item == 'vest',
      ),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel(RegExp('산책 발자국 액자')), findsWidgets);
    expect(await app.toggleEquipment('vest'), true);
    expect(app.data.equipment, isNot(contains('vest')));
    expect(app.data.coins, 110);
    semantics.dispose();
    app.dispose();
  });
}

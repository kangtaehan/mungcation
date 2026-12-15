import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/services/exploration_catalog.dart';
import 'pet_place_data_test.dart' show sourceAsset;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'background exploration parsing preserves the published pilot evidence',
    (tester) async {
      final source = await sourceAsset(tester, 'pet_tour_places.json');
      final parsed = (await tester.runAsync(
        () => compute(ExplorationCatalog.parse, source),
      ))!;
      // Web widget tests use the repository's exact HTTP fixture because of
      // Flutter #159879. Real Web asset loading is covered by release UI QA.
      final loaded = kIsWeb
          ? ExplorationCatalog.parse(source)
          : (await tester.runAsync(ExplorationCatalog.load))!;
      expect(
        parsed.targets.map((t) => t.id).toSet(),
        ExplorationCatalog.pilotPlaceIds,
      );
      expect(
        parsed.targets
            .map((t) => t.place.toJson()..remove('fetchedAt'))
            .toList(),
        loaded.targets
            .map((t) => t.place.toJson()..remove('fetchedAt'))
            .toList(),
      );
      expect(
        parsed.targets.every((t) => t.place.admission?.isAllowed == true),
        true,
      );
    },
  );
  test('invalid catalog input fails rather than inventing places', () {
    expect(() => ExplorationCatalog.parse('invalid'), throwsFormatException);
  });
}

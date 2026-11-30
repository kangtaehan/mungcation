import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/features/place_details.dart';
import 'package:mungcation/models/app_data.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'controller_test.dart' show MemoryRepository;
import 'additional_widgets_test.dart' show FakeMaps;

void main() {
  for (final state in ['available', 'claimed', 'capped', 'partial']) {
    testWidgets(
      'place details reflect $state visit reward without changing the wallet',
      (tester) async {
        final now = DateTime.now();
        final day = RewardPolicy.day(now);
        final park = PlaceInfo(
          id: 'reward-park',
          name: '검증 공원',
          address: '',
          category: 'park',
          location: GeoSample(37.5, 127, 0, now),
          fetchedAt: now,
        );
        final app = AppController(
          MemoryRepository(
            AppData(
              rewardedPlaces: state == 'claimed' ? {park.id: day} : {},
              dailyRewards: {
                day: state == 'capped'
                    ? 120
                    : state == 'partial'
                    ? 90
                    : 0,
              },
            ),
          ),
        );
        await app.load();
        final before = app.data.toJson();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PlaceDetails(
                place: park,
                maps: FakeMaps(),
                controller: app,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final text = switch (state) {
          'claimed' => '오늘 이 장소의 방문 보상을 이미 받았어요.',
          'capped' => '오늘 방문 보상 잔여 한도가 없어요.',
          'partial' => '다음 유효 산책에서 방문 보상 최대 +10P',
          _ => '다음 유효 산책에서 방문 보상 최대 +30P',
        };
        expect(find.text(text), findsOneWidget);
        expect(app.data.toJson(), before);
        await tester.pumpWidget(const SizedBox());
        app.dispose();
      },
    );
  }
}

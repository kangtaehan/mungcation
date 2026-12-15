import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mungcation/features/walking_page.dart';
import 'package:mungcation/features/place_details.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/models/pet_admission.dart';
import 'package:mungcation/services/map_service.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/walk_session.dart';
import 'package:mungcation/widgets/android_walk_map.dart';
import 'controller_test.dart' show MemoryRepository;
import 'walk_test.dart' show FakeLocation;
import 'walking_reroute_test.dart' show CapturingMaps;

class GeneralMaps extends CapturingMaps implements GeneralPlaceProvider {
  String? generalQuery;
  List<PlaceInfo> results = [];
  @override
  Future<List<PlaceInfo>> searchGeneral(String query, GeoSample? center) async {
    generalQuery = query;
    return results;
  }
}

void main() {
  final location = GeoSample(37.5, 127, 5, DateTime.now());
  PlaceInfo place({PetAdmission? admission}) => PlaceInfo(
    id: 'kakao-1',
    name: '일반 가게',
    address: '',
    category: 'restaurant',
    source: '카카오 로컬',
    location: location,
    fetchedAt: DateTime.now(),
    admission: admission,
  );
  testWidgets(
    'general place details identify the source and omit persistent actions',
    (tester) async {
      final app = AppController(MemoryRepository());
      await app.load();
      addTearDown(app.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PlaceDetails(
              place: place(),
              maps: CapturingMaps(),
              controller: app,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('카카오맵 상세 보기'), findsOneWidget);
      expect(find.text('즐겨찾기 저장'), findsNothing);
      expect(find.text('내 동반 조건 메모'), findsNothing);
      expect(find.text('즐겨찾기에 준비 상태 저장'), findsNothing);
      expect(find.textContaining('현재 검색에서만 표시'), findsOneWidget);
    },
  );
  testWidgets(
    'general map search preserves raw query and shows unknown businesses',
    (tester) async {
      final app = AppController(MemoryRepository());
      await app.load();
      final source = FakeLocation(location);
      final walk = WalkSession(app, source: source)..current = location;
      final maps = GeneralMaps()..results = [place()];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: WalkingPage(
              controller: app,
              session: walk,
              maps: maps,
              visible: false,
            ),
          ),
        ),
      );
      final state = tester.state<WalkingPageState>(find.byType(WalkingPage));
      state.query.text = '피자시티';
      await state.search();
      await tester.pump();
      expect(maps.generalQuery, '피자시티');
      expect(state.mapPlaces.map((p) => p.id), contains('kakao-1'));
      expect(state.places.single.admission, isNull);
      expect(state.places.single.toMap()['petAllowed'], false);
      await tester.pumpWidget(const SizedBox());
      walk.dispose();
      app.dispose();
      await source.events.close();
    },
  );
  testWidgets('only evidence-backed admission gets a paw marker', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(child: PixelPlaceMarker(place: place())),
      ),
    );
    expect(find.byIcon(Icons.pets), findsNothing);
    expect(find.byIcon(Icons.place_outlined), findsOneWidget);
    expect(find.textContaining('동반 미확인'), findsOneWidget);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: PixelPlaceMarker(
            place: place(
              admission: const PetAdmission(
                status: PetAdmissionStatus.allowed,
                sourceName: '공개 근거',
                sourceUrl: 'https://example.org/policy',
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.byIcon(Icons.pets), findsOneWidget);
    expect(find.byIcon(Icons.place_outlined), findsNothing);
    expect(
      place(
        admission: const PetAdmission(
          status: PetAdmissionStatus.allowed,
          sourceName: '공개 근거',
          sourceUrl: 'https://example.org/policy',
        ),
      ).toMap()['petAllowed'],
      true,
    );
  });
}

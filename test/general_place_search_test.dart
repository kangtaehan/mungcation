import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mungcation/models/saved_place.dart';
import 'package:mungcation/models/walk_data.dart';
import 'package:mungcation/services/app_controller.dart';
import 'package:mungcation/services/general_place_search.dart';
import 'package:mungcation/services/android_map_service.dart';
import 'package:mungcation/services/pet_friendly_map_service.dart';
import 'package:mungcation/services/pet_place_catalog.dart';
import 'controller_test.dart' show MemoryRepository;
import 'pet_place_catalog_test.dart' show petFixture, foodFixture;
import 'walking_reroute_test.dart' show CapturingMaps;

Map<String, dynamic> document({
  String id = '123',
  String name = '일반 카페',
  String lat = '37.5',
  String address = '서울특별시 성동구 왕십리로 10',
}) => {
  'id': id,
  'place_name': name,
  'road_address_name': address,
  'address_name': address,
  'category_group_code': 'CE7',
  'category_name': '음식점 > 카페',
  'x': '127',
  'y': lat,
  'phone': '02-000-0000',
  'place_url': 'https://place.map.kakao.com/$id',
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final center = GeoSample(37.5, 127, 5, DateTime.now());
  KakaoPlaceSearch make(
    http.Client client, {
    String endpoint = 'https://example.com/places',
  }) => KakaoPlaceSearch(endpoint: endpoint, client: client);
  test(
    'sends query and center in POST body without a client API key or cache',
    () async {
      var calls = 0;
      final search = make(
        MockClient((request) async {
          calls++;
          expect(request.method, 'POST');
          expect(request.url.query, isEmpty);
          expect(request.headers.containsKey('Authorization'), false);
          expect(jsonDecode(request.body)['query'], '카페');
          expect(jsonDecode(request.body)['latitude'], 37.5);
          return http.Response(
            jsonEncode({
              'documents': [document()],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );
      addTearDown(search.close);
      final result = (await search.search('카페', center)).single;
      expect(result.name, '일반 카페');
      expect(result.admission, isNull);
      expect(result.isEphemeral, true);
      expect(result.rewardEligible, false);
      await search.search('카페', center);
      expect(calls, 2);
    },
  );
  test(
    'unconfigured or insecure proxy never performs network requests',
    () async {
      final client = MockClient(
        (_) async => throw StateError('network must not run'),
      );
      for (final endpoint in [
        '',
        'http://example.com/places',
        'https://u:p@example.com',
      ]) {
        final search = make(client, endpoint: endpoint);
        await expectLater(
          search.search('카페', center),
          throwsA(isA<MapServiceFailure>()),
        );
      }
      client.close();
    },
  );
  test(
    'bad input and oversized or invalid upstream replies fail safely',
    () async {
      final search = make(
        MockClient((_) async => http.Response('invalid', 200)),
      );
      addTearDown(search.close);
      await expectLater(
        search.search('', center),
        throwsA(isA<MapServiceFailure>()),
      );
      await expectLater(
        search.search('카페', center),
        throwsA(isA<MapServiceFailure>()),
      );
      for (final status in [401, 429, 503]) {
        final failed = make(
          MockClient((_) async => http.Response('private error', status)),
        );
        addTearDown(failed.close);
        await expectLater(
          failed.search('카페', center),
          throwsA(isA<MapServiceFailure>()),
        );
      }
    },
  );
  test(
    'invalid coordinates, duplicates and injected URLs are not trusted',
    () async {
      final search = make(
        MockClient(
          (_) async => http.Response(
            jsonEncode({
              'documents': [
                document(),
                document(),
                document(id: '2', lat: '0'),
                {...document(id: '3'), 'place_url': 'javascript:alert(1)'},
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      addTearDown(search.close);
      final places = await search.search('카페', center);
      expect(places.map((p) => p.id), ['kakao-123', 'kakao-3']);
      expect(places.last.url, 'https://place.map.kakao.com/3');
    },
  );
  test(
    'only exact address and nearby name attach independently published admission',
    () async {
      final search = make(
        MockClient(
          (_) async => http.Response(
            jsonEncode({
              'documents': [
                document(name: 'allowed 지점'),
                document(id: '2', name: 'allowed 지점', address: '다른 주소'),
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      final maps = PetFriendlyMapService(
        CapturingMaps(),
        generalSearch: search,
        loadPlaces: () async => PetPlaceCatalog.fromJson(petFixture()),
        loadRegistry: () async => PetFoodRegistry.fromJson(foodFixture()),
      );
      addTearDown(maps.close);
      final places = await maps.searchGeneral('카페', center);
      expect(places.first.admission?.isAllowed, true);
      expect(places.last.admission, isNull);
      expect(places.every((p) => p.isEphemeral), true);
    },
  );
  test(
    'road address supports registry evidence without confusing building subnumbers',
    () async {
      final search = make(
        MockClient(
          (_) async => http.Response(
            jsonEncode({
              'documents': [
                document(name: '등록 카페 성수점'),
                document(
                  id: '2',
                  name: '등록 카페 성수점',
                  address: '서울특별시 성동구 왕십리로 10-1',
                ),
              ],
            }),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          ),
        ),
      );
      final maps = PetFriendlyMapService(
        CapturingMaps(),
        generalSearch: search,
        loadPlaces: () async => PetPlaceCatalog.fromJson(petFixture()),
        loadRegistry: () async => PetFoodRegistry.fromJson(foodFixture()),
      );
      addTearDown(maps.close);
      final results = await maps.searchGeneral('등록 카페', center);
      expect(results.first.roadName, '왕십리로');
      expect(results.first.buildingNumber, '10');
      expect(results.first.admission?.isAllowed, true);
      expect(results.last.buildingNumber, '10-1');
      expect(results.last.admission, isNull);
    },
  );
  test(
    'API search results cannot persist as favorites, notes or preparation',
    () async {
      final repository = MemoryRepository();
      final app = AppController(repository);
      await app.load();
      addTearDown(app.dispose);
      final place = PlaceInfo(
        id: 'kakao-123',
        name: '일반 공원',
        address: '',
        category: 'park',
        source: '카카오 로컬',
        location: center,
        fetchedAt: DateTime.now(),
      );
      expect(place.rewardEligible, false);
      final before = repository.raw;
      expect(await app.toggleSavedPlace(place), false);
      expect(await app.savePlaceNote(place, '메모', PetAccess.unknown), false);
      expect(await app.savePlacePreparation(place, {'water'}), false);
      expect(repository.raw, before);
      expect(app.data.savedPlaces, isEmpty);
    },
  );
}

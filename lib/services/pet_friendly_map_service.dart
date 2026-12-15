import '../models/walk_data.dart';
import '../models/pet_admission.dart';
import 'android_map_service.dart';
import 'map_service.dart';
import 'national_park_map_service.dart';
import 'national_park_catalog.dart';
import 'pet_place_catalog.dart';
import '../models/pedestrian_route_options.dart';
import 'osm_pedestrian_service.dart';
import 'general_place_search.dart';

class PetFriendlyMapService
    implements
        MapService,
        PlaceAdmissionResolver,
        NearbyPlaceProvider,
        GeneralPlaceProvider,
        SafetyRouteProvider {
  final MapService delegate;
  final Future<PetPlaceCatalog> Function() loadPlaces;
  final Future<PetFoodRegistry> Function() loadRegistry;
  final Future<NationalParkCatalog> Function() loadParks;
  final SafetyRouteProvider safetyProvider;
  final GeneralPlaceSearch generalSearch;
  Future<NationalParkCatalog>? _parks;
  Future<PetPlaceCatalog>? _places;
  Future<PetFoodRegistry>? _registry;
  PetFriendlyMapService(
    this.delegate, {
    Future<PetPlaceCatalog> Function()? loadPlaces,
    Future<PetFoodRegistry> Function()? loadRegistry,
    Future<NationalParkCatalog> Function()? loadParks,
    SafetyRouteProvider? safetyProvider,
    GeneralPlaceSearch? generalSearch,
  }) : loadPlaces = loadPlaces ?? PetPlaceCatalog.load,
       loadRegistry = loadRegistry ?? PetFoodRegistry.load,
       loadParks = loadParks ?? NationalParkCatalog.load,
       safetyProvider = safetyProvider ?? OsmPedestrianService(),
       generalSearch = generalSearch ?? KakaoPlaceSearch();

  @override
  Future<List<PlaceInfo>> searchGeneral(String query, GeoSample? center) async {
    final results = await generalSearch.search(query, center);
    return Future.wait(
      results.map((place) async {
        try {
          return await resolveAdmission(place);
        } catch (_) {
          // Missing public evidence must never hide a general search result or
          // promote it to pet-friendly. The original result remains ephemeral.
          return place;
        }
      }),
    );
  }

  @override
  Future<PedestrianRouteOptions> safetyDirections(
    GeoSample start,
    PlaceInfo end,
  ) => safetyProvider.safetyDirections(start, end);

  @override
  Future<List<PlaceInfo>> discoverNearby(GeoSample center) async {
    if (!center.valid) throw const MapServiceFailure('현재 위치를 다시 확인해 주세요.');
    var available = 0;
    Future<List<PlaceInfo>> read(
      Future<List<PlaceInfo>> Function() action,
    ) async {
      try {
        final places = await action();
        available++;
        return places;
      } catch (_) {
        return [];
      }
    }

    final sources = await Future.wait([
      read(() => search('반려동물 동반', center)),
      read(() async {
        try {
          return (await (_parks ??= loadParks())).search('공원', center);
        } catch (_) {
          _parks = null;
          rethrow;
        }
      }),
    ]);
    if (available == 0)
      throw const MapServiceFailure(
        '주변 공원과 동반 장소 자료를 읽지 못했어요. 내 주변을 눌러 다시 시도해 주세요.',
      );
    PetPlaceCatalog? catalog;
    final pending = _places;
    if (pending != null) {
      try {
        catalog = await pending;
      } catch (_) {
        /* Park locations remain usable. */
      }
    }
    final found = <String, PlaceInfo>{};
    for (final candidate in sources.expand((places) => places)) {
      final matched = catalog?.match(candidate);
      final place = matched?.admission == null
          ? candidate
          : candidate.withAdmission(matched!.admission!);
      if (!place.isMapDiscoverable) continue;
      final identity = matched?.id ?? place.id;
      if (place.hasPublicParkLocation) {
        found[identity] = place;
      } else {
        found.putIfAbsent(identity, () => place);
      }
    }
    return found.values.toList()..sort(
      (a, b) => distanceBetween(
        center,
        a.location,
      ).compareTo(distanceBetween(center, b.location)),
    );
  }

  @override
  Future<List<PlaceInfo>> search(String query, GeoSample? center) async {
    final parsed = PetPlaceQuery(query);
    if (!parsed.onlyAllowed &&
        const ['공원', '동물병원', '놀이터'].any(query.trim().endsWith)) {
      final places = await delegate.search(query, center);
      return Future.wait(
        places.map((place) async {
          try {
            return await resolveAdmission(place);
          } catch (_) {
            return place;
          }
        }),
      );
    }
    if (parsed.term.isEmpty &&
        (parsed.onlyAllowed || parsed.category.isNotEmpty) &&
        (center == null || !center.valid)) {
      throw const MapServiceFailure('내 주변 동반 장소는 위치를 확인하거나 지역 이름을 함께 입력해 주세요.');
    }
    PetPlaceCatalog? catalog;
    PetFoodRegistry? registry;
    try {
      catalog = await (_places ??= loadPlaces());
    } catch (_) {
      _places = null;
    }
    final local =
        catalog?.search(query, center, onlyAllowed: parsed.onlyAllowed) ??
        <PlaceInfo>[];
    final remote = <PlaceInfo>[];
    Object? providerError;
    // General pet discovery is offline. Explicit food/name searches can also
    // match live map points against the official registration list.
    final localOnly =
        parsed.onlyAllowed &&
        parsed.term.isEmpty &&
        (parsed.category.isEmpty ||
            parsed.category == 'civic' ||
            parsed.category == 'shopping' ||
            parsed.category == 'stay');
    if (!localOnly) {
      final suffix = switch (parsed.category) {
        'restaurant' => '식당',
        'cafe' => '카페',
        'civic' => '공공시설',
        'shopping' => '마트',
        'stay' => '숙소',
        _ => '',
      };
      final providerQuery = [
        parsed.term,
        suffix,
      ].where((v) => v.isNotEmpty).join(' ');
      try {
        remote.addAll(
          await delegate.search(
            providerQuery.isEmpty ? query : providerQuery,
            center,
          ),
        );
      } catch (error) {
        providerError = error;
      }
    }
    if (remote.isNotEmpty ||
        parsed.category == 'restaurant' ||
        parsed.category == 'cafe') {
      try {
        registry = await (_registry ??= loadRegistry());
      } catch (_) {
        _registry = null;
      }
    }
    final results = <String, PlaceInfo>{};
    for (final candidate in [...local, ...remote]) {
      final matched = catalog?.match(candidate);
      var place = matched == null
          ? candidate
          : candidate.category == 'park'
          ? candidate.withAdmission(matched.admission!)
          : matched;
      final registered = registry?.match(place);
      // Registration supplies eligibility only; it must not erase a facility's
      // published equipment, area restrictions or explicit denial.
      if (registered != null && place.admission?.hasEvidence != true)
        place = place.withAdmission(registered);
      if (parsed.onlyAllowed && place.admission?.isAllowed != true) continue;
      final identity = matched?.id ?? place.id;
      if (candidate.category == 'park' && matched != null) {
        results[identity] = place;
      } else {
        results.putIfAbsent(identity, () => place);
      }
    }
    if (results.isEmpty && providerError != null) throw providerError;
    if (catalog == null && results.isEmpty && parsed.onlyAllowed) {
      throw const MapServiceFailure('동반 장소 자료를 읽지 못했어요. 잠시 후 다시 시도해 주세요.');
    }
    final found = results.values.toList();
    if (center != null && center.valid)
      found.sort(
        (a, b) => distanceBetween(
          center,
          a.location,
        ).compareTo(distanceBetween(center, b.location)),
      );
    return found.take(60).toList();
  }

  @override
  Future<PlaceInfo> resolveAdmission(PlaceInfo place) async {
    PetPlaceCatalog catalog;
    try {
      catalog = await (_places ??= loadPlaces());
    } catch (_) {
      _places = null;
      throw const MapServiceFailure('동반 장소 자료를 읽지 못했어요. 다시 시도해 주세요.');
    }
    if (place.id.startsWith('tour-pet-') &&
        !catalog.places.any((row) => row.id == place.id)) {
      return place.withAdmission(
        const PetAdmission(
          status: PetAdmissionStatus.unknown,
          conditions:
              '현재 관광공사 자료에서 이 장소를 찾지 못했어요. 표출 중지 또는 자료 조회 문제일 수 있어 동반 가능 여부를 다시 확인해 주세요.',
          sourceName: '한국관광공사 · 현재 자료 재확인 필요',
          sourceUrl: 'https://www.data.go.kr/data/15135102/openapi.do',
        ),
      );
    }
    final policy = catalog.match(place)?.admission;
    var resolved = policy == null ? place : place.withAdmission(policy);
    if ((place.category == 'cafe' || place.category == 'restaurant') &&
        resolved.admission?.hasEvidence != true) {
      try {
        final registry = await (_registry ??= loadRegistry());
        final registered = registry.match(resolved);
        if (registered != null) resolved = resolved.withAdmission(registered);
      } catch (_) {
        _registry = null;
        throw const MapServiceFailure('음식점 동반 등록 자료를 읽지 못했어요. 다시 시도해 주세요.');
      }
    }
    return resolved;
  }

  @override
  Future<List<WalkingRoute>> directions(GeoSample start, PlaceInfo end) =>
      delegate.directions(start, end);
  @override
  Future<void> openPlace(PlaceInfo place) => delegate.openPlace(place);
  void close() {
    generalSearch.close();
    if (safetyProvider case final OsmPedestrianService service) service.close();
    if (delegate case final NationalParkMapService service) {
      service.close();
    } else if (delegate case final AndroidMapService service) {
      service.close();
    }
  }
}

import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import '../models/walk_data.dart';
import 'pet_place_catalog.dart';

class ExplorationTarget {
  final String id, region, badge, notice, sourceUrl;
  final PlaceInfo place;
  const ExplorationTarget({
    required this.id,
    required this.region,
    required this.badge,
    required this.place,
    this.notice = '',
    this.sourceUrl = '',
  });
}

/// Explicitly selected pilot sites. Coordinates and admission come from the
/// existing KTO snapshot, never from guessed entrances or neighborhood names.
class ExplorationCatalog {
  static const pilotPlaceIds = {'tour-pet-126532', 'tour-pet-2613673'};
  final List<ExplorationTarget> targets;
  ExplorationCatalog(Iterable<ExplorationTarget> targets)
    : targets = List.unmodifiable(
        targets.where(
          (t) => t.place.location.valid && t.place.admission?.isAllowed == true,
        ),
      );
  static Future<ExplorationCatalog> load() async {
    return compute(
      parse,
      await rootBundle.loadString('assets/data/pet_tour_places.json'),
      debugLabel: 'exploration-catalog',
    );
  }

  /// Pure parser: mobile runs this away from the UI isolate. Web compute uses
  /// its existing event loop, so it is not claimed as a Web worker optimization.
  static ExplorationCatalog parse(String source) {
    final catalog = PetPlaceCatalog.fromJson(source);
    final specs = [
      (
        id: 'tour-pet-126532',
        region: '몽촌토성역 주변',
        badge: '올림픽공원 산책 친구',
        notice:
            '반려견 잔디밭 출입 금지. 목줄·배변봉투 지참, 맹견 입마개. 공공자료 대표 좌표이며 역 출입구나 허용 산책로 입구 좌표가 아니에요.',
        url: 'https://www.ksponco.or.kr/olympicpark/menu.es?mid=a20101000000',
      ),
      (
        id: 'tour-pet-2613673',
        region: '삼척시',
        badge: '삼척 장미 산책 친구',
        notice:
            '일부 구역만 동반 가능해요. 목줄·입마개 등 아래 원자료의 준비사항과 현장 안내를 확인해 주세요. 공공자료 대표 좌표 주변의 허용 구역에서만 인증해 주세요.',
        url:
            'https://korean.visitkorea.or.kr/detail/ms_detail.do?cotid=f16e1f37-0b20-4d59-b6ad-c06d9d7c0820',
      ),
    ];
    return ExplorationCatalog([
      for (final spec in specs)
        for (final place in catalog.places.where((p) => p.id == spec.id))
          ExplorationTarget(
            id: spec.id,
            region: spec.region,
            badge: spec.badge,
            place: place,
            notice: spec.notice,
            sourceUrl: spec.url,
          ),
    ]);
  }
}

import 'package:flutter/material.dart';
import '../core/ui.dart';
import '../models/walk_data.dart';
import '../models/saved_place.dart';
import '../services/map_service.dart';
import '../services/android_map_service.dart' show MapServiceFailure;
import '../services/walk_session.dart';
import 'place_details.dart';
import '../services/app_controller.dart';

class PlacesSearchPage extends StatefulWidget {
  final AppController controller;
  final MapService maps;
  final WalkSession session;
  final ValueChanged<PlaceInfo> onDestination;
  final VoidCallback onBack;
  final bool visible;
  final ValueChanged<List<PlaceInfo>>? onMap;
  const PlacesSearchPage({
    super.key,
    required this.maps,
    required this.controller,
    required this.session,
    required this.onDestination,
    required this.onBack,
    this.visible = true,
    this.onMap,
  });
  @override
  State<PlacesSearchPage> createState() => _PlacesSearchPageState();
}

class _PlacesSearchPageState extends State<PlacesSearchPage> {
  final query = TextEditingController();
  String category = '전체';
  String savedCategory = '전체';
  static const savedKinds = {
    '카페': {'cafe'},
    '식당': {'restaurant'},
    '공공·문화': {'civic'},
    '마트·쇼핑': {'shopping'},
    '숙소': {'stay', 'hotel'},
    '공원': {'park'},
    '놀이터': {'playground'},
    '동물병원': {'hospital', 'veterinary'},
  };
  bool loading = false, searched = false, savedOnly = false;
  int serial = 0;
  String? error;
  List<PlaceInfo> places = [];
  GeoSample? resultCenter;
  bool nearbyQuery = true, loaded = false;
  int radiusKm = 8, shown = 20;
  final scroll = ScrollController();

  bool get hasFreshLocation {
    final fix = widget.session.current;
    return fix != null &&
        fix.valid &&
        !fix.mocked &&
        DateTime.now().difference(fix.time).abs() <= const Duration(minutes: 2);
  }

  @override
  void initState() {
    super.initState();
    if (widget.visible) scheduleActivation();
  }

  @override
  void didUpdateWidget(covariant PlacesSearchPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.visible && oldWidget.visible) {
      serial++;
      loading = false;
    }
    if (widget.visible &&
        !oldWidget.visible &&
        (!loaded || (nearbyQuery && !hasFreshLocation)))
      scheduleActivation();
  }

  void scheduleActivation() =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.visible && !savedOnly) search();
      });

  @override
  void dispose() {
    serial++;
    scroll.dispose();
    query.dispose();
    super.dispose();
  }

  Future<void> search({bool refreshLocation = false}) async {
    if (savedOnly) {
      setState(() {});
      return;
    }
    final term = query.text.trim();
    final chosenCategory = category;
    final suffix = switch (chosenCategory) {
      '전체' => '',
      '공원' => '공원',
      '놀이터' => '반려견 놀이터',
      '동물병원' => '동물병원',
      '공공·문화' => '공공시설',
      '마트·쇼핑' => '마트',
      _ => category,
    };
    final effectiveTerm = [
      term,
      if (category != '공원' && !query.text.trim().endsWith('공원')) '반려동물 동반',
      suffix,
    ].where((value) => value.isNotEmpty).join(' ');
    final request = ++serial;
    setState(() {
      loading = true;
      error = null;
      searched = true;
      loaded = false;
      places = [];
      shown = 20;
    });
    try {
      if (term.isEmpty && (refreshLocation || !hasFreshLocation)) {
        if (!await widget.session.locate().timeout(
          const Duration(seconds: 25),
        )) {
          if (mounted && request == serial)
            setState(
              () => error =
                  widget.session.error ?? '현재 위치를 확인하거나 지역을 함께 입력해 주세요.',
            );
          return;
        }
      }
      if (!mounted || request != serial) return;
      final center = hasFreshLocation ? widget.session.current : null;
      final results =
          (await widget.maps
                  .search(effectiveTerm, center)
                  .timeout(const Duration(seconds: 30)))
              .where((place) {
                if (chosenCategory == '공원') return place.isMapDiscoverable;
                if (place.admission?.isAllowed != true) return false;
                return chosenCategory != '전체' ||
                    !const {
                      'park',
                      'playground',
                      'hospital',
                      'veterinary',
                    }.contains(place.category);
              })
              .toList();
      if (center != null)
        results.sort(
          (a, b) => distanceBetween(
            center,
            a.location,
          ).compareTo(distanceBetween(center, b.location)),
        );
      if (mounted && request == serial) {
        setState(() {
          places = results;
          resultCenter = center;
          nearbyQuery = term.isEmpty;
          loaded = true;
        });
      }
    } catch (failure) {
      if (mounted && request == serial)
        setState(
          () => error = failure is MapServiceFailure
              ? failure.message
              : '장소 검색을 완료하지 못했어요. 기기의 네트워크와 지도 서비스를 확인해 주세요.',
        );
    } finally {
      if (mounted && request == serial) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final savedPlaces = widget.controller.data.savedPlaces.values
          .where(
            (saved) =>
                savedCategory == '전체' ||
                (savedKinds[savedCategory]?.contains(saved.place.category) ??
                    false),
          )
          .where(
            (s) =>
                query.text.trim().isEmpty ||
                '${s.place.displayName} ${s.place.address} ${s.note}'
                    .toLowerCase()
                    .contains(query.text.trim().toLowerCase()),
          )
          .map((s) => s.place)
          .toList();
      final filtered = savedOnly
          ? savedPlaces
          : places
                .where(
                  (place) =>
                      !nearbyQuery ||
                      resultCenter == null ||
                      distanceBetween(resultCenter!, place.location) <=
                          radiusKm * 1000,
                )
                .toList();
      final visible = filtered.take(shown).toList();
      return ListView(
        key: const PageStorageKey('nearby-places-list'),
        controller: scroll,
        padding: const EdgeInsets.all(20),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: BackButton(onPressed: widget.onBack),
          ),
          Wrap(
            spacing: AppSpace.md,
            runSpacing: AppSpace.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '내 주변 동반 매장',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              if (widget.onMap != null)
                TextButton.icon(
                  onPressed:
                      (!savedOnly && (loading || error != null)) ||
                          filtered.isEmpty
                      ? null
                      : () => widget.onMap!(List.unmodifiable(filtered)),
                  icon: const Icon(Icons.map_outlined),
                  label: const Text('지도 보기'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '공개 동반 자료를 기준으로 보여드려요. 방문 전 지점별 입장 조건을 확인해 주세요.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: false,
                label: Text('주변 매장'),
                icon: Icon(Icons.search),
              ),
              ButtonSegment(
                value: true,
                label: Text('즐겨찾기'),
                icon: Icon(Icons.star_border),
              ),
            ],
            selected: {savedOnly},
            onSelectionChanged: (v) {
              setState(() {
                savedOnly = v.first;
                shown = 20;
              });
              if (!savedOnly && !searched) search();
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: query,
            onChanged: (_) {
              if (savedOnly) setState(() {});
            },
            onSubmitted: (_) => search(),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: '지역 · 매장 이름 검색',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                tooltip: '검색',
                onPressed: loading ? null : () => search(),
                icon: const Icon(Icons.arrow_forward),
              ),
            ),
          ),
          if (!savedOnly && category == '공원')
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text('공원 위치는 공공데이터 기준이며 동반 규정은 별도로 확인해 주세요.'),
            ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final c in [
                  '전체',
                  '카페',
                  '식당',
                  '공공·문화',
                  '마트·쇼핑',
                  '숙소',
                  '공원',
                  '놀이터',
                  '동물병원',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: AppChipLabel(c),
                      selected: (savedOnly ? savedCategory : category) == c,
                      onSelected: loading && !savedOnly
                          ? null
                          : (_) {
                              if (savedOnly) {
                                setState(() => savedCategory = c);
                                return;
                              }
                              setState(() {
                                category = c;
                              });
                              search();
                            },
                    ),
                  ),
              ],
            ),
          ),
          if (!savedOnly && (nearbyQuery || !searched))
            Wrap(
              spacing: 8,
              children: [
                for (final km in [1, 3, 8])
                  ChoiceChip(
                    label: Text('$km km'),
                    selected: radiusKm == km,
                    onSelected: loading
                        ? null
                        : (_) => setState(() {
                            radiusKm = km;
                            shown = 20;
                          }),
                  ),
              ],
            ),
          if (!savedOnly)
            TextButton.icon(
              onPressed: loading
                  ? null
                  : () {
                      query.clear();
                      search(refreshLocation: true);
                    },
              icon: const Icon(Icons.near_me_outlined),
              label: const Text('현재 위치 주변에서 찾기'),
            ),
          if (loading && !savedOnly) const LinearProgressIndicator(),
          if (error != null && !savedOnly)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(error!, style: const TextStyle(color: Colors.brown)),
                const Text('위치 접근이 어렵다면 위 검색창에 지역·매장 이름을 입력해 주세요.'),
                TextButton(
                  onPressed: () => search(),
                  child: const Text('다시 시도'),
                ),
              ],
            ),
          if (!savedOnly && searched && !loading && error == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                nearbyQuery
                    ? '내 주변 $radiusKm km · ${filtered.length}곳 · 가까운 순 (직선거리)'
                    : '지역·이름 검색 결과 ${filtered.length}곳 · 최대 60곳',
              ),
            ),
          if (!searched && !savedOnly)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text('검색어를 입력하거나 장소 종류를 선택해 주세요.'),
            ),
          if (savedOnly && visible.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                '저장한 장소가 없거나 검색어에 맞는 즐겨찾기가 없어요. 장소 상세에서 별을 눌러 저장할 수 있어요.',
              ),
            ),
          if (!savedOnly &&
              searched &&
              !loading &&
              error == null &&
              filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                '해당 조건의 공개 자료를 찾지 못했어요. 자료에 없다는 것이 동반 불가를 뜻하지는 않아요. 검색 반경을 넓히거나 지역·시설 이름을 바꿔 주세요.',
              ),
            ),
          for (final place in visible)
            Card(
              color: beige,
              elevation: 0,
              child: ListTile(
                leading: Icon(placeCategoryIcon(place.category)),
                title: Text(place.displayName),
                subtitle: Text(
                  [
                    if (resultCenter != null)
                      '직선거리 ${(distanceBetween(resultCenter!, place.location) / 1000).toStringAsFixed(1)} km',
                    place.address,
                    savedKinds.entries
                            .where((e) => e.value.contains(place.category))
                            .firstOrNull
                            ?.key ??
                        '동반 장소',
                    place.admission?.label ?? '동반 여부 미확인',
                    place.admission?.hasTransportInfo == true
                        ? place.admission!.transportRule
                        : '이동장·유모차 조건 확인 필요',
                    if (place.admission?.areaRule.isNotEmpty == true)
                      place.admission!.areaRule,
                    if (place.admission?.sizeRule.isNotEmpty == true)
                      place.admission!.sizeRule,
                    if (place.admission?.hasEvidence == true)
                      '출처: ${place.admission!.sourceName}',
                    place.admission?.referenceDate == null
                        ? '자료 기준일 확인 필요'
                        : '자료 기준일 ${dateLabel(place.admission!.referenceDate!)}',
                    if (savedOnly &&
                        widget
                                .controller
                                .data
                                .savedPlaces[place.id]
                                ?.preparedAt !=
                            null)
                      widget.controller.data.savedPlaces[place.id]!.preparedOn(
                            DateTime.now(),
                          )
                          ? '오늘 준비 ${widget.controller.data.savedPlaces[place.id]!.preparation.length}/${SavedPlace.preparationItems.length}'
                          : '준비 상태 다시 확인',
                  ].join('\n'),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  sheetAnimationStyle: modalMotion(context),
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (context) => PlaceDetails(
                    place: place,
                    maps: widget.maps,
                    controller: widget.controller,
                    onRoute: (resolved) {
                      Navigator.pop(context);
                      widget.onDestination(resolved);
                    },
                  ),
                ),
              ),
            ),
          if (visible.length < filtered.length)
            OutlinedButton(
              onPressed: () => setState(() => shown += 20),
              child: const Text('매장 더 보기'),
            ),
          if (!savedOnly && places.length >= 60)
            const Text('한 번에 최대 60곳을 조회해요. 지역·카테고리로 검색 범위를 좁혀 주세요.'),
        ],
      );
    },
  );
}

import '../services/android_map_service.dart';
import 'place_details.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import '../core/ui.dart';
import '../core/korea.dart';
import '../models/walk_data.dart';
import '../services/app_controller.dart';
import '../services/map_service.dart';
import '../services/pet_place_catalog.dart';
import '../services/nearby_walk_planner.dart';
import '../services/route_safety.dart';
import '../services/walk_session.dart';
import '../services/walk_navigation.dart';
import '../services/source_link.dart';
import 'dart:async';
import '../services/navigation_voice.dart';
import '../services/mobile_navigation_speaker.dart';
import '../widgets/walk_map.dart';
import 'history_page.dart';
import 'walk_history_page.dart';
import '../widgets/map_explorer_layout.dart';

class WalkingPage extends StatefulWidget {
  final AppController controller;
  final WalkSession session;
  final MapService maps;
  final bool visible;
  final NavigationSpeaker? navigationSpeaker;
  const WalkingPage({
    super.key,
    required this.controller,
    required this.session,
    required this.maps,
    this.visible = true,
    this.navigationSpeaker,
  });
  @override
  State<WalkingPage> createState() => WalkingPageState();
}

class WalkingPageState extends State<WalkingPage> with WidgetsBindingObserver {
  final query = TextEditingController();
  List<PlaceInfo> places = [];
  List<PlaceInfo> nearbyCandidates = [];
  List<WalkingRoute> routes = [];
  List<WalkingRoute> returnRoutes = [];
  int selectedRoute = 0, centerRequest = 0, _request = 0;
  int focusRequest = 0;
  bool loading = false, finishing = false;
  bool discoveredNearby = false;
  String? error;
  String? nearbySummary;
  String? safetyNotice;
  PlaceInfo? destination;
  GeoSample? nearbyCenter;
  late int nearbyMinutes;
  DateTime? lastReroute;
  WalkNavigator? navigator;
  GeoSample? routeOrigin;
  bool returningHome = false;
  bool routeIsReturnOnly = false;
  late final NavigationSpeaker speaker;
  late final NavigationVoice voice;
  bool foreground = true;
  bool detached = false;
  List<PlaceInfo> get mapPlaces {
    final center = nearbyCenter ?? widget.session.current;
    final publicPlaces =
        <String, PlaceInfo>{
              // Explicit results lead camera focus; nearby exploration markers
              // remain context and must not redirect a remote-region search.
              if (nearbyCenter == null)
                for (final place in places) place.id: place,
              if (center != null)
                for (final target
                    in widget.controller.explorationCatalog.targets)
                  if (distanceBetween(center, target.place.location) <= 8000)
                    target.place.id: target.place,
              if (nearbyCenter != null)
                for (final place in nearbyCandidates) place.id: place,
              for (final place in places) place.id: place,
            }.values
            .where((place) => place.isMapDiscoverable || place.isEphemeral)
            .toList();
    return [
      ...publicPlaces,
      for (final record in widget.controller.data.realWalks)
        if (record.memoryPlace case final place?)
          if (center == null || distanceBetween(center, place.location) <= 8000)
            place,
    ];
  }

  @override
  void initState() {
    super.initState();
    speaker = widget.navigationSpeaker ?? MobileNavigationSpeaker();
    voice = NavigationVoice(speaker);
    if (speaker is MobileNavigationSpeaker) {
      (speaker as MobileNavigationSpeaker).onFailure = voice.reportFailure;
    }
    nearbyMinutes = nearbyTargetMinutes(
      widget.controller.data.pet?.size ?? '소형견',
    );
    widget.session.addListener(handleNavigationUpdate);
    WidgetsBinding.instance.addObserver(this);
    if (widget.visible) scheduleMapActivation();
  }

  WalkingRoute? get plannedRoute {
    if (routes.isEmpty) return null;
    return _courseAt(selectedRoute);
  }

  WalkingRoute _courseAt(int index) {
    if (routeIsReturnOnly) return routes[index];
    final outward = routes[index];
    final back =
        returnRoutes.elementAtOrNull(index) ?? returnRoutes.firstOrNull;
    final key = (outward, back);
    if (_courses.containsKey(key)) return _courses[key]!;
    if (_courses.length >= 4) {
      _courses.clear();
      _reports.clear();
    }
    return _courses[key] = roundTripRoute(outward, returning: back);
  }

  // Route responses are immutable in this page; reroutes replace the objects.
  final _courses = <(WalkingRoute, WalkingRoute?), WalkingRoute>{};
  final _reports = <WalkingRoute, RouteSafetyReport>{};
  RouteSafetyReport reportFor(WalkingRoute route) {
    final cached = _reports[route];
    if (cached != null) return cached;
    if (_reports.length >= 8) _reports.clear();
    return _reports[route] = assessWalkingRoute(route);
  }

  GeoSample? _guidanceFix;
  WalkingRoute? _guidanceRoute;
  WalkNavigator? _guidanceNavigator;
  WalkGuidance? _guidance;
  WalkGuidance guidanceFor(WalkingRoute route, GeoSample current) {
    if (!identical(_guidanceFix, current) ||
        !identical(_guidanceRoute, route) ||
        !identical(_guidanceNavigator, navigator)) {
      _guidanceFix = current;
      _guidanceRoute = route;
      _guidanceNavigator = navigator;
      _guidance =
          navigator?.update(current) ?? navigationGuidance(route, current);
    }
    return _guidance!;
  }

  void handleNavigationUpdate() {
    updateVoice();
    final route = plannedRoute, current = widget.session.current;
    if (route == null ||
        current == null ||
        destination == null ||
        widget.session.status != WalkStatus.recording ||
        loading) {
      return;
    }
    if (distanceBetween(current, destination!.location) <= 30)
      returningHome = true;
    final guidance = guidanceFor(route, current);
    final now = DateTime.now();
    if (guidance.offRoute &&
        (lastReroute == null ||
            now.difference(lastReroute!) > const Duration(seconds: 45))) {
      lastReroute = now;
      final target = destination;
      final request = _request;
      // Location callbacks continue without frames while the screen is locked.
      scheduleMicrotask(() {
        if (mounted &&
            target != null &&
            destination == target &&
            request == _request &&
            widget.session.isRecording) {
          if (plannedRoute?.safetyPreferred == true) {
            findSafetyRoute(rerouting: true);
          } else {
            routeTo(target, closeSheet: false, rerouting: true);
          }
        }
      });
    }
  }

  void updateVoice() {
    final route = plannedRoute, current = widget.session.current;
    final guidance = route == null || current == null
        ? null
        : guidanceFor(route, current);
    unawaited(
      voice.update(
        route,
        guidance,
        current,
        active:
            !detached &&
            widget.session.isRecording &&
            ((widget.visible && foreground) ||
                widget.session.backgroundTrackingActive),
      ),
    );
  }

  void applyNearbyMinutes(int minutes) {
    final center = nearbyCenter;
    if (center == null) return;
    final selection = selectNearbyWalkPlacesForMinutes(
      center,
      nearbyCandidates,
      minutes,
    );
    setState(() {
      nearbyMinutes = minutes;
      places = selection.places;
      nearbySummary = selection.usedFallback
          ? '왕복 $minutes분 이내 장소가 없어 가장 가까운 후보를 보여드려요.'
          : '예상 왕복 $minutes분 이내 ${places.length}곳을 가까운 순서로 보여드려요.';
      centerRequest++;
    });
    widget.session.places = places;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.session.removeListener(handleNavigationUpdate);
    if (speaker is MobileNavigationSpeaker) {
      (speaker as MobileNavigationSpeaker).onFailure = null;
    }
    voice.dispose();
    query.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant WalkingPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible && !oldWidget.visible) scheduleMapActivation();
    if (!widget.visible && !widget.session.backgroundTrackingActive) {
      unawaited(voice.suspend());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    foreground = state == AppLifecycleState.resumed;
    detached = state == AppLifecycleState.detached;
    if (detached || (!foreground && !widget.session.backgroundTrackingActive)) {
      unawaited(voice.suspend());
    } else {
      updateVoice();
    }
    if (state == AppLifecycleState.resumed && widget.visible && !loading)
      scheduleMapActivation();
  }

  void scheduleMapActivation() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.visible) activateMap();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> activateMap() async {
    if (loading) return;
    if (!discoveredNearby && destination == null && query.text.trim().isEmpty) {
      await discoverNearby();
      return;
    }
    // Refresh the map camera without replacing the user's search or route.
    final request = ++_request;
    setState(() {
      loading = true;
      error = null;
    });
    final located = await widget.session.locate();
    if (!mounted || request != _request) return;
    setState(() {
      loading = false;
      if (located) {
        centerRequest++;
      } else {
        error = widget.session.error ?? '현재 위치를 확인하지 못했어요.';
      }
    });
  }

  /// Explicit home/nav map action. A selected place transfer uses showPlaceList
  /// instead; an active walk must keep its selected route and navigation.
  Future<void> openNearbyMap() async {
    if (widget.session.hasWalk) {
      await activateMap();
      return;
    }
    _request++;
    setState(() {
      loading = false;
      query.clear();
      destination = null;
      routes = [];
      returnRoutes = [];
      navigator = null;
      routeOrigin = null;
      returningHome = routeIsReturnOnly = false;
      nearbyCenter = null;
      discoveredNearby = false;
      nearbySummary = safetyNotice = null;
      places = [];
      nearbyCandidates = [];
      if (widget.session.current?.valid == true) centerRequest++;
    });
    await discoverNearby();
  }

  /// Reuse a selected list without searching again or replacing an active route.
  void showPlaceList(List<PlaceInfo> results) {
    _request++;
    setState(() {
      places = results.where((p) => p.isMapDiscoverable).toList();
      nearbyCandidates = [];
      nearbyCenter = null;
      discoveredNearby = true;
      nearbySummary = '동반 장소 목록 ${places.length}곳';
      focusRequest++;
      loading = false;
      error = null;
    });
    widget.session.places = places;
  }

  Future<void> discoverNearby() async {
    if (loading || discoveredNearby) return;
    final request = ++_request;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      if (!await widget.session.locate()) {
        if (mounted && request == _request) {
          setState(() => error = widget.session.error ?? '현재 위치를 확인하지 못했어요.');
        }
        return;
      }
      if (!mounted || request != _request) return;
      final center = widget.session.current;
      if (center == null) {
        setState(() => error = '현재 위치를 확인하면 주변 산책 장소를 보여드려요.');
        return;
      }
      if (!isInKorea(center.latitude, center.longitude)) {
        setState(() => error = '현재 위치가 국내 지도 범위를 벗어났어요. 국내 장소를 검색해 주세요.');
        return;
      }
      // Show the location immediately; nearby searches may take longer.
      setState(() => centerRequest++);
      // The bundled catalog covers all kinds. Initial discovery must not wait
      // for optional external POI services or treat their outages as no data.
      final maps = widget.maps;
      final results = maps is NearbyPlaceProvider
          ? await (maps as NearbyPlaceProvider).discoverNearby(center)
          : await maps.search('반려동물 동반', center);
      final unique = <String, PlaceInfo>{};
      for (final place in results) {
        if (!place.isMapDiscoverable) continue;
        unique.putIfAbsent(place.id, () => place);
      }
      if (mounted && request == _request) {
        final dogSize = widget.controller.data.pet?.size ?? '소형견';
        final selection = selectNearbyWalkPlaces(
          center,
          unique.values,
          dogSize,
        );
        setState(() {
          nearbyCandidates = unique.values.toList();
          nearbyCenter = center;
          nearbyMinutes = selection.targetMinutes;
          places = selection.places;
          discoveredNearby = true;
          nearbySummary = places.isEmpty
              ? null
              : selection.usedFallback
              ? '$dogSize 권장 왕복 ${selection.targetMinutes}분 이내 장소가 없어 가장 가까운 후보를 보여드려요.'
              : '$dogSize 기준 예상 왕복 ${selection.targetMinutes}분 이내 장소를 가까운 순서로 보여드려요.';
          if (unique.isEmpty) {
            error = '표시할 주변 공원이나 동반 장소가 없어요. 미확인 가게는 표시하지 않아요.';
          }
        });
        widget.session.places = places;
      }
    } catch (failure) {
      if (mounted && request == _request)
        setState(
          () => error = failure is MapServiceFailure
              ? failure.message
              : '주변 동반 장소 자료를 불러오지 못했어요. 내 주변을 눌러 다시 시도해 주세요.',
        );
    } finally {
      if (mounted && request == _request) setState(() => loading = false);
    }
  }

  Future<void> search() async {
    if (query.text.trim().isEmpty) return;
    final text = query.text.trim();
    final parsed = PetPlaceQuery(text);
    final clean = PetPlaceQuery.clean(text);
    final effective = clean.endsWith('공원')
        ? clean
        : parsed.onlyAllowed
        ? text
        : '반려동물 동반 $text';
    final request = ++_request;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final general =
          widget.maps is GeneralPlaceProvider &&
          !parsed.onlyAllowed &&
          !clean.endsWith('공원');
      final current = widget.session.current;
      final searchCenter =
          current != null &&
              current.valid &&
              isInKorea(current.latitude, current.longitude)
          ? current
          : null;
      final found =
          (await (general
                  ? (widget.maps as GeneralPlaceProvider).searchGeneral(
                      text,
                      searchCenter,
                    )
                  : widget.maps.search(effective, searchCenter)))
              .where(
                (place) =>
                    place.isMapDiscoverable || (general && place.isEphemeral),
              )
              .toList();
      if (mounted && request == _request) {
        setState(() {
          places = found;
          focusRequest++;
          nearbySummary = general
              ? '카카오 검색 최대 15곳 · 발자국은 동반 확인 장소예요. 일반 표시는 동반 허용을 뜻하지 않아요.'
              : null;
          nearbyCandidates = [];
          nearbyCenter = null;
          if (found.isEmpty) {
            error = general
                ? '검색 결과가 없어요. 지역명이나 정확한 가게 이름을 함께 입력해 주세요.'
                : '표시할 공원이나 동반 장소를 찾지 못했어요. 미확인 가게는 표시하지 않아요.';
          }
        });
        widget.session.places = found;
      }
    } catch (e) {
      if (mounted && request == _request)
        setState(
          () => error = e is MapServiceFailure
              ? e.message
              : '장소를 검색하지 못했어요. 네트워크와 지도 연결을 확인해 주세요.',
        );
    } finally {
      if (mounted && request == _request) setState(() => loading = false);
    }
  }

  Future<void> routeTo(
    PlaceInfo place, {
    bool closeSheet = true,
    bool rerouting = false,
  }) async {
    if (closeSheet) Navigator.maybePop(context);
    if (!places.any((p) => p.id == place.id)) places = [place, ...places];
    if (widget.session.current == null) {
      await widget.session.locate();
      if (!mounted) return;
    }
    final current = widget.session.current;
    if (current == null) {
      feedback(context, '현재 위치를 먼저 확인해 주세요.');
      return;
    }
    if (DateTime.now().difference(current.time) > const Duration(minutes: 2)) {
      await widget.session.locate();
      if (!mounted) return;
    }
    final request = ++_request;
    if (!rerouting) {
      routeOrigin = widget.session.current;
      returningHome = false;
      routeIsReturnOnly = false;
      navigator = null;
    }
    setState(() {
      loading = true;
      error = null;
      destination = place;
      routes = [];
      returnRoutes = [];
      selectedRoute = 0;
      safetyNotice = null;
    });
    try {
      final start = widget.session.current!;
      final home = PlaceInfo(
        id: 'walk-start',
        name: '출발 위치',
        address: '',
        category: 'start',
        location: routeOrigin ?? start,
        fetchedAt: DateTime.now(),
        source: '기기 위치',
      );
      final found = await widget.maps.directions(
        start,
        returningHome ? home : place,
      );
      var returning = <WalkingRoute>[];
      if (found.isNotEmpty && !returningHome) {
        try {
          returning = await widget.maps.directions(place.location, home);
          if (rerouting && returning.isEmpty) {
            throw StateError('귀환 경로를 제공하지 못했어요.');
          }
        } catch (_) {
          // Reversing a rerouted outward leg would return to the wrong start.
          if (rerouting) rethrow;
          returning = [];
        }
      }
      if (mounted && request == _request)
        setState(() {
          routes = found;
          returnRoutes = returning;
          routeIsReturnOnly = returningHome;
          final planned = plannedRoute;
          if (planned != null) {
            navigator = WalkNavigator(planned, origin: routeOrigin ?? start);
          }
          if (found.isEmpty) error = '이 지역의 도보 경로를 제공하지 못해요. 다른 목적지를 선택해 주세요.';
        });
    } catch (_) {
      if (mounted && request == _request)
        setState(
          () =>
              error = '도보 경로를 가져오지 못했어요. 이 지역에서는 제공되지 않거나 네트워크 연결이 필요할 수 있어요.',
        );
    } finally {
      if (mounted && request == _request) setState(() => loading = false);
    }
  }

  Future<void> findSafetyRoute({bool rerouting = false}) async {
    final maps = widget.maps;
    final target = destination;
    if (loading || target == null || maps is! SafetyRouteProvider) return;
    final request = ++_request;
    setState(() {
      loading = true;
      safetyNotice = null;
    });
    try {
      var current = widget.session.current;
      if (current == null ||
          DateTime.now().difference(current.time).abs() >
              const Duration(seconds: 30)) {
        if (!await widget.session.locate())
          throw StateError('현재 위치를 확인하지 못했어요.');
        current = widget.session.current;
      }
      if (!mounted || request != _request || current == null) return;
      final home = PlaceInfo(
        id: 'walk-start',
        name: '출발 위치',
        address: '',
        category: 'start',
        location: routeOrigin ?? current,
        fetchedAt: DateTime.now(),
        source: '기기 위치',
      );
      final isReturn = returningHome;
      final outward = await (maps as SafetyRouteProvider).safetyDirections(
        current,
        isReturn ? home : target,
      );
      if (!mounted || request != _request) return;
      final preferred = outward.preferred;
      if (preferred == null ||
          preferred.safety?.complete != true ||
          assessWalkingRoute(preferred).level != RouteSafetyLevel.preferred) {
        setState(() {
          safetyNotice = preferred == null
              ? outward.notice
              : '경로 안내에 위험 표현이 있어 안전 우선 후보로 추천하지 않아요.';
          if (rerouting) {
            routes = [];
            returnRoutes = [];
            navigator = null;
          }
        });
        return;
      }
      final returning = isReturn
          ? null
          : await (maps as SafetyRouteProvider).safetyDirections(
              target.location,
              home,
            );
      if (!mounted || request != _request) return;
      final back = returning?.preferred;
      if (!isReturn &&
          (back == null ||
              back.safety?.complete != true ||
              assessWalkingRoute(back).level != RouteSafetyLevel.preferred)) {
        setState(() {
          safetyNotice =
              '귀환 보행 자료가 부족해 왕복 안전 우선 후보를 제공하지 않아요. ${returning?.notice ?? ''}';
          if (rerouting) {
            routes = [];
            returnRoutes = [];
            navigator = null;
          }
        });
        return;
      }
      setState(() {
        final fast = outward.fastest;
        final fastBack = returning?.fastest;
        bool differs(WalkingRoute a, WalkingRoute b) {
          if ((a.meters - b.meters).abs() > 1 ||
              (a.seconds - b.seconds).abs() > 1 ||
              a.samples.length != b.samples.length)
            return true;
          for (var i = 0; i < a.samples.length; i++) {
            if (a.samples[i].latitude != b.samples[i].latitude ||
                a.samples[i].longitude != b.samples[i].longitude)
              return true;
          }
          return false;
        }

        final hasComparison =
            fast != null &&
            (isReturn || fastBack != null) &&
            (differs(fast, preferred) ||
                (!isReturn &&
                    fastBack != null &&
                    back != null &&
                    differs(fastBack, back)));
        routes = [preferred, if (hasComparison) fast];
        returnRoutes = [
          if (back != null) back,
          if (hasComparison && fastBack != null) fastBack,
        ];
        selectedRoute = 0;
        routeIsReturnOnly = isReturn;
        routeOrigin ??= current;
        safetyNotice = hasComparison
            ? outward.notice
            : '${outward.notice}\n현재 자료에서 빠른 경로와 같은 코스예요.';
        error = null;
        navigator = WalkNavigator(plannedRoute!, origin: routeOrigin!);
      });
    } catch (_) {
      if (mounted && request == _request)
        setState(() {
          safetyNotice = '안전 우선 자료를 확인하지 못했어요. 실제 통행 표지를 확인하고 다시 시도해 주세요.';
          if (rerouting) {
            routes = [];
            returnRoutes = [];
            navigator = null;
          }
        });
    } finally {
      if (mounted && request == _request) setState(() => loading = false);
    }
  }

  Future<void> showPlace(PlaceInfo place) async {
    await showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: modalMotion(context),
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => PlaceDetails(
        place: place,
        maps: widget.maps,
        controller: widget.controller,
        onRoute: (resolved) => routeTo(resolved),
      ),
    );
  }

  Widget placeStrip(String title, List<PlaceInfo> items, {IconData? icon}) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (icon != null) Icon(icon, size: 20, color: forest),
              if (icon != null) const SizedBox(width: 7),
              Expanded(
                child: Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (final place in items)
            Card(
              key: ValueKey('suggestion-${place.id}'),
              elevation: 0,
              color: Colors.white,
              child: ListTile(
                contentPadding: const EdgeInsets.all(12),
                leading: Icon(placeCategoryIcon(place.category), color: forest),
                title: Text(
                  place.displayName,
                  softWrap: true,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  [
                    place.admission?.label ?? '동반 여부 미확인',
                    if (place.admission?.hasTransportInfo == true)
                      '유모차·이동장 관련 조건 있음',
                    if (widget.session.current == null)
                      place.category
                    else
                      '예상 왕복 ${estimatedRoundTripMinutes(widget.session.current!, place).ceil()}분',
                  ].join('\n'),
                  softWrap: true,
                ),
                onTap: () => showPlace(place),
              ),
            ),
        ],
      ),
    );
  }

  Widget explorerSearch() => Material(
    color: paper,
    elevation: 3,
    shadowColor: const Color(0x160D2917),
    borderRadius: BorderRadius.circular(20),
    child: TextField(
      controller: query,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => search(),
      decoration: InputDecoration(
        hintText: '공원 · 카페 · 목적지 검색',
        prefixIcon: const Icon(Icons.search_rounded, color: forest, size: 22),
        suffixIcon: IconButton(
          tooltip: '검색',
          onPressed: loading ? null : search,
          icon: const Icon(Icons.arrow_forward_rounded, size: 20),
        ),
        filled: true,
        fillColor: paper,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 16,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );

  Widget explorerFilters() => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        ActionChip(
          avatar: const Icon(Icons.near_me_outlined, size: 16),
          label: const AppChipLabel('내 주변'),
          onPressed: loading
              ? null
              : () {
                  discoveredNearby = false;
                  discoverNearby();
                },
        ),
        const SizedBox(width: 8),
        for (final entry in const {
          '동반 가능': Icons.pets_outlined,
          '공원': Icons.park_outlined,
          '음식점': Icons.restaurant_outlined,
          '카페': Icons.local_cafe_outlined,
          '공공·문화': Icons.account_balance_outlined,
          '마트·쇼핑': Icons.shopping_cart_outlined,
          '동물병원': Icons.local_hospital_outlined,
        }.entries) ...[
          const SizedBox(width: 8),
          ActionChip(
            avatar: Icon(entry.value, size: 16),
            label: AppChipLabel(entry.key),
            onPressed: loading
                ? null
                : () async {
                    query.text = switch (entry.key) {
                      '동반 가능' => '반려동물 동반',
                      '음식점' => '식당',
                      '공공·문화' => '공공시설',
                      '마트·쇼핑' => '마트',
                      _ => entry.key,
                    };
                    if (widget.session.current == null &&
                        !await widget.session.locate())
                      return;
                    if (mounted) await search();
                  },
          ),
        ],
      ],
    ),
  );

  Widget explorerHeading() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      children: [
        Expanded(
          child: Text('함께 걷는 길', style: Theme.of(context).textTheme.titleLarge),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: mist,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (loading) ...[
                const SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(
                    key: ValueKey('map-refresh-progress'),
                    strokeWidth: 2,
                    color: forest,
                    semanticsLabel: '지도 정보 업데이트 중',
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                loading
                    ? '업데이트 중'
                    : places.isEmpty
                    ? '산책 준비'
                    : '${places.length}곳',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: forest,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Future<bool?> begin() async {
    if (widget.session.status != WalkStatus.idle) return false;
    final agreed = await confirm(
      context,
      '산책 위치 기록',
      '산책 중 위치·시간·이동 경로를 이 기기에 저장해요. 종료하면 위치 수집을 멈추며, 마이에서 기록을 삭제할 수 있어요.\n\n${widget.controller.data.backgroundLocation ? '화면을 잠가도 산책 중 위치 기록을 이어갑니다.' : '앱을 벗어나면 자동으로 일시정지해요. 마이에서 잠금 화면 기록을 켤 수 있어요.'}',
      action: '동의하고 시작',
    );
    if (!agreed || !mounted) return null;
    return widget.session.start();
  }

  Future<void> finish() async {
    if (finishing) return;
    if (!await confirm(
          context,
          '산책을 마칠까요?',
          '현재까지 기록한 경로와 시간을 저장해요.',
          action: '산책 종료',
        ) ||
        !mounted)
      return;
    setState(() => finishing = true);
    final result = await widget.session.finish();
    if (!mounted) return;
    setState(() {
      finishing = false;
      if (result != null) {
        routes = [];
        returnRoutes = [];
        navigator = null;
        destination = null;
        returningHome = false;
        routeIsReturnOnly = false;
      }
    });
    if (result != null)
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => WalkResultPage(
            record: result,
            controller: widget.controller,
            offerMemoryPhoto: true,
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.session,
    builder: (context, _) {
      final walk = widget.session,
          active = walk.status == WalkStatus.recording,
          waiting =
              walk.status == WalkStatus.locating ||
              walk.status == WalkStatus.saving ||
              finishing,
          safetyReports = [
            for (var i = 0; i < routes.length; i++) reportFor(_courseAt(i)),
          ],
          planned = plannedRoute,
          guidance = planned == null || walk.current == null
              ? null
              : guidanceFor(planned, walk.current!),
          visiblePlaces = mapPlaces,
          pointPlaces = places
              .where((place) => place.isMapDiscoverable && place.rewardEligible)
              .toList(),
          recommendedPlaces = places
              .where(
                (place) =>
                    (place.isMapDiscoverable || place.isEphemeral) &&
                    !place.rewardEligible,
              )
              .toList(),
          recentVisits = widget.controller.data.realWalks.reversed
              .expand((record) => record.visits.reversed)
              .map((visit) => visit.name)
              .toSet()
              .take(8)
              .toList();
      return MapExplorerLayout(
        map: WalkMap(
          navigationLabel: guidance == null
              ? null
              : '${guidance.offRoute ? '경로를 벗어났어요. 주변 통행로를 확인해 주세요.' : guidance.instruction}\n남은 ${(guidance.remainingMeters / 1000).toStringAsFixed(2)}km · 약 ${(guidance.remainingSeconds / 60).ceil()}분',
          navigationActive:
              active && planned != null && planned.samples.length > 1,
          showBadge: false,
          enabled: widget.visible,
          samples: walk.samples,
          current: walk.current,
          route: planned?.samples ?? const [],
          places: visiblePlaces,
          placeLabels: {
            for (final record in widget.controller.data.realWalks)
              if (record.memoryPlace case final place?)
                place.id: record.memoryCaption,
            if (walk.current case final current?)
              for (final place in visiblePlaces)
                if (place.category != 'memory')
                  place.id:
                      '왕복 약 ${estimatedRoundTripMinutes(current, place).ceil()}분',
            for (final target in widget.controller.explorationCatalog.targets)
              target.place.id:
                  widget.controller.data.exploration.containsKey(target.id)
                  ? '탐험 배지 획득'
                  : '미방문 · 탐험 배지 대상',
          },
          centerRequest: centerRequest,
          focusRequest: focusRequest,
          focusPlaces: nearbyCenter == null && places.isNotEmpty,
          routeColor: routes.isEmpty
              ? const Color(0xFF28734E)
              : safetyReports[selectedRoute].color,
          onPlace: (id) {
            final memory = widget.controller.data.realWalks
                .where((w) => w.memoryPlace?.id == id)
                .firstOrNull;
            if (memory != null) {
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => WalkResultPage(
                    record: memory,
                    controller: widget.controller,
                  ),
                ),
              );
              return;
            }
            final place = visiblePlaces.where((p) => p.id == id).firstOrNull;
            if (place != null) showPlace(place);
          },
        ),
        search: explorerSearch(),
        filters: explorerFilters(),
        children: [
          explorerHeading(),
          if (planned != null)
            ListenableBuilder(
              listenable: voice,
              builder: (context, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () async {
                          await voice.setEnabled(
                            !voice.preparing && !voice.enabled,
                          );
                          if (mounted) updateVoice();
                        },
                        icon: Icon(
                          voice.enabled
                              ? Icons.volume_up_outlined
                              : Icons.volume_off_outlined,
                        ),
                        label: Text(
                          voice.preparing
                              ? '음성 준비 취소'
                              : voice.enabled
                              ? '음성 안내 끄기'
                              : '음성 안내 켜기',
                        ),
                      ),
                      if (voice.enabled)
                        TextButton(
                          onPressed: voice.repeat,
                          child: const Text('다시 듣기'),
                        ),
                    ],
                  ),
                  if (voice.error != null)
                    Text(
                      voice.error!,
                      style: const TextStyle(color: Color(0xFF9A492E)),
                    ),
                  if (!kIsWeb)
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('화면 꺼져도 안내·기록'),
                      subtitle: const Text(
                        '산책 중 위치를 계속 사용해요. 음성을 끄면 기록만 유지해요.',
                      ),
                      value: widget.controller.data.backgroundLocation,
                      onChanged:
                          walk.changingBackground ||
                              waiting ||
                              widget.controller.busy
                          ? null
                          : (value) async {
                              await walk.configureBackgroundLocation(value);
                              if (mounted) setState(() {});
                            },
                    ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          if (!walk.hasWalk)
            FilledButton.icon(
              onPressed: waiting || loading ? null : begin,
              icon: const Icon(Icons.pets),
              label: Text(
                waiting
                    ? '위치 확인 중…'
                    : routes.isNotEmpty
                    ? '이 경로로 산책 시작'
                    : '산책 시작하기',
              ),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(56),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  onPressed: waiting
                      ? null
                      : active
                      ? walk.pause
                      : walk.resume,
                  icon: Icon(active ? Icons.pause : Icons.play_arrow),
                  label: Text(active ? '일시정지' : '이어서 걷기'),
                ),
                OutlinedButton(
                  onPressed: waiting ? null : finish,
                  child: Text(finishing ? '저장 중…' : '산책 종료'),
                ),
                TextButton(
                  onPressed: waiting
                      ? null
                      : () async {
                          if (await confirm(
                                context,
                                '이 산책을 버릴까요?',
                                '현재 산책의 경로·시간을 삭제하며 보상은 지급하지 않아요.',
                                action: '버리기',
                              ) &&
                              mounted)
                            await saveAction(context, () async {
                              await walk.discard();
                              return true;
                            });
                        },
                  child: const Text('기록 버리기'),
                ),
              ],
            ),
          if (walk.hasWalk)
            Card(
              color: beige,
              elevation: 0,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Text(
                      '${(walk.meters / 1000).toStringAsFixed(2)} km · ${durationLabel(walk.seconds)}',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    Text(active ? '산책 기록 중' : '산책 일시정지'),
                    Text('방문 인증 ${walk.visits.length}곳 · GPS로 자동 확인'),
                  ],
                ),
              ),
            ),
          if (nearbySummary != null)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                nearbySummary!,
                style: const TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
          if (discoveredNearby)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                '주변 장소 시간은 직선거리 기반 예상값이에요. 선택 후 실제 도보 경로 시간을 확인해 주세요. 크기별 시간은 기본 필터이며 건강·나이에 맞춰 조절해 주세요.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ),
          if (discoveredNearby && nearbyCandidates.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final minutes in const [30, 45, 60])
                    ChoiceChip(
                      label: AppChipLabel('$minutes분 이내'),
                      selected: nearbyMinutes == minutes,
                      onSelected: loading
                          ? null
                          : (_) => applyNearbyMinutes(minutes),
                    ),
                ],
              ),
            ),
          if (planned != null && guidance != null)
            Card(
              margin: const EdgeInsets.only(top: 10),
              elevation: 0,
              color: guidance.offRoute
                  ? const Color(0xFFFFE7DF)
                  : const Color(0xFFE7F3EA),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: guidance.offRoute
                          ? Colors.deepOrange
                          : forest,
                      foregroundColor: Colors.white,
                      child: const Icon(Icons.pets),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            guidance.offRoute
                                ? '경로를 벗어나 다시 찾고 있어요'
                                : guidance.instruction,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '남은 ${(guidance.remainingMeters / 1000).toStringAsFixed(2)}km · 약 ${(guidance.remainingSeconds / 60).ceil()}분',
                            style: const TextStyle(color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ActionChip(
                  avatar: const Icon(Icons.near_me_outlined, size: 18),
                  label: const AppChipLabel('주변 다시 찾기'),
                  onPressed: waiting || loading
                      ? null
                      : () {
                          discoveredNearby = false;
                          discoverNearby();
                        },
                ),
                ActionChip(
                  avatar: const Icon(Icons.history_rounded, size: 18),
                  label: const AppChipLabel('산책 기록'),
                  onPressed: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          WalkHistoryPage(controller: widget.controller),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Semantics(
                liveRegion: true,
                child: Text(error!, style: const TextStyle(color: errorTone)),
              ),
            ),
          if (walk.error != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (walk.error != error)
                  Text(walk.error!, style: const TextStyle(color: errorTone)),
                TextButton(
                  onPressed: walk.source.settings,
                  child: const Text('기기 설정 열기'),
                ),
              ],
            ),
          if (destination != null)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('목적지 · ${destination!.displayName}'),
              trailing: IconButton(
                tooltip: '목적지 해제',
                onPressed: () {
                  _request++;
                  setState(() {
                    destination = null;
                    routes = [];
                    returnRoutes = [];
                    safetyNotice = null;
                    loading = false;
                  });
                },
                icon: const Icon(Icons.close),
              ),
            ),
          if (routes.isNotEmpty)
            Card(
              elevation: 0,
              color: const Color(0xFFF6F1E7),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    const Icon(Icons.pets, color: forest, size: 32),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            routeIsReturnOnly
                                ? '출발 위치로 귀환'
                                : destination?.displayName ?? '선택한 산책 경로',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '편도 ${(routes[selectedRoute].meters / 1000).toStringAsFixed(2)} km · 약 ${(routes[selectedRoute].seconds / 60).ceil()}분',
                          ),
                          Text(
                            '${routeIsReturnOnly ? '귀환' : '왕복'} ${(planned!.meters / 1000).toStringAsFixed(2)} km · 약 ${(planned.seconds / 60).ceil()}분',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            routeIsReturnOnly
                                ? '원래 출발 위치로 돌아가는 경로'
                                : returnRoutes.isEmpty
                                ? '같은 길로 돌아오는 코스'
                                : '다른 귀환 경로를 포함한 코스',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black54,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            safetyReports[selectedRoute].label,
                            style: TextStyle(
                              color: safetyReports[selectedRoute].color,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (routes.isNotEmpty)
            RadioGroup<int>(
              groupValue: selectedRoute,
              onChanged: (v) => setState(() {
                selectedRoute = v!;
                final route = plannedRoute;
                if (route != null && routeOrigin != null) {
                  navigator = WalkNavigator(route, origin: routeOrigin!);
                }
              }),
              child: Column(
                children: [
                  for (var i = 0; i < routes.length; i++)
                    RadioListTile<int>(
                      value: i,
                      title: Text(
                        '${routes[i].safetyPreferred
                            ? '안전 우선 후보'
                            : routes[i].safety != null
                            ? '빠른 보행 경로'
                            : i == 0
                            ? '가장 빠른 제공 경로'
                            : '대안 경로 $i'} · ${(routes[i].meters / 1000).toStringAsFixed(2)} km',
                      ),
                      subtitle: Text(
                        '가는 길 약 ${(routes[i].seconds / 60).ceil()}분 · ${safetyReports[i].label}',
                      ),
                      secondary: CircleAvatar(
                        backgroundColor: safetyReports[i].color,
                        foregroundColor: Colors.white,
                        child: const Icon(Icons.info_outline),
                      ),
                    ),
                ],
              ),
            ),
          if (routes.isNotEmpty)
            ExpansionTile(
              title: const Text('도보 안내'),
              children: [
                for (final instruction in routes[selectedRoute].instructions)
                  ListTile(title: Text(instruction)),
              ],
            ),
          if (routes.isNotEmpty)
            Text(
              '경로 출처: ${routes[selectedRoute].source}',
              style: const TextStyle(fontSize: 12, color: Colors.black54),
            ),
          if (routes.isNotEmpty && routes[selectedRoute].safety != null)
            TextButton(
              onPressed: () async {
                try {
                  await openSourceLink(
                    'https://www.openstreetmap.org/copyright',
                  );
                } catch (_) {
                  if (context.mounted) feedback(context, '자료 이용 안내를 열지 못했어요.');
                }
              },
              child: const Text('© OpenStreetMap contributors'),
            ),
          if (destination != null) ...[
            OutlinedButton.icon(
              onPressed: loading || widget.maps is! SafetyRouteProvider
                  ? null
                  : findSafetyRoute,
              icon: const Icon(Icons.shield_outlined),
              label: const Text('안전 우선 경로 찾기'),
            ),
            const Text(
              '직선 2km 이내 · OSM 보행 정보 기반 · 주변 지도 범위를 외부 서버에 조회해요.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
            if (safetyNotice != null) Text(safetyNotice!),
          ],
          if (routes.isNotEmpty)
            TextButton.icon(
              onPressed: () => showDialog<void>(
                context: context,
                animationStyle: modalMotion(context),
                builder: (context) {
                  final report = safetyReports[selectedRoute];
                  return AlertDialog(
                    title: const Text('인도 안전 정보'),
                    content: Text(
                      '${report.label}\n\n${report.reasons.map((reason) => '• $reason').join('\n')}\n\n미확인은 인도가 없다는 뜻이 아니에요. 보행 정보가 있더라도 현장 안전 인증이 아니며 실제 표지와 상태를 확인해야 해요.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('확인'),
                      ),
                    ],
                  );
                },
              ),
              icon: const Icon(Icons.shield_outlined),
              label: const Text('인도 안전 정보 확인'),
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '일반 도보 경로의 도로명만으로 인도 유무를 판단하지 않아요. 안전 우선은 연결된 OSM 보행 정보가 있는 구간에서만 제공하며 현장 안전을 보장하지 않아요.',
              style: TextStyle(fontSize: 12, color: Colors.black54),
            ),
          ),
          placeStrip(
            places.any((place) => place.isEphemeral)
                ? '일반 매장 검색 결과'
                : '${widget.controller.data.pet?.name ?? '강아지'}와 함께하는 추천 산책',
            recommendedPlaces,
            icon: Icons.route_outlined,
          ),
          placeStrip(
            '포인트를 받을 수 있는 산책 장소',
            pointPlaces,
            icon: Icons.stars_outlined,
          ),
          if (recentVisits.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '최근 방문한 장소',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final name in recentVisits)
                        Chip(
                          avatar: const Icon(Icons.history, size: 17),
                          label: Text(name),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),
          if (places.isNotEmpty)
            const Text(
              '검색 결과 · 동반 조건은 방문 전 확인해 주세요.',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          for (final place in places)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                place.rewardEligible ? Icons.park : Icons.place_outlined,
              ),
              title: Text(place.displayName),
              subtitle: Text(
                place.rewardEligible
                    ? '공원 · 자동 방문 인증 시 최대 +30P'
                    : place.address,
              ),
              onTap: () => showPlace(place),
            ),
          if (!loading &&
              places.isEmpty &&
              query.text.isNotEmpty &&
              error == null)
            const Text('검색 결과가 없거나 아직 검색하지 않았어요.'),
        ],
      );
    },
  );
}

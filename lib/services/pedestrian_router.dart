import 'dart:collection';
import 'dart:math' as math;
import '../core/korea.dart';
import '../models/walk_data.dart';
import '../models/route_safety_evidence.dart';
import '../models/pedestrian_route_options.dart';
export '../models/pedestrian_route_options.dart';

class _Node {
  final int id;
  final GeoSample point;
  final Map<String, String> tags;
  _Node(this.id, this.point, this.tags);
}

class _Way {
  final int id;
  final List<int> nodes;
  final Map<String, String> tags;
  _Way(this.id, this.nodes, this.tags);
}

class _Edge {
  final int from, to, way;
  final double meters;
  final bool known, crossing;
  final String name;
  _Edge(
    this.from,
    this.to,
    this.way,
    this.meters,
    this.known,
    this.crossing,
    this.name,
  );
}

/// Routes only along shared OSM node IDs. Never joins nearby, disconnected ways.
class PedestrianGraph {
  final Map<int, _Node> _nodes;
  final List<_Way> _ways;
  final DateTime retrievedAt;
  final bool _complete;
  final List<double>? _coverageBounds;
  PedestrianGraph._(
    this._nodes,
    this._ways,
    this.retrievedAt,
    this._complete,
    this._coverageBounds,
  );

  static Map<String, String> _tags(Object? raw) =>
      raw is Map ? raw.map((k, v) => MapEntry('$k', '$v')) : {};

  factory PedestrianGraph.fromJson(
    Map<String, dynamic> data, {
    DateTime? retrievedAt,
    List<double>? coverageBounds,
  }) {
    if (data['remark'] != null ||
        data['elements'] is! List ||
        (data['elements'] as List).length > 40000) {
      throw const FormatException('보행 자료가 불완전하거나 너무 커요.');
    }
    final at = retrievedAt ?? DateTime.now();
    if (coverageBounds != null &&
        (coverageBounds.length != 4 ||
            coverageBounds.any((n) => !n.isFinite) ||
            coverageBounds[0] >= coverageBounds[2] ||
            coverageBounds[1] >= coverageBounds[3])) {
      throw const FormatException('잘못된 보행 자료 조회 범위');
    }
    final nodes = <int, _Node>{};
    final ways = <_Way>[];
    var complete = true;
    for (final raw in data['elements'] as List) {
      if (raw is! Map || raw['id'] is! int) {
        complete = false;
        continue;
      }
      if (raw['tags'] != null && raw['tags'] is! Map) complete = false;
      final id = raw['id'] as int;
      if (raw['type'] == 'node') {
        if (raw['lat'] is! num || raw['lon'] is! num) {
          complete = false;
          continue;
        }
        final p = GeoSample(
          (raw['lat'] as num).toDouble(),
          (raw['lon'] as num).toDouble(),
          0,
          at,
        );
        if (!p.valid || !isInKorea(p.latitude, p.longitude)) {
          throw const FormatException('보행 자료의 좌표를 확인하지 못했어요.');
        }
        if (nodes.containsKey(id)) complete = false;
        nodes[id] = _Node(id, p, _tags(raw['tags']));
      } else if (raw['type'] == 'way' && raw['nodes'] is List) {
        final ids = raw['nodes'] as List;
        if (ids.any((n) => n is! int))
          throw const FormatException('잘못된 도로 연결 정보');
        ways.add(_Way(id, List<int>.from(ids), _tags(raw['tags'])));
      } else {
        complete = false;
      }
    }
    if (ways.any((w) => w.nodes.any((id) => !nodes.containsKey(id))))
      complete = false;
    return PedestrianGraph._(
      nodes,
      ways,
      at,
      complete,
      coverageBounds == null ? null : List.unmodifiable(coverageBounds),
    );
  }

  static const _vehicleRoads = {
    'motorway',
    'motorway_link',
    'trunk',
    'trunk_link',
    'primary',
    'primary_link',
    'secondary',
    'secondary_link',
    'tertiary',
    'tertiary_link',
    'unclassified',
    'residential',
    'service',
    'living_street',
    'track',
    'road',
    'construction',
    'proposed',
    'busway',
    'bus_guideway',
    'raceway',
  };
  static const _allowedAccess = {'yes', 'designated', 'permissive'};
  static bool _restricted(Map<String, String> t) =>
      t['motorroad'] == 'yes' ||
      (t['access'] != null && !_allowedAccess.contains(t['access'])) ||
      (t['foot'] != null && !_allowedAccess.contains(t['foot'])) ||
      (t['oneway:foot'] != null &&
          !const {
            'yes',
            '1',
            'true',
            '-1',
            'no',
            '0',
            'false',
          }.contains(t['oneway:foot'])) ||
      t['dog'] == 'no' ||
      t.keys.any((k) => k.endsWith(':conditional')) ||
      const {'wall', 'fence', 'locked_gate'}.contains(t['barrier']) ||
      t['locked'] == 'yes';
  static bool _crossingKnown(Map<String, String> t) =>
      t['crossing'] != 'no' &&
      t['crossing'] != 'unmarked' &&
      (t['crossing:signals'] == 'yes' ||
          t['crossing:markings'] == 'yes' ||
          const {'traffic_signals', 'marked', 'zebra'}.contains(t['crossing']));
  static bool _permitted(_Way w) =>
      !_restricted(w.tags) &&
      w.tags['area'] != 'yes' &&
      const {
        'footway',
        'pedestrian',
        'path',
        'steps',
        'cycleway',
        'residential',
        'service',
        'living_street',
        'unclassified',
        'tertiary',
        'secondary',
        'primary',
        'track',
      }.contains(w.tags['highway']) &&
      (w.tags['highway'] != 'cycleway' ||
          const {'yes', 'designated', 'permissive'}.contains(w.tags['foot']));
  static bool _walkway(_Way w) =>
      const {'footway', 'pedestrian'}.contains(w.tags['highway']) &&
      (w.tags['motor_vehicle'] == null || w.tags['motor_vehicle'] == 'no') &&
      (w.tags['vehicle'] == null || w.tags['vehicle'] == 'no') &&
      !const {'shared_lane'}.contains(w.tags['footway']);

  bool _overlapsRoad(int a, int b, int c, int d) {
    final p = _nodes[a]!.point, q = _nodes[b]!.point;
    final r = _nodes[c]!.point, s = _nodes[d]!.point;
    final dx = q.longitude - p.longitude, dy = q.latitude - p.latitude;
    double cross(GeoSample n) =>
        dx * (n.latitude - p.latitude) - dy * (n.longitude - p.longitude);
    if (cross(r).abs() > 1e-14 || cross(s).abs() > 1e-14) return false;
    final useLongitude = dx.abs() >= dy.abs();
    double axis(GeoSample n) => useLongitude ? n.longitude : n.latitude;
    return math.min(math.max(axis(p), axis(q)), math.max(axis(r), axis(s))) -
            math.max(math.min(axis(p), axis(q)), math.min(axis(r), axis(s))) >
        1e-9;
  }

  /// Geometry is used only to reject uncertain road crossings, never to infer
  /// connectivity or to declare a sidewalk near a road.
  bool _intersects(int a, int b, int c, int d) {
    final p = _nodes[a]!.point, q = _nodes[b]!.point;
    final r = _nodes[c]!.point, s = _nodes[d]!.point;
    if (math.max(p.latitude, q.latitude) < math.min(r.latitude, s.latitude) ||
        math.min(p.latitude, q.latitude) > math.max(r.latitude, s.latitude) ||
        math.max(p.longitude, q.longitude) <
            math.min(r.longitude, s.longitude) ||
        math.min(p.longitude, q.longitude) > math.max(r.longitude, s.longitude))
      return false;
    double cross(GeoSample x, GeoSample y, GeoSample z) =>
        (y.longitude - x.longitude) * (z.latitude - x.latitude) -
        (y.latitude - x.latitude) * (z.longitude - x.longitude);
    return cross(p, q, r) * cross(p, q, s) <= 0 &&
        cross(r, s, p) * cross(r, s, q) <= 0;
  }

  PedestrianRouteOptions route(GeoSample start, GeoSample end) {
    if (!start.valid || !end.valid || distanceBetween(start, end) > 2000) {
      return const PedestrianRouteOptions(notice: '안전 우선은 직선거리 2km 이내에서 제공해요.');
    }
    final roads = <(int, int)>[];
    bool covered(GeoSample p) {
      final b = _coverageBounds;
      return b == null ||
          (p.latitude >= b[0] &&
              p.longitude >= b[1] &&
              p.latitude <= b[2] &&
              p.longitude <= b[3]);
    }

    for (final w in _ways.where(
      (w) => _vehicleRoads.contains(w.tags['highway']),
    )) {
      for (var i = 1; i < w.nodes.length; i++) {
        if (_nodes.containsKey(w.nodes[i - 1]) &&
            _nodes.containsKey(w.nodes[i]))
          roads.add((w.nodes[i - 1], w.nodes[i]));
      }
    }
    if (roads.length > 20000)
      return const PedestrianRouteOptions(
        notice: '이 지역의 자료가 너무 많아요. 더 가까운 목적지를 선택해 주세요.',
      );
    final edges = <int, List<_Edge>>{};
    var comparisons = 0;
    for (final w in _ways.where(_permitted)) {
      for (var i = 1; i < w.nodes.length; i++) {
        final a = w.nodes[i - 1], b = w.nodes[i];
        final na = _nodes[a], nb = _nodes[b];
        if (na == null ||
            nb == null ||
            !covered(na.point) ||
            !covered(nb.point) ||
            _restricted(na.tags) ||
            _restricted(nb.tags))
          continue;
        final meters = distanceBetween(na.point, nb.point);
        if (!meters.isFinite || meters <= 0) continue;
        var known =
            _walkway(w) &&
            na.tags['barrier'] == null &&
            nb.tags['barrier'] == null &&
            !const {
              'crossing',
              'level_crossing',
            }.contains(na.tags['railway']) &&
            !const {
              'crossing',
              'level_crossing',
            }.contains(nb.tags['railway']) &&
            (w.tags['footway'] != 'crossing' || _crossingKnown(w.tags));
        var crossing = w.tags['footway'] == 'crossing';
        if (known) {
          for (final road in roads) {
            if (++comparisons > 2000000)
              return const PedestrianRouteOptions(
                notice: '보행 교차 자료가 너무 복잡해요. 일반 도보 경로를 이용해 주세요.',
              );
            if (!_intersects(a, b, road.$1, road.$2)) continue;
            if (_overlapsRoad(a, b, road.$1, road.$2)) {
              known = false;
              break;
            }
            crossing = true;
            final shared = {a, b}.intersection({road.$1, road.$2});
            if (shared.isEmpty ||
                !shared.every((n) => _crossingKnown(_nodes[n]!.tags))) {
              known = false;
              break;
            }
          }
        }
        final direction = w.tags['oneway:foot'];
        void add(int from, int to) => edges
            .putIfAbsent(from, () => [])
            .add(
              _Edge(
                from,
                to,
                w.id,
                meters,
                known,
                crossing,
                w.tags['name:ko'] ?? w.tags['name'] ?? 'OSM 보행 구간',
              ),
            );
        if (direction != '-1') add(a, b);
        if (!const {'yes', '1', 'true'}.contains(direction)) add(b, a);
      }
    }
    final candidates = {
      ...edges.keys,
      ...edges.values.expand((es) => es.map((e) => e.to)),
    };
    int? nearest(GeoSample p) {
      int? best;
      var distance = 35.0;
      for (final n in candidates) {
        final d = distanceBetween(p, _nodes[n]!.point);
        if (d < distance) {
          distance = d;
          best = n;
        }
      }
      return best;
    }

    final from = nearest(start), to = nearest(end);
    if (from == null || to == null || from == to)
      return const PedestrianRouteOptions(
        notice: '시작·도착 위치를 연결할 보행 노드가 부족해요. 일반 도보 경로를 유지해요.',
      );
    final accessGap = math.max(
      distanceBetween(start, _nodes[from]!.point),
      distanceBetween(end, _nodes[to]!.point),
    );
    List<_Edge>? find(bool prefer) {
      final distances = <int, double>{from: 0};
      final previous = <int, _Edge>{};
      final queue = SplayTreeMap<double, List<int>>()..[0] = [from];
      while (queue.isNotEmpty) {
        final cost = queue.firstKey()!;
        final bucket = queue[cost]!;
        final node = bucket.removeLast();
        if (bucket.isEmpty) queue.remove(cost);
        if (cost != distances[node]) continue;
        if (node == to) {
          final path = <_Edge>[];
          var cursor = to;
          while (cursor != from) {
            final edge = previous[cursor];
            if (edge == null) return null;
            path.add(edge);
            cursor = edge.from;
          }
          return path.reversed.toList();
        }
        for (final e in edges[node] ?? <_Edge>[]) {
          if (prefer && !e.known) continue;
          final next = cost + e.meters + (prefer && e.crossing ? 20 : 0);
          if (next < (distances[e.to] ?? double.infinity)) {
            distances[e.to] = next;
            previous[e.to] = e;
            queue.putIfAbsent(next, () => []).add(e.to);
          }
        }
      }
      return null;
    }

    WalkingRoute build(List<_Edge> path, bool prefer) {
      final meters = path.fold<double>(0, (n, e) => n + e.meters);
      return WalkingRoute(
        prefer ? '안전 우선 후보' : '빠른 보행 경로',
        meters,
        meters / 1.25,
        [_nodes[from]!.point, ...path.map((e) => _nodes[e.to]!.point)],
        [for (final e in path) '${e.name} · ${e.meters.round()}m 이동'],
        source: 'OpenStreetMap 보행 그래프 · 시간 추정',
        safetyPreferred: prefer,
        safety: RouteSafetyEvidence(
          mappedMeters: path
              .where((e) => e.known)
              .fold<double>(0, (n, e) => n + e.meters),
          totalMeters: meters,
          crossingsVerified: _complete && path.every((e) => e.known),
          accessVerified: _complete && accessGap <= 8,
          retrievedAt: retrievedAt,
          wayIds: List.unmodifiable(path.map((e) => e.way).toSet()),
        ),
      );
    }

    final fast = find(false);
    if (fast == null || fast.isEmpty)
      return const PedestrianRouteOptions(
        notice: '연결된 보행 경로가 없어요. 자료 누락 또는 출입 제한일 수 있어요.',
      );
    final fastest = build(fast, false);
    if (fastest.meters > 6000) {
      return const PedestrianRouteOptions(
        notice: '연결된 보행 경로의 우회가 너무 커요. 일반 도보 경로를 유지해요.',
      );
    }
    final safe = accessGap <= 8 && _complete ? find(true) : null;
    final preferred = safe == null || safe.isEmpty ? null : build(safe, true);
    if (preferred == null ||
        preferred.meters > math.min(6000, fastest.meters * 2.5)) {
      return PedestrianRouteOptions(
        fastest: fastest,
        notice: '인도·횡단·진입 정보가 부족하거나 우회가 커 안전 우선 후보를 제공하지 않아요.',
      );
    }
    return PedestrianRouteOptions(
      fastest: fastest,
      preferred: preferred,
      notice:
          'OSM에 연결된 보행로·횡단 정보 우선 후보예요. 조회 시각은 현장 확인일이 아니며 공사·조명·교통 안전을 보장하지 않아요.',
    );
  }
}

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/korea.dart';
import '../models/walk_data.dart';
import '../models/pedestrian_route_options.dart';
import 'map_service.dart';
import 'pedestrian_router.dart' show PedestrianGraph;

class _RoutingJob {
  final Map<String, dynamic> data;
  final GeoSample start, end;
  final DateTime at;
  final String bounds;
  _RoutingJob(this.data, this.start, this.end, this.at, this.bounds);
}

PedestrianRouteOptions _calculate(_RoutingJob job) => PedestrianGraph.fromJson(
  job.data,
  retrievedAt: job.at,
  coverageBounds: job.bounds.split(',').map(double.parse).toList(),
).route(job.start, job.end);

/// User-triggered bounded queries only. No accounts, keys or profile uploads.
class OsmPedestrianService implements SafetyRouteProvider {
  final http.Client client;
  final DateTime Function() now;
  final _cache =
      LinkedHashMap<
        String,
        ({DateTime at, Future<Map<String, dynamic>> data})
      >();
  DateTime? _lastRequest;
  Future<void> _tail = Future.value();
  int _pending = 0;
  bool _closed = false;
  OsmPedestrianService({http.Client? client, DateTime Function()? now})
    : client = client ?? http.Client(),
      now = now ?? DateTime.now;

  String _bounds(GeoSample start, GeoSample end) {
    final lat = (start.latitude + end.latitude) / 2;
    const dy = 500 / 111000;
    final dx = dy / math.cos(lat * math.pi / 180);
    double down(double value) => (value * 1000).floor() / 1000;
    double up(double value) => (value * 1000).ceil() / 1000;
    return [
      down(math.min(start.latitude, end.latitude) - dy),
      down(math.min(start.longitude, end.longitude) - dx),
      up(math.max(start.latitude, end.latitude) + dy),
      up(math.max(start.longitude, end.longitude) + dx),
    ].map((x) => x.toStringAsFixed(3)).join(',');
  }

  Future<Map<String, dynamic>> _queueDownload(String bounds) {
    _pending++;
    final task = _tail
        .then((_) async {
          if (_closed) throw StateError('Closed');
          final last = _lastRequest;
          if (last != null) {
            final elapsed = now().difference(last);
            if (!elapsed.isNegative && elapsed < const Duration(seconds: 3)) {
              await Future<void>.delayed(const Duration(seconds: 3) - elapsed);
            }
          }
          if (_closed) throw StateError('Closed');
          _lastRequest = now();
          return _download(bounds);
        })
        .whenComplete(() => _pending--);
    _tail = task.then<void>((_) {}, onError: (Object _, StackTrace __) {});
    return task;
  }

  Future<Map<String, dynamic>> _download(String bounds) async {
    final clock = Stopwatch()..start();
    final request =
        http.Request('POST', Uri.https('overpass-api.de', '/api/interpreter'))
          ..headers['User-Agent'] = 'Mungcation/0.4.0 (pet walking development)'
          ..headers['Accept'] = 'application/json'
          ..bodyFields = {
            'data':
                '[out:json][timeout:15][maxsize:8000000];(way["highway"]($bounds);>;);out body;',
          };
    final response = await client
        .send(request)
        .timeout(const Duration(seconds: 25));
    if (response.statusCode != 200) {
      await response.stream.listen(null).cancel();
      throw StateError('Overpass unavailable');
    }
    final bytes = BytesBuilder(copy: false);
    final iterator = StreamIterator<List<int>>(response.stream);
    try {
      while (true) {
        final remaining = const Duration(seconds: 25) - clock.elapsed;
        if (remaining <= Duration.zero)
          throw TimeoutException('Overpass deadline');
        if (!await iterator.moveNext().timeout(remaining)) break;
        if (bytes.length + iterator.current.length > 8000000)
          throw const FormatException('Oversized OSM response');
        bytes.add(iterator.current);
      }
    } finally {
      await iterator.cancel();
    }
    final data = jsonDecode(utf8.decode(bytes.takeBytes()));
    if (data is! Map<String, dynamic> ||
        data['remark'] != null ||
        data['elements'] is! List) {
      throw const FormatException('Incomplete OSM response');
    }
    return data;
  }

  @override
  Future<PedestrianRouteOptions> safetyDirections(
    GeoSample start,
    PlaceInfo end,
  ) async {
    if (_closed ||
        !start.valid ||
        start.mocked ||
        !end.location.valid ||
        !isInKorea(start.latitude, start.longitude) ||
        !isInKorea(end.location.latitude, end.location.longitude)) {
      return const PedestrianRouteOptions(notice: '현재 위치와 목적지를 다시 확인해 주세요.');
    }
    if (distanceBetween(start, end.location) > 2000) {
      return const PedestrianRouteOptions(
        notice: '안전 우선은 직선거리 2km 이내에서 제공해요. 일반 도보 경로를 유지해요.',
      );
    }
    if (start.accuracy > 35) {
      return const PedestrianRouteOptions(
        notice: '현재 위치 오차가 커요. GPS가 안정된 뒤 안전 우선을 다시 눌러 주세요.',
      );
    }
    final bounds = _bounds(start, end.location);
    final at = now();
    var cached = _cache[bounds];
    if (cached != null &&
        (at.difference(cached.at).isNegative ||
            at.difference(cached.at) >= const Duration(minutes: 10))) {
      _cache.remove(bounds);
      cached = null;
    }
    if (cached == null) {
      if (_pending >= 2) {
        return const PedestrianRouteOptions(
          notice: '보행 자료 조회가 대기 중이에요. 잠시 후 다시 눌러 주세요.',
        );
      }
      if (_cache.length >= 3) _cache.remove(_cache.keys.first);
      cached = (at: at, data: _queueDownload(bounds));
      _cache[bounds] = cached;
    }
    try {
      final data = await cached.data;
      if (_closed) return const PedestrianRouteOptions(notice: '경로 조회가 종료됐어요.');
      return await compute(
        _calculate,
        _RoutingJob(data, start, end.location, cached.at, bounds),
      );
    } catch (_) {
      _cache.remove(bounds);
      return const PedestrianRouteOptions(
        notice:
            '보행 자료 서버에 연결하지 못했거나 응답이 불완전해요. 일반 도보 경로를 유지하고 잠시 후 다시 시도해 주세요.',
      );
    }
  }

  void close() {
    _closed = true;
    _cache.clear();
    client.close();
  }
}

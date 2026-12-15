import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import '../core/korea.dart';
import '../models/walk_data.dart';
import 'android_map_service.dart' show MapServiceFailure;

abstract interface class GeneralPlaceSearch {
  Future<List<PlaceInfo>> search(String query, GeoSample? center);
  void close();
}

/// Calls a separately configured server. Kakao credentials never enter the app.
/// Results are used for this interaction only: no cache, disk or analytics.
class KakaoPlaceSearch implements GeneralPlaceSearch {
  final String endpoint;
  final http.Client client;
  KakaoPlaceSearch({String? endpoint, http.Client? client})
    : endpoint = endpoint ?? defaultEndpoint,
      client = client ?? http.Client();

  static String get defaultEndpoint {
    const configured = String.fromEnvironment('KAKAO_LOCAL_PROXY_URL');
    return configured.isNotEmpty
        ? configured
        : kIsWeb
        ? Uri.base.resolve('/api/places').toString()
        : '';
  }

  @override
  Future<List<PlaceInfo>> search(String query, GeoSample? center) async {
    final uri = Uri.tryParse(endpoint);
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment) {
      throw const MapServiceFailure(
        '일반 매장 검색 서버가 아직 연결되지 않았어요. 동반 매장 목록과 공원 검색은 계속 이용할 수 있어요.',
      );
    }
    final term = query.trim();
    if (term.isEmpty ||
        term.length > 100 ||
        (center != null &&
            (!center.valid || !isInKorea(center.latitude, center.longitude)))) {
      throw const MapServiceFailure('검색어는 1~100자로 입력하고 국내 위치를 선택해 주세요.');
    }
    try {
      final response = await client
          .post(
            uri,
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode({
              'query': term,
              if (center != null) ...{
                'latitude': center.latitude,
                'longitude': center.longitude,
              },
            }),
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode == 429) {
        throw const MapServiceFailure('검색 요청이 많아요. 잠시 후 다시 검색해 주세요.');
      }
      if (response.statusCode != 200 ||
          response.bodyBytes.length > 256 * 1024) {
        throw const MapServiceFailure('일반 매장 검색에 연결하지 못했어요. 잠시 후 다시 시도해 주세요.');
      }
      final raw = jsonDecode(utf8.decode(response.bodyBytes));
      if (raw is! Map ||
          raw['documents'] is! List ||
          (raw['documents'] as List).length > 15) {
        throw const FormatException('Invalid place response');
      }
      final found = <String, PlaceInfo>{};
      for (final row in raw['documents'] as List) {
        if (row is! Map) continue;
        final id = row['id'], name = row['place_name'];
        final lat = double.tryParse('${row['y']}'),
            lon = double.tryParse('${row['x']}');
        if (id is! String ||
            !RegExp(r'^\d{1,30}$').hasMatch(id) ||
            name is! String ||
            name.trim().isEmpty ||
            name.length > 200 ||
            lat == null ||
            lon == null ||
            !isInKorea(lat, lon))
          continue;
        String text(String key) =>
            row[key] is String && (row[key] as String).length <= 1000
            ? row[key] as String
            : '';
        // Extract only the explicit road-address fields; never infer a location
        // or admission policy from a name or an administrative district.
        final road = RegExp(
          r'(?:^|\s)([^\s]+(?:로|길))\s+(\d+(?:-\d+)?)(?:\s|,|$)',
        ).firstMatch(text('road_address_name'));
        found.putIfAbsent(
          id,
          () => PlaceInfo(
            id: 'kakao-$id',
            name: name.trim(),
            roadName: road?.group(1) ?? '',
            buildingNumber: road?.group(2) ?? '',
            address: text('road_address_name').isNotEmpty
                ? text('road_address_name')
                : text('address_name'),
            category: switch (row['category_group_code']) {
              'CE7' => 'cafe',
              'FD6' => 'restaurant',
              'MT1' || 'CS2' => 'shopping',
              'PO3' || 'CT1' => 'civic',
              'AD5' => 'stay',
              _ => 'business',
            },
            location: GeoSample(lat, lon, 0, DateTime.now()),
            fetchedAt: DateTime.now(),
            phone: text('phone'),
            url: 'https://place.map.kakao.com/$id',
            source: '카카오 로컬',
          ),
        );
      }
      return found.values.toList();
    } on MapServiceFailure {
      rethrow;
    } catch (_) {
      throw const MapServiceFailure(
        '일반 매장 검색을 완료하지 못했어요. 네트워크를 확인하고 다시 시도해 주세요.',
      );
    }
  }

  @override
  void close() => client.close();
}

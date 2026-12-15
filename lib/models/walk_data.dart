import 'dart:math' as math;
import 'pet_admission.dart';
import 'route_safety_evidence.dart';

class GeoSample {
  final double latitude, longitude, accuracy;
  final DateTime time;
  final bool breakBefore, mocked;
  const GeoSample(
    this.latitude,
    this.longitude,
    this.accuracy,
    this.time, {
    this.breakBefore = false,
    this.mocked = false,
  });
  bool get valid =>
      latitude.isFinite &&
      longitude.isFinite &&
      latitude.abs() <= 90 &&
      longitude.abs() <= 180 &&
      accuracy.isFinite &&
      accuracy >= 0;
  GeoSample withBreak() => GeoSample(
    latitude,
    longitude,
    accuracy,
    time,
    breakBefore: true,
    mocked: mocked,
  );
  Map<String, dynamic> toJson() => {
    'lat': latitude,
    'lon': longitude,
    'accuracy': accuracy,
    'time': time.toIso8601String(),
    'break': breakBefore,
    'mocked': mocked,
  };
  factory GeoSample.fromJson(Map<String, dynamic> j) => GeoSample(
    (j['lat'] as num).toDouble(),
    (j['lon'] as num).toDouble(),
    (j['accuracy'] as num).toDouble(),
    DateTime.parse(j['time'] as String),
    breakBefore: j['break'] == true,
    mocked: j['mocked'] == true,
  );
}

double distanceBetween(GeoSample a, GeoSample b) {
  const r = 6371000.0;
  final lat1 = a.latitude * math.pi / 180, lat2 = b.latitude * math.pi / 180;
  final dlat = lat2 - lat1, dlon = (b.longitude - a.longitude) * math.pi / 180;
  final h =
      math.pow(math.sin(dlat / 2), 2) +
      math.cos(lat1) * math.cos(lat2) * math.pow(math.sin(dlon / 2), 2);
  return r *
      2 *
      math.atan2(math.sqrt(h.clamp(0, 1)), math.sqrt((1 - h).clamp(0, 1)));
}

double trackDistance(List<GeoSample> samples) {
  double meters = 0;
  for (var i = 1; i < samples.length; i++) {
    if (!samples[i].breakBefore)
      meters += distanceBetween(samples[i - 1], samples[i]);
  }
  return meters;
}

class Visit {
  final String id, name;
  final DateTime time;
  final int points;
  const Visit(this.id, this.name, this.time, this.points);
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'time': time.toIso8601String(),
    'points': points,
  };
  factory Visit.fromJson(Map<String, dynamic> j) => Visit(
    j['id'] as String,
    j['name'] as String,
    DateTime.parse(j['time'] as String),
    j['points'] as int,
  );
}

class WalkRecord {
  final String id;
  final String petName, photo;
  final bool photoPending;
  final DateTime startedAt, endedAt;
  final int seconds, points, xp;
  final List<GeoSample> samples;
  final List<Visit> visits;
  WalkRecord({
    required this.id,
    required this.startedAt,
    required this.endedAt,
    required this.seconds,
    required this.points,
    required this.xp,
    this.petName = '',
    this.photo = '',
    this.photoPending = false,
    required List<GeoSample> samples,
    required List<Visit> visits,
  }) : samples = List.unmodifiable(samples),
       visits = List.unmodifiable(visits);
  double get meters => trackDistance(samples);
  String get memoryCaption {
    final day = endedAt.toLocal();
    return '${day.year}년 ${day.month}월 ${day.day}일, ${petName.isEmpty ? '강아지' : petName}와 함께 산책했어요.';
  }

  PlaceInfo? get memoryPlace {
    final location = samples.lastOrNull;
    if (photo.isEmpty || location == null || !location.valid || location.mocked)
      return null;
    return PlaceInfo(
      id: 'memory:$id',
      name: '${petName.isEmpty ? '강아지' : petName}와의 산책 추억',
      address: '산책 경로의 마지막 기록 지점 · 촬영 위치 인증이 아니에요.',
      category: 'memory',
      location: location,
      fetchedAt: endedAt,
      source: '내 기기에 저장한 산책 추억',
    );
  }

  WalkRecord copyWith({String? photo, bool? photoPending}) => WalkRecord(
    id: id,
    startedAt: startedAt,
    endedAt: endedAt,
    seconds: seconds,
    points: points,
    xp: xp,
    samples: samples,
    visits: visits,
    petName: petName,
    photo: photo ?? this.photo,
    photoPending: photoPending ?? this.photoPending,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'petName': petName,
    'photo': photo,
    'photoPending': photoPending,
    'start': startedAt.toIso8601String(),
    'end': endedAt.toIso8601String(),
    'seconds': seconds,
    'points': points,
    'xp': xp,
    'samples': samples.map((e) => e.toJson()).toList(),
    'visits': visits.map((e) => e.toJson()).toList(),
  };
  factory WalkRecord.fromJson(Map<String, dynamic> j) => WalkRecord(
    id: j['id'] as String,
    petName: j['petName'] as String? ?? '',
    photo: j['photo'] as String? ?? '',
    photoPending: j['photoPending'] == true,
    startedAt: DateTime.parse(j['start'] as String),
    endedAt: DateTime.parse(j['end'] as String),
    seconds: j['seconds'] as int,
    points: j['points'] as int,
    xp: j['xp'] as int,
    samples: (j['samples'] as List)
        .map((e) => GeoSample.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    visits: (j['visits'] as List)
        .map((e) => Visit.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
  );
}

class WalkDraft {
  final String id;
  final DateTime startedAt;
  final int seconds;
  final List<GeoSample> samples;
  final List<Visit> visits;
  WalkDraft({
    required this.id,
    required this.startedAt,
    required this.seconds,
    required List<GeoSample> samples,
    required List<Visit> visits,
  }) : samples = List.unmodifiable(samples),
       visits = List.unmodifiable(visits);
  Map<String, dynamic> toJson() => {
    'id': id,
    'start': startedAt.toIso8601String(),
    'seconds': seconds,
    'samples': samples.map((e) => e.toJson()).toList(),
    'visits': visits.map((e) => e.toJson()).toList(),
  };
  factory WalkDraft.fromJson(Map<String, dynamic> j) => WalkDraft(
    id: j['id'] as String,
    startedAt: DateTime.parse(j['start'] as String),
    seconds: j['seconds'] as int,
    samples: (j['samples'] as List)
        .map((e) => GeoSample.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
    visits: (j['visits'] as List)
        .map((e) => Visit.fromJson(Map<String, dynamic>.from(e)))
        .toList(),
  );
}

class PlaceInfo {
  final String id, name, address, category, phone, url, source;
  final GeoSample location;
  final DateTime fetchedAt;
  final DateTime? referenceDate;
  final PetAdmission? admission;
  final String roadName, buildingNumber;
  const PlaceInfo({
    required this.id,
    required this.name,
    required this.address,
    required this.category,
    required this.location,
    required this.fetchedAt,
    this.referenceDate,
    this.admission,
    this.roadName = '',
    this.buildingNumber = '',
    this.phone = '',
    this.url = '',
    this.source = 'Apple 지도',
  });
  bool get isEphemeral => id.startsWith('kakao-');
  bool get rewardEligible =>
      !isEphemeral &&
      category == 'park' &&
      !(admission?.hasEvidence == true &&
          admission?.status == PetAdmissionStatus.notAllowed);
  bool get hasPublicParkLocation =>
      category == 'park' &&
      id.startsWith('kr-park-') &&
      source.startsWith('공공데이터포털 · 전국도시공원정보표준데이터') &&
      referenceDate != null &&
      hasSpecificParkName &&
      location.valid;
  bool get isMapDiscoverable =>
      admission?.isAllowed == true ||
      (hasPublicParkLocation &&
          !(admission?.hasEvidence == true &&
              admission?.status == PetAdmissionStatus.notAllowed));
  bool get hasSpecificParkName =>
      name.trim().isNotEmpty &&
      !const ['이름 정보 없음', '공원', '미상', '미정', '없음', '-'].contains(name.trim()) &&
      !RegExp(r'^[가-힣0-9·.\s]+(?:동|읍|면|리)$').hasMatch(name.trim()) &&
      name.trim() != address.trim();
  String get displayName {
    if (category == 'park' && !hasSpecificParkName) return '공원명 확인 필요';
    return name.trim().isNotEmpty
        ? name.trim()
        : address.trim().isNotEmpty
        ? address.trim()
        : '이름 정보 없음';
  }

  factory PlaceInfo.fromJson(Map<String, dynamic> j) => PlaceInfo(
    id: j['id'] as String,
    name: j['name'] as String,
    address: j['address'] as String? ?? '',
    category: j['category'] as String? ?? '',
    location: GeoSample(
      (j['lat'] as num).toDouble(),
      (j['lon'] as num).toDouble(),
      0,
      DateTime.now(),
    ),
    fetchedAt: j['fetchedAt'] == null
        ? DateTime.now()
        : DateTime.parse(j['fetchedAt'] as String),
    referenceDate: j['referenceDate'] == null
        ? null
        : DateTime.parse(j['referenceDate'] as String),
    admission: j['admission'] == null
        ? null
        : PetAdmission.fromJson(
            Map<String, dynamic>.from(j['admission'] as Map),
          ),
    roadName: j['roadName'] as String? ?? '',
    buildingNumber: j['buildingNumber'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    url: j['url'] as String? ?? '',
    source: j['source'] as String? ?? 'Apple 지도',
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'address': address,
    'category': category,
    'phone': phone,
    'url': url,
    'lat': location.latitude,
    'lon': location.longitude,
    'fetchedAt': fetchedAt.toIso8601String(),
    if (referenceDate != null)
      'referenceDate': referenceDate!.toIso8601String(),
    'source': source,
    if (admission != null) 'admission': admission!.toJson(),
    if (roadName.isNotEmpty) 'roadName': roadName,
    if (buildingNumber.isNotEmpty) 'buildingNumber': buildingNumber,
  };
  Map<String, dynamic> toMap() => {
    'id': id,
    'name': displayName,
    'lat': location.latitude,
    'lon': location.longitude,
    'points': rewardEligible ? 30 : 0,
    'category': category,
    'petAllowed': admission?.isAllowed == true,
  };
  PlaceInfo withAdmission(PetAdmission value) => PlaceInfo(
    id: id,
    name: name,
    address: address,
    category: category,
    phone: phone,
    url: url,
    source: source,
    location: location,
    fetchedAt: fetchedAt,
    referenceDate: referenceDate,
    roadName: roadName,
    buildingNumber: buildingNumber,
    admission: value,
  );
  String? mapSubtitle(String? extra) {
    final parts = [
      if (admission != null) admission!.mapLabel,
      if (admission == null && hasPublicParkLocation) '공원 · 동반 규정 미확인',
      if (admission == null && isEphemeral) '일반 장소 · 동반 미확인',
      if (extra != null && extra.isNotEmpty) extra,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }
}

class RouteTurn {
  final double atMeters;
  final GeoSample location;
  final String instruction;
  const RouteTurn({
    required this.atMeters,
    required this.location,
    required this.instruction,
  });
}

class WalkingRoute {
  final String name, source;
  final double meters, seconds;
  final List<GeoSample> samples;
  final List<String> instructions;
  final RouteSafetyEvidence? safety;
  final bool safetyPreferred;
  final List<RouteTurn> turns;
  WalkingRoute(
    this.name,
    this.meters,
    this.seconds,
    this.samples,
    this.instructions, {
    this.source = 'Apple 지도',
    this.safety,
    this.safetyPreferred = false,
    this.turns = const [],
  });
  factory WalkingRoute.fromJson(Map<String, dynamic> j) => WalkingRoute(
    j['name'] as String,
    (j['meters'] as num).toDouble(),
    (j['seconds'] as num).toDouble(),
    (j['coordinates'] as List)
        .map(
          (e) => GeoSample(
            (e['lat'] as num).toDouble(),
            (e['lon'] as num).toDouble(),
            0,
            DateTime.now(),
          ),
        )
        .toList(),
    List<String>.from(j['instructions'] as List),
  );
}

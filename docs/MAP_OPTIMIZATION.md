# 지도 정리·성능 개선 — 2026-12-02

## 유지 범위

브이월드 2D/3D, GPS·음성·백그라운드 안내, 검색·동반 매장, 공원·사진 추억, 산책·보상·저장 데이터를 유지한다. MapLibre는 브이월드 3D 카메라에 필요하므로 패키지를 제거하지 않는다. iOS MapKit의 검색·도보 경로·외부 링크 서비스도 유지한다.

## 측정과 수정

- 실패 테스트에서 정지 상태의 화면 갱신 5회가 3D 카메라 호출 5회·여백 설정 5회를 발생시켰다. 수정 후 같은 검사에서 각각 0회다. 실제 GPS 이동 시 카메라 갱신, 경로 삭제·색상 변경 반영도 함께 검사한다.
- 경로·발자국 GeoJSON은 실제 좌표·구간 단절 변경 시에만 전달한다. 전체 경로 JSON 직렬화→역직렬화 중복 처리를 제거했다.
- 강아지 화면 좌표 변경은 별도 ValueNotifier로 전달하고, 네이티브 지도 위젯을 재사용한다. 화면 크기·지도 서비스 변경·재시도는 필요한 갱신을 유지한다.
- 평면 지도는 경로선·발자국 계산 결과와 초기 지도 옵션을 재사용한다. GPS 이동·경로·색상 변경 시 무효화한다.
- GPS 샘플은 불변 스냅샷을 재사용한다. 새 좌표 수락·초기화·복구 시 갱신하며 이전 스냅샷은 유지한다.
- 왕복 경로·안전성 분석·동일 GPS 안내 계산을 재사용한다. 재탐색은 새 경로로 무효화하고 캐시는 크기를 제한한다.

## 삭제한 구현과 검사 이전

- `lib/widgets/illustrated_walk_map.dart`: 이전 OpenFreeMap 렌더러.
- `lib/services/illustrated_map_style.dart`: 이전 벡터 배경·건물 스타일. 구간 단절을 보존하는 공통 geometry만 `lib/widgets/map_path_data.dart`로 이전했다.
- `WalkMap`의 과거 MapKit 표시·채널 payload·자동 대체 지도 분기. 현재 브이월드 2D/3D 경로만 유지한다.
- iOS의 미사용 PetMap 플랫폼 뷰. `mungcation/maps` 검색·도보 경로·URL 처리 채널은 유지한다.
- 설정의 OpenFreeMap 스위치·대체 배경 선택·사용자 지정 타일 입력. 브이월드 설정과 검색·도보 서버 설정은 유지한다. 이전 설정 저장 형식은 데이터 호환성을 위해 보존한다.

삭제한 렌더러의 테스트를 없애서 통과시키지 않는다. `illustrated_map_widget_test.dart`의 4개 검사는 `map_renderer_regression_test.dart`로 옮겨 현재 렌더러에서 군집 선택·드래그·긴 이름·사진 ID·오래된 핀 제거·실패 화면·설정 호환성을 검사한다. `illustrated_map_test.dart`의 3개 검사는 `map_path_data_test.dart`에서 설정 호환·브이월드 전용 스타일·구간 단절을 검사한다. 네이티브 통합 검사는 `integration_test/vworld_map_native_test.dart`로 바꿔 실제 브이월드 타일·SDK·한글 마커 화면을 대상으로 한다.

## 검증 한계

주요 변경 파일: `vworld_navigation_map.dart`(네이티브 갱신·강아지 오버레이 분리), `android_walk_map.dart`(평면 경로·옵션 재사용), `walk_map.dart`(렌더러 진입 단순화), `map_path_data.dart`(공통 구간 geometry), `walking_page.dart`(경로·안내 캐시), `walk_session.dart`(불변 샘플 스냅샷), `android_map_settings_page.dart`(대체 배경 UI 제거), `ios/Runner/MungcationMapPlugin.swift`(미사용 표시 뷰 제거). 관련 검사는 성능·렌더러·geometry·브이월드 설정 파일에 있다.

호출 횟수 검사는 프레임 속도 측정이 아니다. 타일 서버 응답·네트워크·휴대폰 GPU의 영향이 있으므로 모든 기기에서 버벅임이 없다고 보장하지 않는다. 실제 휴대폰의 장시간 GPS·화면 잠금·3D 안내, iOS 빌드와 신규 네이티브 통합 검사 실행은 별도 검증이 필요하다. 외부 배포나 Git push는 수행하지 않는다.

최종 자동 검사·APK·에뮬레이터 결과는 `docs/PROGRESS.md`의 이번 작업 항목과 `artifacts/map-optimization-*` 기록을 따른다.

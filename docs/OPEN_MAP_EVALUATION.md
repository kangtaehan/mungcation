# 오픈 지도 검토 — 2026-12-03

후속 사용자 요청 ‘실사보다 현재 디자인과 맞는 3D’에 따라 모바일 기본 지도에 가든 벡터 스타일을 연결했다. 아래 ‘아직 변경하지 않음’은 초기 검토 이력이다. 최종 구현/검증 상태는 PROGRESS의 비실사 가든 3D 항목을 따른다. Android 에뮬레이터의 몽촌토성역 부근 실제 건물 렌더를 확인했다. 삼척은 공개 타일 표본에서 건물 정보가 적으므로 촘촘한 입체 지도를 보장하지 않는다. 실기기/iOS 성능은 미검증이다.

사용자는 브이월드 고정 조건을 해제하고 더 적합한 오픈 지도를 사용하도록 지시했다. 기존 강아지 방·테마·산책·장소·보상 데이터는 유지한다.

## 우선 후보

MapLibre Native + OpenFreeMap 벡터 지도가 우선 후보다. MapLibre는 렌더러이고 OpenFreeMap은 OpenStreetMap 기반 타일 공급자다. 프로젝트에는 `maplibre_gl: 0.27.1`이 이미 있으므로 새 렌더러 패키지를 추가하지 않고 비교할 수 있다.

- 벡터 지도는 도로·공원·건물 색상을 개별 조절할 수 있어 아이보리·그린 테마와 간결한 입체 표현에 적합하다.
- OpenFreeMap 공식 안내는 공개 인스턴스의 API 키·가입 없는 사용, 상업적 사용 및 모바일 MapLibre Native 연동을 지원한다. 공개 서비스에는 SLA 보장이 없다. 무료 운영 조건은 출시 전에 다시 확인한다.
- 건물 입체 표현은 벡터의 building 레이어와 높이 속성에 의존한다. OpenMapTiles의 render_height는 공급자가 가공한 값일 수 있으므로 실측 높이로 단정하지 않는다. 높이가 없는 건물을 임의의 값으로 세워 실제 건물이라고 표시하지 않는다.
- 국내 건물·도로·한글 이름의 누락 여부는 아직 검증하지 않았다. 몽촌토성역과 삼척시를 실제 지도에서 비교해야 한다. 브이월드보다 국내 데이터가 좋다거나 더 빠르다고 확정할 근거는 아직 없다.
- 지도 공급자를 바꿔도 장소 검색·동반 여부·안전 경로 품질이 자동 개선되지는 않는다. 기존 카카오 검색·공공데이터와 보상 로직을 분리해 유지한다.

## 이번 확인 결과와 제한

공식 문서와 공개 스타일 주소를 확인했다. 기본 Python 요청에서는 HTTP 403이 발생했으나 앱 식별 User-Agent를 명시한 요청은 HTTP 200, 스타일 JSON 43,318 bytes로 성공했다. `building`과 `building-3d` 레이어 및 OpenMapTiles 벡터 소스를 확인했다. TileJSON도 정상 조회했고 maxzoom 14를 확인했다(더 높은 화면 줌의 데이터 상세도와 구분한다). 실제 Android SDK에서의 타일 접근과 지역 건물 데이터는 아직 확인하지 못했다.

따라서 이번 검토만으로 앱 기본 지도를 변경하지 않는다. 기존 브이월드 구현과 검증 결과는 보존한다. AGENTS의 브이월드 고정 규칙만 최신 사용자 지시에 맞게 갱신한다. 앱의 기존 고정 정책 코드와 회귀 테스트는 아직 변경하지 않았다.

## 적용 전 확인할 항목

1. 기존 MapLibre 네이티브 엔진에서 OpenFreeMap 공개 스타일·타일·한글 글리프 로딩 확인.
2. 몽촌토성역·삼척시의 건물 윤곽·높이 속성과 기존 검증 장소 비교.
3. 실제 제공 높이와 추정·누락 상태를 구분한 3D 스타일. 가까운 건물의 안내 시점 가림 방지.
4. 같은 지도에서 검색 위치→내 위치 접근→강아지 뒤 추적 전환, 장소 마커·사진·경로·수동 탐색 회귀 검사.
5. 출처 링크, 오류·재시도, 작은 화면, 네트워크 장애 검사. 자동 공급자 전환으로 실패를 숨기지 않기.
6. pub get·format·analyze·전체 테스트·Android debug APK·에뮬레이터 관찰 후 기본 지도 변경 여부 결정. 실제 기기·iOS 성능은 별도 검증.

## 공식 근거

- https://openfreemap.org/
- https://openfreemap.org/quick_start/ — 모바일 Native 연동과 공개 liberty 스타일 주소
- https://github.com/hyperknot/openfreemap-styles — 스타일 원본
- https://github.com/openmaptiles/openmaptiles/blob/master/layers/building/building.yaml — building 속성 스키마
- https://github.com/openmaptiles/planetiler-openmaptiles/blob/main/src/main/java/org/openmaptiles/layers/Building.java — 높이 속성 가공 구현

외부 가입·유료 API·배포·Git push는 수행하지 않는다.

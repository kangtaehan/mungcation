# 기존 MVP 보완 계획 (2026-11-20)

## 실제 코드 기준 분류

프로젝트는 `lib/core`(테마·초기 규칙), `models`(JSON 데이터), `services`(ChangeNotifier·파일·GPS·지도·경로), `features`(화면), `widgets`(픽셀 방·지도·공통 UI), `assets/data`(공공자료), `assets/images`(기존 아트)로 구성되어 있다. 네이티브 코드는 `android`/`ios`, 자동 검사는 `test`/`integration_test`, 로컬 도구는 `tool`, CI는 `.github/workflows`에 있다. 인증·공용 DB 없이 기기 내 JSON 저장소를 사용한다. Flutter 3.41.9 / Dart 3.11.5를 유지한다.

- 자동 검증된 기존 구현: ChangeNotifier 상태관리, 로컬 JSON 저장·복구, 반려견 사진·기본 캐릭터, 방·장착 레이어, 구매, 포인트·XP·일일 한도·중복 정산 방지, GPS 필터·일시정지·복구, 발자국, 날짜별 기록, 공공자료 지도·동반 상세.
- 부분 구현: GPS·카메라·잠금 화면은 실기기 미검증. 안전 우선 경로는 OSM 명시적 보행 근거가 있는 구간만 후보로 제한하며 실제 서버·현장 검증은 미완료. 프로필 생년월일, 의상·배경 장식, 지정 장소 배지·도감은 이번 보완 대상.
- 미연결: 회원 인증·서버 동기화·서버 부정행위 검증·사진 AI 생성. 기본 캐릭터와 기기 내 픽셀 사진만 제공한다. 서버를 연결한 것처럼 표시하지 않는다.

## 구현 순서와 완료 기준

1. 기존 182개 검사와 Android debug 빌드 결과를 보존하고 변경 상태 확인.
2. 선택 생년월일 저장·날짜 유효성·사진 교체 호환성 및 등록 화면 검사.
3. GPS·보상 임계값을 개발 초기 설정으로 분리. 기존 동작 유지 및 회귀 검사.
4. 기존 지갑·XP 정산 재사용. 추가 배지로 포인트를 이중 지급하지 않는다.
5. 기존 픽셀 페인터에 의상·벽 장식을 추가하고 구매·재시작·표시 검사.
6. 사용자가 지정한 몽촌토성역 주변·삼척시에서 공개 동반 근거가 있는 소수 장소만 탐험 대상으로 지정. 좌표는 기존 공공자료 그대로 사용하며 입구 좌표를 추정하지 않는다.
7. GPS 체류로 얻는 배지·잠금 조건·관련 산책 기록을 도감에 표시. 일일 한도와 별개로 방문 추억 보존, 보상은 기존 한도 준수. 위치 데이터 삭제 시 관련 배지도 삭제.
8. 정적 분석·전체 테스트·debug APK 빌드. Android/iOS 실제 기기 확인은 별도 미완료로 기록.

## 유지할 사항

아이보리·베이지·딥그린, 픽셀 강아지 방 홈, 기존 하단 메뉴·저장 형식·사용자 변경을 유지한다. 새 라이브러리·계정·유료 API·원격 반영·배포는 추가하지 않는다.

## 이번 수정 파일

| 기능 | 파일 |
| --- | --- |
| 생년월일·저장 호환 | `lib/models/app_data.dart`, `lib/features/pet_editor.dart`, `lib/features/profile_page.dart`, `lib/services/backup_service.dart` |
| 산책 초기 설정 | `lib/core/walk_rules.dart`, `lib/services/walk_session.dart`, `lib/services/app_controller.dart` |
| 의상·장식 | `lib/models/catalog.dart`, `lib/widgets/pet_room.dart`, `lib/features/shop_page.dart`, `lib/features/room_editor.dart` |
| 탐험·도감·기록 연결 | `lib/models/exploration_stamp.dart`, `lib/services/exploration_catalog.dart`, `lib/features/exploration_page.dart`, `lib/main.dart`, `lib/features/history_page.dart`, `lib/features/walking_page.dart` 및 위 저장·산책 파일 |
| 자동 검사 | `test/pet_birthdate_test.dart`, `test/cosmetic_expansion_test.dart`, `test/exploration_storage_test.dart`, `test/exploration_flow_test.dart`, `test/web_nearby_startup_test.dart` (기존 시작점 검사 비동기 준비 보완), `test/widget_test.dart` (스크롤 뒤 프레임 반영) |
| 야외 통합 검사 | `integration_test/exploration_visit_test.dart` (미실행) |
| 문서 | `PRIVACY.md`, `README.md`, `docs/DEVELOPMENT_PLAN.md`, `docs/PROGRESS.md`, `docs/MOBILE_VERIFICATION.md`, `docs/EXPLORATION.md`, 이 문서 |

단계 2~7의 새 자동 검사 15개와 최종 시작·종료·화면 회귀 16개 통과. 일반 산책 저장은 선택적 탐험 자료 로드와 분리하고, 지정 장소 방문을 포함한 배지 정산만 진행 중 자료 읽기를 기다리도록 검증했다. 단계 8 전체 회귀·최종 APK 및 실기기 미검증 결과는 `PROGRESS.md` 최신 상태를 기준으로 한다.

최종 결과: 단계 8의 자동 검사 **Flutter 197개·분석·포맷·의존성 복원·Android debug APK 빌드·v2 서명·무결성 모두 통과**. 기존 디자인·저장 데이터·메뉴를 보존했다. 실제 GPS·카메라·잠금 화면·현장 동반 구역·안전 경로 서버와 iOS 네이티브 빌드는 기기/macOS가 없어 미완료로 남긴다. 다음 작업은 [실기기 검증서](MOBILE_VERIFICATION.md)의 Android 설치·야외 검사다.

# 실행·모션 개선 — 2026-12-01

## 확인한 구조

참고한 로컬 `weather_forecast`는 Next.js/React 프로젝트이며 `screen-enter` 235ms 전환과 `prefers-reduced-motion` 대응이 있다. 두 앱의 실제 실행 속도를 같은 조건에서 비교한 것은 아니다. 멍케이션은 Flutter 모바일 앱을 유지하고 기존 공통 화면의 움직임·초기 작업만 개선했다.

기존 Shell은 `IndexedStack`의 5개 화면을 처음부터 만들었고 탭 변경은 즉시 교체했다. 강아지 하트는 매 프레임 Align 위치를 변경했다. 초기 탐험 자료는 약 4.4MB의 JSON을 읽은 후 전체 카탈로그를 해석해 지정 장소 2개를 골랐다.

## 반영한 변경

- 첫 홈과 일반 탭은 **180ms ease-out 페이드**, 불투명도 88→100%로 전환한다. 처음부터 내용이 보이므로 입력을 막거나 빈 화면 대기를 추가하지 않는다.
- 상점·마이·주변 목록은 **첫 방문 시 생성**한다. 이후에는 화면을 유지해 입력·필터·스크롤이 사라지지 않게 한다. 숨긴 화면의 ticker와 포커스를 비활성화한다.
- 지도 선택/길찾기 callback이 참조하는 지도 State는 준비해 두되, 기존처럼 지도 SDK/GPS는 화면 진입 동작을 따른다. **플랫폼 지도 탭은 페이드하지 않는다.** 지도 texture를 통째로 흐리게 합성해 부하를 더하지 않는다.
- 페이드가 진행되는 프레임에는 페이지 Builder를 다시 실행하지 않는다. 페이지·방·원본 이미지의 그리기 경계를 분리한다.
- 하트 반응은 고정된 배치 안에서 `Transform`으로 이동·확대하고 부드러운 곡선으로 사라진다. 한 번의 900ms 반응 후 종료하며 상시 반복하지 않는다. 방/강아지 원본 이미지와 장착 좌표는 유지한다.
- 시스템의 **동작 줄이기**가 켜져 있으면 새 탭 전환과 강아지 반응을 멈춘다.
- 탐험 JSON 해석은 순수 함수로 분리하고 **모바일에서는 compute의 별도 isolate**에서 수행한다. 공개 이름·좌표·동반 근거/지정 대상과 보상 대기 처리를 유지한다. Web의 compute는 같은 이벤트 루프에서 실행되므로 Web worker/웹 시작 속도 개선으로 표현하지 않는다.

## 변경 파일

`lib/widgets/motion_tab_stack.dart`, `lib/main.dart`, `lib/widgets/pet_room.dart`, `lib/services/exploration_catalog.dart`, `test/app_motion_test.dart`, `test/exploration_parsing_test.dart`.

새 패키지·이미지·서버·키·저장 형식 변경은 없다. 이전 보안 헤더와 지도/입장/보상 정책도 유지한다.

## 검증 원칙과 결과

최종 소스 전체 Flutter 테스트 **275개 통과(3분52초)**, 포맷 **146개/변경 0**, 분석 **오류 없음(9.4초)**. 로컬 release Chrome에서 **18개 화면·상태, JS 예외 0건**을 확인했다. 빌드 출력 39개에 알려진 키·비공개 파일은 없었다. 검증에는 격리된 테스트 프로필과 모의 위치만 사용했고 실제 사용자 저장 자료를 변경하지 않았다.

실제 수치는 PROGRESS.md를 따른다. 최초 집중 검사 20개·자료/산책 12개, 신규 모션/자료/반응형 집중 26개를 통과했다. 기본 전체 회귀 275개·Chrome 신규 검사 6개와 로컬 release 빌드도 통과했다. 마지막 테스트 자산 경로 보완 뒤의 전체 회귀/렌더링 결과는 별도로 기록한다.

초기 생성 측정은 위젯 검사로 확인했다. 홈에서 상점·프로필·주변 목록은 존재하지 않고 지도 State만 남는다. 방문 후 화면을 보관하며, 전환 중 매 프레임 Builder가 다시 호출되지 않고 입력값이 유지됨을 확인했다. 이는 작업량 감소에 대한 근거이며 **실기기 FPS·콜드 스타트가 몇 초 빨라졌다는 측정은 아니다.**

Chrome 위젯 검사에서 Flutter의 기존 asset-message 제약(#159879)으로 직접 rootBundle 호출이 대기했다. 저장소의 기존 `sourceAsset` fixture 경로를 재사용했고, 네이티브에서는 실제 로더 비교를 유지했다. 테스트를 skip하거나 제한 시간을 늘리지 않았다. 실제 release에서는 정상 asset 로딩을 별도로 확인한다.

보조 녹화는 첫 새로고침/접근성 라벨 대기를 보완했다. 하트가 나타난 첫 화면과 종료 화면은 확인했으나 연속 screenshot 샘플이 충분하지 않아 GIF/부드러움/FPS 검증 결과로 채택하지 않았다. 관련 실패 로그를 남기고 앱 기능 변경을 확대하지 않았다.

## 남은 측정

- 실제 Android/iPhone의 profile/release에서 시작 시간·build/raster 프레임 시간·메모리 확인.
- Safari·저사양 기기·120Hz 기기에서 움직임과 OS 동작 줄이기 확인.
- Flutter Web 첫 실행에는 엔진·실행 스크립트 로딩 비용이 남는다. Next.js 참고 프로젝트와 동일한 실행 시간을 보장하지 않으며 캐시/배포 정책을 임의로 약화하지 않았다.

최초 수정은 로컬 반영과 검증만 수행했다. 이후 사용자가 Vercel 미리보기 배포를 별도로 승인해 **2026-12-02 최신 [모션 Preview](https://mungcation-test-fv2l4pdnu-kangtaehans-projects.vercel.app) 게시를 완료**했다. 원격 분석·release 빌드·키 제외 검사와 주요 경로 응답·보안 헤더 확인을 통과했다. 로그인 보호는 유지했고 Git push·main 병합·production 교체는 하지 않았다. 이전 공개 링크/APK는 이번 모션 변경을 포함하지 않는다.

공식 근거: [Flutter 성능 권장사항](https://docs.flutter.dev/perf/best-practices), [compute의 플랫폼별 실행](https://api.flutter.dev/flutter/foundation/compute.html), [Flutter Web 성능 측정](https://docs.flutter.dev/perf/web-performance).

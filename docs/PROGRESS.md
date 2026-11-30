# 멍케이션 모바일 개발 진행 상태

## 보안 재점검·강화 — 2026-12-01

- [보안 점검 보고서](SECURITY_AUDIT.md)에 위협 경계·발견 사항·수정·검사 한계를 기록했다. iOS PR의 job 전체 키 전달, 수동 작업의 넓은 키 범위, checkout 자격증명 보관, 외부 Actions의 변경 가능한 태그, 스크립트 출처가 제한되지 않은 CSP를 보완했다. 지도 클라이언트 키와 TourAPI 수집 키를 구별한다.
- iOS 분석/테스트는 키 없이 수행하고 main 빌드 단계만 지도 키를 받는다. PR/비main 수동 Android는 keyless debug 검증을 사용한다. Pages는 main의 명시적 수동 게시만 허용하고 자료 갱신 단계만 TourAPI 키를 받는다. 외부 Actions 7종은 공식 태그에서 읽은 SHA에 고정했다. 원격 macOS/CI 실행은 하지 않았다.
- CI JDK 17과 MapLibre 플러그인의 Java 21 컴파일 요구가 달라 Android CI를 21로 맞췄다. Gradle 8.14의 지원 범위이며 원격 빌드 성공을 주장하지 않는다. 앱 Dart 소스/저장 데이터/기능 정책은 변경하지 않았다.
- 알려진 키 원문·URL/base64 변형의 Git 이력 검사 **598 blob 일치0**. Pub **108개**와 플러그인에 고정 선언된 Maven **15개**의 OSV 조회에서 보고 항목 0건. 전체 네이티브 전이 그래프·SDK·OS를 완전 검사한 결과는 아니다. lockfile 유지 복원 성공, 경고 억제/강제 업그레이드 없음.
- 보안 계약 **5개**, 기존 Vercel 설정 **8개**, 빌드 키 분리 **5개**, 백업·사진·경로·설정 회귀 **25개 통과**. YAML 4개 파싱 및 Bash 구문 통과. 전체 포맷 **143개 변경0**, `flutter analyze` 오류 없음(17.1초). 직전 전체 Flutter 269개 결과와 이번 관련 회귀를 구별한다.
- 강화 CSP로 기존 최종 release를 격리 실제 Chrome에 실행: **18개 화면/상태, JS 예외0**. 인라인 및 외부 스크립트 삽입 2종은 실행되지 않고 정책 위반 이벤트로 차단됐다. 실제 사용자 자료·외부 공격 서버를 사용하지 않았다. Vercel 호스팅 접속 정보에 대한 개인정보 설명을 추가했다.
- 로컬 근거는 `artifacts/security-*`에 보관하고 공개 Git에서 제외한다. 서버 인증/보상 원장 미연결, 로컬/백업 평문, 실제 권한·Safari/iOS·전체 네이티브 의존성 및 키/저장소 관리 제한은 미검증으로 남긴다. 수정된 CI는 main에 병합 전 기본 브랜치에 적용되지 않는다. 보안 후속 Git/Preview 게시 결과는 완료 후 추가한다.
- **후속 게시 완료:** 보안 소스 `e6f3287dff27f770d035d96879466b6a934fc5b0` 정상 push. [보안 Preview](https://mungcation-test-oytfjshco-kangtaehans-projects.vercel.app) **Preview/Ready**, 원격 빌드 2분29초. 원격 출력 검사도 통과했다. production/인증 보호/자동 게시 설정 변경 없음.
- 메인·`/shop` **HTTP 200**, 없는 JS 자산 **404**를 확인했다. 세 응답 모두 강화 CSP와 Permissions-Policy 일치, frame DENY·nosniff·HSTS 적용. 인증/쿠키 헤더는 기록하지 않고 공개 보안 헤더만 검사했다. 로컬 `security-remote-headers.json`, `security-vercel-{deploy,inspect,build-remote}.log`. 문서 후속 커밋은 앱 코드를 바꾸지 않으므로 같은 Preview를 유지한다. main 병합·새 APK·스토어 배포는 하지 않았다.

## 기능·디자인 재평가 및 게시 준비 — 2026-12-01

- 사용자가 이번 요청에서 Git/Vercel 업로드를 명시 승인했다. 기존 main·스토어 배포·보호 설정은 유지하며 `codex/mvp-review-20261201` 브랜치와 기존 `mungcation-test` 프로젝트의 Preview를 사용한다. 실행 URL/원격 결과는 완료 후 이 항목에 추가한다.
- [기능·디자인 재평가](PRODUCT_REVIEW.md)에 실제 구현/실기기 미검증/서버 미연결을 구분했다. 기존 디자인과 산책·보상·저장 데이터를 유지하고, 보조 탭/주변 목록의 Android 뒤로가기 홈 복귀, 하위 상세의 우선 닫기, 포인트 부족 구매 상태, 0P 보유 아이템 장착/해제, 존재하지 않는 검색 안내를 수정했다. 플랫폼 지원 문서의 오래된 지도/안전 경로/웹 진입점 설명도 실제 소스에 맞췄다.
- `test/release_usability_test.dart` 2개를 먼저 실패 확인하고 구현했다. 테스트의 지연 생성/스크롤은 휴대폰 뷰포트와 안정화 대기를 사용해 실제 버튼을 검증했다. 기존 작은 화면/큰 글자 회귀를 유지했다.
- `flutter pub get` 성공, 전체 **143개 포맷**, `flutter analyze` **오류 없음(10.5초)**, 전체 Flutter **269개 통과(4분8초, 종료0)**. Vercel 설정/개인정보 검사 8개, 모바일 빌드 설정 5개, 웹 로더 2개 통과. 로그는 로컬 `artifacts/review-{pub-get,format,analyze,full-tests,vercel-tests,build-config-tests,loader-tests}.log`.
- 기본 `main.dart` 웹 release **빌드 성공(157초)**. 출력 39개에서 알려진 키·비공개 파일 0건. 최종 소스 69개 일치 검사 후 격리 실제 Chrome **18개 화면/상태**, JS 예외 0을 확인했다. 새 브라우저 등록/입력 오류·홈·상점·기록·탐험·주변 목록/지도·오류/빈 화면·넓은 화면 포함. QA 프로필/좌표만 사용했으며 실제 GPS/사진/보상 검증이 아니다. `artifacts/review-ui/after/verification.json`, `review-web-build.log`.
- 실제 Vercel 업로드 manifest **86개 전부 공개 필수 소스**, 누락/추가 비공개 파일 0건. Git 후보 301개 및 초기 staged 126개에서 알려진 키/비공개 파일 0건. 키·사진·GPS 원본·APK·로컬 QA 자료의 제외 규칙을 보완했다. 검토용 QA 화면 3개만 `docs/images/`에 복사했다. 개인 자료 삭제·초기화 없음.
- 이번에는 새 Android APK를 빌드하지 않았다. 직전 단계의 APK/에뮬레이터 결과는 이전 소스의 검증으로 구분한다. 최신 공통 Dart 변경은 전체 자동 테스트와 웹 release/렌더링 검증을 마쳤으며 실기기·iOS·스크린리더는 여전히 미완료다. 기존 transitive CupertinoIcons 글꼴 경고는 빌드에 남아 있고, 앱의 명시적 Material 아이콘/확인한 화면에서는 누락을 발견하지 않았다.
- **Git 게시 완료:** `codex/mvp-review-20261201`, 소스 커밋 `8c42e8ec9c0f1783b273d384999513f6b52f7a28`. 최종 staged 130개에서 비공개/알려진 인증값 0건을 확인한 뒤 정상 push했고 원격 SHA 일치를 확인했다. 누적 미커밋 구현·테스트·CI·문서를 검증된 스냅샷으로 보존했다. main 변경·강제 push 없음. [검토 브랜치](https://github.com/kangtaehan/mungcation/tree/codex/mvp-review-20261201).
- **Vercel 게시 완료:** 기존 `mungcation-test`의 **Preview / Ready**, 원격 빌드 3분18초(Flutter Web 컴파일 96.6초), 출력 39개 키/비공개 파일 0건. [최신 앱 확인](https://mungcation-test-f4khjhbye-kangtaehans-projects.vercel.app), [배포 검사](https://vercel.com/kangtaehans-projects/mungcation-test/7z1MPBG6MAnApX4V8hcJK2EHsuhB). production·보호 설정·Git 자동 배포 설정은 변경하지 않았다.
- 인증된 Vercel CLI로 `/`, `/shop`, `/main.dart.js`, `/assets/assets/data/pet_places.json` **모두 HTTP 200**을 확인했다. 메인·SPA 경로의 앱 로더를 확인했고, 원격 장소 자료는 저장소 원본과 바이트 단위로 일치한다. 응답에서 알려진 키 일치 0건. 응답/인증 헤더·비밀값은 공개 저장소나 로그 출력에 포함하지 않는다. 로컬 `review-remote-verification.json`, `review-vercel-{deploy,inspect,build-remote}.log`.
- 보호된 Preview는 브라우저에서 Vercel 로그인이 필요할 수 있다. 실제 Safari/iPhone은 검증하지 않았다. GitHub 연결 도구의 Draft PR 생성은 `403 Resource not accessible by integration`으로 실패했다. 코드는 Git CLI로 정상 업로드됐으며 PR/원격 CI 성공으로 표시하지 않는다. 필요 시 위 브랜치에서 main 대상 PR을 수동으로 열 수 있다. 자동 병합/스토어 배포 없음.
- 스토어 preflight는 통과했으나 임시 Bundle ID와 개인정보 처리방침 운영자 연락처/공개 URL 확정 경고가 남아 있다. 사용자의 출시 정책 결정을 임의로 채우지 않았다. 게시 결과를 기록하는 후속 문서 커밋은 앱 코드에 영향을 주지 않으므로 동일 Preview를 유지한다.

## 남은 UI 개선 후속 작업 — 2026-11-30

- 가까운 지도 마커를 화면 좌표 기준 수량 묶음으로 표시하고, 묶음에서 전체 장소명·주소를 스크롤해 실제 장소 상세를 선택하도록 구현했다. 확대/이동마다 다시 묶으며 화면 안의 장소를 앵커로 우선한다. 데이터 조회·동반 판정·보상·목적지·저장 데이터는 변경하지 않았다. 사진 추억 마커는 공공 장소 묶음에서 제외했다. 네이티브의 투명 포인터 처리와 드래그 판별을 유지했다.
- 상점의 꾸미기 6종 이모지를 실제 장착 `AccessoryPainter`의 픽셀 미리보기로 교체했다. 원본 캐릭터·방·착용 좌표와 구매/장착 처리는 보존했다. 외부 이미지·라이브러리·라이선스·서비스 추가 없음.
- 장소 상세의 도보 경로·지도 앱·연락처/주소 복사 버튼을 긴 동반 안내 위로 이동했다. 입장 조건·준비물·미확인 정보·출처·확인일·개인 메모는 생략하지 않았다.
- 새 테스트를 먼저 실행해 누락 기능/배치 실패를 재현했다. 2배 글자에서 수량 배지의 가로 넘침은 크기 내 맞춤과 전체 접근성 이름으로 처리했다. 목록 전체를 스크롤하도록 변경했다. 목록 테스트의 지연 생성/스크롤 애니메이션 대기 문제는 실제 두 번째 항목을 스크롤 후 선택하는 방법으로 확인 중이다. 기존 검사를 삭제하거나 skip하지 않았다.
- 변경 파일: `lib/widgets/map_place_groups.dart`, `android_walk_map.dart`, `illustrated_walk_map.dart`, `cosmetic_preview.dart`, `lib/features/shop_page.dart`, `place_details.dart`; 새 지도/미리보기/상세 배치 테스트 및 기존 네이티브 지도 회귀 테스트 확장.
- 초기 집중 검사: 마커/긴 이름/추억 10개 통과, 미리보기/장착/홈 10개 통과, 상세 배치 1개 통과. 최종 전체 검사와 APK 검증은 진행 중이며 아래 결과 확정 전 완료로 표시하지 않는다.
- 실기기 미연결. 실제 GPS/카메라·iOS/Safari·TalkBack/VoiceOver 검증은 미완료다. 공개 배포·Git push·외부 설정 변경 없음.
- 최종 전체 Flutter **267개 통과(6분57초, 종료0)**: `artifacts/ui-followup-full-final.log`. 새 지도 6개 및 네이티브 묶음·미리보기 2개·상세 배치를 포함한다. 큰 글자 목록의 실패는 지연 생성과 스크롤 안정화 전 터치하던 테스트 절차로 좁혀 수정했고 실제 두 번째 장소 선택을 검증했다. 초기 실패·구버전 사본의 중단된 전체/Chrome 실행은 통과 건수에 포함하지 않았다. 과부하를 줄이기 위해 소유 에뮬레이터/구버전 검사만 종료하고 최종 전체 검사를 재실행했다.
- `flutter pub get` 성공, 전체 **142개 포맷 변경0**, `flutter analyze` **오류 없음(42.5초)**. `ui-followup-{pub-get,format-check,analyze-final}.log`. Android QA debug APK **성공(1022.4초, 종료0)**, v2 서명 검사 성공. 최종 Dart 69개와 빌드 사본 일치. `artifacts/ui-followup/android/app-emulator-debug.apk` (195,378,510바이트), SHA256 `2b9e71d2c2a6a0a7f0a213895605232af73efec6600ca5768cfccf50a43a8a07`. 실제 배포용 서명/패키지 변경 없음. 기존 SDK XML/Java 플러그인 경고는 남아 있으나 빌드는 성공했다. Chrome과 최종 에뮬레이터 캡처 결과는 확인 후 별도로 기록한다.
- 최종 실제 Chrome **17개 통과(1분17초, 종료0)**: `artifacts/ui-followup-browser-final.log`. 지도 확대/장소 선택, 큰 글자 목록 스크롤, 미리보기 실제 픽셀 출력, 상세 경로 버튼, 기존 주변 목록 8개를 확인했다. 이번에는 웹 release 빌드/원격 배포를 다시 실행하지 않았다. 브라우저 검사를 iPhone Safari/실제 위치 검증으로 간주하지 않는다.
- 최종 APK를 Pixel_4a QA 패키지에 `install -r`로 설치해 홈·상점·프로필·탐험·방 **5개 실제 에뮬레이터 화면을 캡처하고 시각 검토**했다. 픽셀 상품 6종과 기존 방/홈 구조를 확인했다. `artifacts/ui-followup/android/{verification.json,home.png,shop.png,profile.png,exploration.png,room.png}` 및 `ui-followup-native.log` (종료0). 시작 직후 UIAutomator의 일시적 `null root node` 경고는 로그에 남아 있으며, 이후 각 실제 화면과 결과 JSON을 확인했다. 앱 PID의 UI 오류 패턴 0건. 기존 QA 프로필/잔액을 삭제·수정하거나 구매하지 않았고 실제 GPS·카메라·방문 보상은 실행하지 않았다. 소유 에뮬레이터만 검사 후 종료했다. 지도 SDK의 실제 GPS 연동과 iOS/보조공학 검증은 여전히 미완료다.
- 마지막 테스트 절차 보완까지 포함해 재확인한 정적 분석 **오류 없음(10.9초)**, 포맷 **142개 변경0(1.55초)**, 종료0. `artifacts/ui-followup-{analyze-verified,format-verified}.log`. 다음 우선순위는 실제 Android/iPhone의 지도·GPS·사진·보조공학 검증이며, 코드에 반영 가능한 후속 UI 항목 3종은 이번 자동 검사 범위에서 완료했다.

## UI/UX 전면 점검 및 개선 — 2026-11-30

- 사용자 요청의 기존 콘셉트 보존 원칙에 따라 기존 방·캐릭터·색상·런처·하단 메뉴를 유지했다. 홈 Lv/XP/포인트, 실제 기록 바로가기, 빈 방의 상점 이동, 등록 고정 CTA/필드 오류 이동, 탐험 조건 펼침, 중복 안내/지도 오류·장식 칩 정리와 한글 칩 공통화, 대비·아이콘·터치 토큰을 반영했다. 서비스·모델·API·보상 정책·저장 포맷은 변경하지 않았다.
- 긴 등록 폼 아래에서 제출할 때 오류가 보이지 않는 경우를 실패 테스트로 재현했다. 기존 필드/검증기를 모두 유지하고 해당 입력으로 스크롤하도록 수정했다. 초기 진행률의 접근성 값 오류도 바로잡았다. 테스트 삭제/skip/분석 완화 없음.
- `flutter pub get`, 전체 Dart **137개 포맷(변경0)**, `flutter analyze` **오류 없음(9.9초)**. 전체 Flutter **257개 통과(6분5초, 종료0)**, 실제 Chrome **24개 통과(1분39초, 종료0)**. 기존 저장 재실행·구매 경쟁·중복 보상·위치 오류·경로 단절·작은 화면 회귀 유지. 로그: `artifacts/ui-design-{pub-get,format-final,analyze-final,full,browser}.log`.
- 기본 진입점 release 웹 빌드 **성공(270.6초, 종료0)**. 공개 출력 39개에서 알려진 키/비공개 파일 0건. 실제 로컬 Chrome 수정 전 **10개**, 수정 후 상태 포함 **18개** 캡처·검토. QA 프로필/잔액/경험치/0거리 기록·에뮬레이션 좌표만 사용했고 실제 GPS 인증으로 간주하지 않는다. `artifacts/ui-audit/{before,after}/verification.json`, `comparison.png`, `ui-design-web-build.log`.
- 아이콘 **138개 사용 지점·69종** 목록화. 런처 16/24/32/48/96px 미리보기 확인 후 유지했다. 베이지 위 보조 글자 대비 **4.33→4.75**, 컨트롤 경계 **3.33 이상**. 전체 WCAG/스크린리더 인증을 의미하지 않는다. `artifacts/ui-audit/icon-inventory.json`, `contrast.json`, `launcher-sizes.png`.
- Android **debug APK 빌드 성공(676.9초, 종료0)**, v2 서명/ZIP/현재 소스 67개 일치. `artifacts/ui-audit/android/app-emulator-debug.apk` 195,361,998 bytes, SHA-256 `aeccba956aeba14ad0a171c041b2ada2d0c7e14320c33ebb4f7cdcd7348a5948`. 별도 QA 패키지의 데이터를 지우지 않고 설치/실행했다. Pixel 4a에서 홈·상점·마이·탐험·방 **5개 화면** 확인, 최근 앱 프로세스 로그에서 확인한 UI 오류 패턴 0. 실기기·GPS·카메라 검증과 구분한다.
- 에뮬레이터 초기 Android 시스템 UI 무응답으로 첫 캡처 시도가 실패했다. 대기 후 복구돼 동일 APK의 재검사가 통과했다. 앱 오류로 단정하거나 앱 변경/데이터 초기화로 덮지 않았다. `ui-design-native.log`, `ui-design-native-retry.log`, `ui-design-apk-signature.log`, `artifacts/ui-audit/android/{verification,source-check}.json`.
- 15개 기준·화면별 점수·변경 파일·디자인 토큰·공식 기준·전후 이미지는 [UI_UX_AUDIT.md](UI_UX_AUDIT.md). 관찰한 공통 UI의 휴리스틱 점수 **7.1→8.0/10**, 미확인 OS/실기기에는 점수를 부여하지 않았다. 사용 스킬: frontend-ui-engineering, accessibility-engineering, test-driven-development, git-workflow-and-versioning, debugging-and-error-recovery.
- **다음 우선순위:** 밀집 지도 마커/라벨 군집화는 기존 선택·긴 이름·경로 동작을 함께 바꾸는 설계가 필요해 별도 제안으로 남겼다. iOS/Safari 실기기·실외 GPS/카메라·TalkBack/VoiceOver는 미검증이다. 외부 배포·Git push·유료 자원/계정·비밀키 생성은 하지 않았다. 새 Vercel 링크는 만들지 않았으며 사용자가 `npx vercel`로 수동 반영할 수 있다.

## 주변 동반 매장 리스트 — 2026-11-30 (구현·자동 검증, 실기기 미검증)

- 기존 `PlacesSearchPage`와 데이터 공급/상세 화면을 재사용했다. 홈의 동반 매장 진입 시에만 위치 확인과 공개 동반 근거가 있는 매장 조회를 자동 실행한다. `IndexedStack`의 숨은 화면 생성 시 권한을 요청하지 않으며, 최근 목록과 필터/스크롤을 보존한다.
- 가까운 순(직선거리), 1/3/8km 범위, 카테고리/지역 검색, 20개씩 더 보기(공급자 조회 최대 60개)를 제공한다. 매장명 전체·카테고리·주소·동반 조건·출처·원자료 기준일을 표시하고 미확인 조건은 확인 필요로 남긴다. 일반 매장 목록에 근거 없는 가게를 넣지 않는다. 기존 공원 검색/즐겨찾기는 보존한다.
- 오래된 좌표를 현재 위치처럼 사용하지 않고 새 위치 조회 실패 시 지역 검색·재시도를 제공한다. 위치/네트워크 오류와 정상 조회 0건을 구분하고 요청 시간 제한·오래된 결과 무시·화면 이탈 후 갱신 방지를 적용한다.
- 목록의 지도 보기는 같은 필터 결과를 기존 산책 지도에 전달한다. 장소를 재검색하거나 산책 세션/이미 선택한 경로를 초기화하지 않는다. 상세→도보 길찾기와 즐겨찾기 준비 상태/개인 메모를 유지한다.
- 자동 조회 없는 기존 동작과 연결되지 않은 지도 버튼을 실패 테스트로 재현했다. 기존 검색·즐겨찾기·지도 집중 검사 **15개 통과**, 전체 Flutter 회귀 **249개 통과(6분 17초, 종료 코드 0)**. 이후 최종 한글 칩 폭 보완과 280dp/2배 글자 검사 추가는 전체를 반복하는 대신 아래 집중 검사로 확인했다. 전체 로그: `artifacts/nearby-list-full-final.log`.
- 최종 목록 위젯 **8개 통과(29초)**: 실제 홈→목록→지도, 숨은 화면 조회 차단/목록 유지, 위치 거부·오래된 좌표 차단·지역 검색, 실패 재시도/정상 빈 결과 구분, 범위·직선거리·같은 지도 결과, 더 보기/상세 진입, 좁은 화면·큰 글자, 근거 없는 가게 제외. `artifacts/nearby-list-font-focused-final.log`. Chrome 공통 회귀 **16개 통과**, 새 큰 글자 검사 포함 최종 Chrome 목록 **8개 통과(14초, 종료 코드 0)**: `artifacts/nearby-list-font-browser-final.log`. 검사 범위가 겹치므로 두 수치를 합쳐 고유 검사 수로 표기하지 않는다.
- 실제 release 화면에서 한글 카테고리 칩 잘림을 발견했다. Row 전환만으로는 남아 있어 한글 글자 수·테마 글꼴 크기·사용자 글자 배율에 맞는 레이블 폭을 확보했다. 최종 390×844/1280×900 화면에서 전체 레이블과 매장 이름을 확인했다(가로 화면 밖 항목은 스크롤). 초기 비교: `artifacts/verification/nearby-category-label-before.png`. 큰 글자 테스트는 렌더되지 않은 필터를 곧바로 찾는 대신 실제 세로→가로 스크롤 경로로 수정했다. 실패 검사는 제거/skip하지 않았다.
- 의존성 복원·전체 Dart 136개 포맷·정적 분석 오류 없음(31.5초), 최종 기본 진입점 **release 웹 빌드 성공(296.4초, 종료 코드 0)**. 알려진 키/비공개 파일 검사 **39개·키 일치 0·비공개 파일 0**. 최종 `lib` 67개가 빌드 사본과 일치한다. `nearby-list-pub-get.log`, `nearby-list-format-verified.log`, `nearby-list-analyze-verified.log`, `nearby-list-web-build-final.log`.
- 격리 Chrome release 실행에서 삼척 테스트 좌표 기준 실제 번들 장소 목록(14곳), 모바일/PC 화면, 중첩 경로 새로고침·브라우저 저장 유지·JS 예외 0을 확인했다. 좌표와 프로필은 QA 전용이며 실제 GPS 인증을 뜻하지 않는다. 근거: `artifacts/verification/nearby-release.json`, `nearby-web-mobile.png`, `nearby-web-desktop.png`. 자동 캡처의 SharedPreferences 이중 JSON/PowerShell 한글 전달 문제는 QA 스크립트만 수정했으며 앱 저장 형식을 변경하지 않았다.
- 수정 파일: `lib/features/places_page.dart`, `lib/main.dart`, `lib/features/walking_page.dart`, `test/nearby_places_list_test.dart`, `test/additional_widgets_test.dart`, `test/outing_widgets_test.dart`, 개발 계획/진행 문서. 기존 사용자 변경과 자료를 보존했다. 외부 API/패키지/키/서버를 추가하지 않았고 원격 배포·Git push를 하지 않았다.
- 근거: `artifacts/nearby-list-red.log`, `nearby-list-map-red.log`, `nearby-list-focused-final.log`, `nearby-list-extra-final.log`. 다음: 사용자 수동 테스트 배포와 실제 GPS/Safari 검증. APK는 이번 변경으로 재빌드하지 않았다. 현재 Vercel Preview는 이전 소스로 `Ready`를 확인한 상태이며 이 변경은 아직 원격 반영하지 않았다. 사용자가 VS Code 프로젝트 터미널에서 `npx vercel`을 실행하면 수정 소스로 새 테스트 배포를 만들 수 있다.

## Vercel 첫 원격 빌드 실패 수정 — 2026-11-30

- 사용자가 직접 만든 `mungcation-test` 첫 배포는 원격 로그에서 `python3: can't open file '/vercel/path0/tool/build_vercel.py'`로 실패했다. 읽기 전용 `vercel inspect --logs`로 확인했으며 원격 로그는 `artifacts/vercel-remote-build-failure.log`에 보존했다. 이번 에이전트 작업에서는 배포나 외부 설정 변경을 하지 않았다.
- 원인은 `.vercelignore`의 디렉터리 예외에 붙인 마지막 `/`였다. Vercel CLI 68.0.0 dry-run에서 `lib`, `web`, `assets`, `tool`이 모두 제외되고 루트 파일 4개만 포함되는 것을 재현했다. 실제 CLI 검증을 하지 않았던 이전 로컬 빌드 검사의 공백이다.
- 네 디렉터리 예외를 `!lib`, `!web`, `!assets`, `!tool`로 수정하고 하위 경로 예외와 모든 비밀 파일 제외 규칙은 유지했다. 모바일/Dart 소스는 변경하지 않았다.
- 새 `tool/audit_vercel_upload.py`로 전체 업로드 manifest를 로컬 필수 소스 목록과 대조한다. 수정 전 **4개 포함·80개 누락으로 실패**, 수정 후 실제 CLI dry-run **84개 포함·누락 0·예상 밖 파일 0으로 통과**. 비공개 설정·사용자 산출물은 업로드 목록에 없다. 근거: `artifacts/vercel-upload-before.json`, `vercel-upload-after.json`.
- `tool/test_vercel.py`에 빌드 스크립트 누락/개인 설정 포함 회귀 검사를 추가했다. Python **8개 통과**, diff 공백 검사 통과. 앱 소스 변경이 없어 이전 Flutter 242개·Chrome 9개·release 빌드 검사를 반복하지 않았다. 실제 Vercel Linux 빌드 성공은 재배포 전 미검증이다.
- 다음: 사용자가 **PC 프로젝트 루트에서 `npx vercel`을 다시 실행**해 수정 소스를 업로드한다. 대시보드 Redeploy는 이전 배포 소스를 사용하므로 이 누락 수정이 포함되지 않는다. 새 원격 빌드의 SDK 설치·의존성·release 결과를 확인한다.

## Vercel 웹 호환성 준비 — 2026-11-30

- 현재 변경이 많은 `codex/stabilize-walking-and-platforms` 브랜치와 사용자 변경을 보존한다. 최신 사용자 요청에 따라 기존 앱의 웹 지원·Vercel 정적 빌드 준비만 진행하며 배포·외부 설정·원격 Git 작업은 수행하지 않는다.
- 기존 Web 진입점, SharedPreferences 브라우저 저장, 이미지 웹 스텁, 평면 지도와 위치 패키지의 Web 구현을 확인했다. 기본 `main.dart` 저장소가 웹에서도 파일 저장소였고, `WebRepository`가 새 사용자에게 미표시 예시 반려견을 넣고 있었다. 실패 검사 후 플랫폼 저장소 선택과 빈 신규 상태로 수정했으며 기존 저장값은 보존한다.
- 산책 추억 패널이 웹에서도 네이티브 사진 복구를 호출하는 실패를 Chrome에서 재현했다. 웹에서는 날짜·추억 문구와 제한 안내만 제공하고 네이티브 촬영/복구 호출을 분리했다. 모바일 경로는 유지한다.
- Chrome에서 산책 시작 실패를 재현했다. `1 << 32`의 Web 비트 연산 차이를 동일 범위의 `0x100000000`으로 수정했다. 숨김 탭에서 산책을 일시정지하고 모바일의 백그라운드 정책은 보존한다. 실패 로그: `vercel-browser-hidden-red.log`, `vercel-browser-start-bound.log`.
- Chrome 실제 브라우저 **9개 통과(23초, 종료 코드 0)**: 신규 등록·픽셀 방, 재실행 저장, 구매/장착·포인트/산책 기록·중복 정산 방지, 기본 Web 진입점, 숨김 탭 GPS 수명주기, 사진/복구·백업/잠금 화면/GPX 제한. `artifacts/vercel-browser-final-verified.log`. 테스트용 위치와 잔액을 사용했으며 실제 센서 인증을 뜻하지 않는다.
- VM에서 추가 GPS 검사를 `testWidgets`로 실행했을 때 가상 시계에서 대기하는 문제가 있었다. 위젯을 검사하지 않는 수명주기 검사를 일반 비동기 테스트로 옮기고 세션 종료 후 소스를 정리했다. 검사 삭제/skip/시간 제한 완화 없이 집중 **5개 통과**. `vercel-readiness-vm-final.log`. Chrome 스크립트의 `$Browser` 옵션/`$browser` 경로 변수 충돌도 재현 후 이름만 수정했다.
- 의존성 복원 성공, 최종 Dart **135개 포맷(변경 0)**, 정적 분석 **오류 없음(25.3초)**, 전체 Flutter 회귀 **242개 통과(4분 30초, 종료 코드 0)**. 기존 저장/재실행·중복 보상·구매·GPS 오류·경로·작은 화면 검사를 유지했다. 로그: `artifacts/vercel-pub-get.log`, `vercel-format-final-verified.log`, `vercel-analyze-final-verified.log`, `vercel-full-tests-final-verified.log`. 최종 검증 사본: `C:/Windows/Temp/mungcation-tests-a23b3698caae40f8802cb00fac10d185`.
- SDK **Flutter 3.41.9 / Dart 3.11.5** 고정. Vercel 빌드/출력 보안/설정 Python 검사 **7개**, 로더 데이터 보존/저장소 거부 Node 검사 **2개** 통과. API 키/dart-define을 빌드에 전달하지 않으며 Git 자동 배포는 구성상 비활성화한다. 로더는 프로젝트의 기존 Flutter 정적 캐시만 정리하고 개인 데이터와 다른 앱 캐시는 유지한다.
- 동일 빌드 도구의 설치된 SDK 경로로 **기본 `main.dart` release 웹 빌드 성공(163.8초, 종료 코드 0)**. 한글 Windows 경로를 피한 ASCII 검증 사본의 `build/web` 출력이며 경로는 `artifacts/verification/vercel-build-workspace.txt`에 기록했다. 최신 원본 `lib` **67개 일치**. 빌드의 Cupertino 아이콘 폰트 참조 경고는 비치명적이며 미사용 의존성을 추가하거나 검사 옵션을 낮추지 않았다. 로그: `vercel-release-build-final.log`.
- 최종 출력 **39개**를 기존 로컬 인증키 원문/인코딩 변형과 비공개 파일 패턴으로 검사해 **키 일치 0·비공개 파일 0**. 실제 Chrome release 첫 화면, 390×844/1280×900 화면, 중첩 주소 새로고침과 동일 origin localStorage 유지 확인. 실행 중 JS 예외 0. 로컬 HTTP의 HTML/JS/CanvasKit 200, 없는 asset/JS 404와 보안 헤더 확인. 실제 Vercel 서버에서 확인한 결과는 아니다. 근거: `artifacts/verification/vercel-release.json`, `vercel-web-mobile.png`, `vercel-web-desktop.png`.
- 공식 Vercel 스키마에 대한 설정 인스턴스 검사 오류 없음. 제공 스키마 자체의 draft-04 메타 검증은 신규 services 정의 때문에 실패해 별도로 기록했으며 이를 Vercel 호스팅 성공으로 간주하지 않는다. `artifacts/verification/vercel-schema.json`.
- 추가/수정 파일 전체 목록·기능별 제한·승인 후 수동 Preview 절차: [VERCEL_WEB.md](VERCEL_WEB.md). 주요 파일은 `vercel.json`, `.vercelignore`, `tool/build_vercel.py`, `tool/audit_web_bundle.py`, `web/mungcation_loader.js` 및 플랫폼 저장소/사진/GPS 분기다. 사용 스킬: using-agent-skills, incremental-implementation, test-driven-development, ci-cd-and-automation, security-and-hardening, browser-testing-with-devtools. Chrome DevTools MCP 미구성으로 실제 Chrome 테스트와 격리 프로필 CDP로 대체했다.
- **미완료/다음 검증:** 실제 Vercel Linux SDK 설치·호스팅, iPhone Safari 실기기·실외 GPS. 네이티브 촬영/입체 지도/백그라운드 기록/파일 공유는 모바일 전용이다. 서버 인증·기기 간 동기화는 추가하지 않았다. 앱 APK는 이번 Web 변경으로 재빌드하지 않았다. 실제 배포·공개 URL·외부 프로젝트/계정 설정·Git push/main 병합은 수행하지 않았다.

## 모바일 Safari 확인용 웹 — 2026-11-26

사용자가 아이폰 Safari와 PC가 같은 Wi-Fi임을 확인했다. 기존 `lib/main_web.dart`를 현재 소스로 로컬 재빌드했으며 앱 소스·웹 기능을 새로 수정하지 않았다. 접속 주소: `http://192.168.6.133:61319/mungcation/?v=9533ec55`. PC와 서버가 실행 중인 같은 네트워크에서만 접근한다. 공개 게시·Git push·방화벽 변경은 수행하지 않았다.

최초 LAN 서버 실행은 자동 승인 검토가 번들의 인증키 포함 여부 미검증을 이유로 거부했다. 인증키/dart-define 없이 다시 빌드해 기존 OpenStreetMap 기본 설정을 사용한다. 출력 38개 전체에서 기존 설정의 인증키(원문·URL 인코딩·Base64 변형) 일치 0건, 비공개 설정 파일 0개, 현재 lib 67개와 선언된 장소 자료 4종 일치를 확인했다. 서버 시작 시 검사 기록과 JS 해시를 확인하고 Wi-Fi IP 한 곳에만 바인딩한다.

최종 웹 빌드 성공(173.5초). HTML·JS·bootstrap·CanvasKit Wasm·장소 자료 4종 HTTP 200과 JS SHA-256 `9533ec5530970c7ff09b53487cf34053f1d2ccbc0b96230e1db005285d3b0ff8`을 확인했다. `artifacts/web-mobile-keyless-build.log`, `artifacts/verification/keyless-web-audit.json`, `artifacts/verification/mobile-web-preview.json`. Safari 실기기 화면·GPS·카메라 검증은 수행하지 않았다. 웹은 기존 평면 지도이며 신규 입체 지도는 모바일 앱 전용이다. 소스 변경이 없어 기존 모바일 236개/네이티브 2개 검사를 재실행하지 않았다.

## 입체 산책 지도 — 2026-11-25

### 한도 중단 후 재점검 — 2026-11-26

기존 검사와 APK 기록을 보존한다. Android 동적 심벌 API와 생성 PNG 자체는 정상인데 실제 화면의 아이콘·문구 픽셀이 0인 실패를 재현했다. 비동기 GeoJSON 등록과 TextureView/플랫폼 합성 경로를 검사했으나 표시 검사는 해결되지 않았다. 관련 upstream 아틀라스 현상은 참고 자료이며 이번 기기의 정확한 내부 원인으로 확정하지 않는다. 실패 로그: `illustrated-atlas-surface-final.log`, `illustrated-texture-native-failed.log`, `illustrated-composition-native-failed.log`.

같은 SDK 설정 변경을 확대하지 않고 장소·발자국을 기존 Flutter 컴포넌트로 표시하도록 변경했다. SDK `toScreenLocationBatch`가 계산한 실제 좌표만 사용하며 Android 물리 픽셀과 Flutter 논리 픽셀을 변환한다. 카메라·GPS 변경 요청은 하나씩 처리하고 오래된 결과를 버린다. 장소·추억 문구 전체 줄바꿈, 지도 터치·접근성 선택, 갱신 후 제거를 보존한다. 건물·도로·실제 산책 선·현재 위치는 네이티브 지도다.

- 실패하는 표시·카메라 회귀 검사 후 수정했으며 집중 검사 3개가 통과했다. 실제 탭 누락도 재현해 짧은 탭·드래그를 구분하는 투명 Pointer Listener로 수정했다. 네이티브 지도 제스처를 가로채지 않으며 겹치는 카드도 한 번만 선택한다. `illustrated-touch-red.log`, `illustrated-touch-green.log`.
- 최종 소스로 `flutter pub get`, 전체 134개 파일 포맷, 정적 분석 오류 없음(22.7초), 전체 Flutter **236개 통과(5분 2초)**. 검사 사본과 현재 `lib` 67개 파일 SHA-256 일치를 확인했다. `illustrated-resume-pub-get.log`, `illustrated-touch-format.log`, `illustrated-touch-analyze.log`, `illustrated-touch-full.log`.
- Android 에뮬레이터 통합 검사 **2개 통과, 종료 코드 0**. 실제 타일/스타일 조회와 별도로 Flutter 장소 아이콘·한글 추억 라벨 픽셀(1939/1635개), 지도 좌표의 실제 탭 선택을 검사했다(42초, 빌드·설치 시간 별도). `illustrated-atlas-diagnostic.log`, `artifacts/verification/illustrated-atlas-diagnostic.json`. 테스트 캡처는 TextureView 배경을 누락할 수 있어 최종 일반 앱 APK를 설치하고 ADB 화면에서 입체 배경·장소가 함께 표시되는 것을 별도로 확인했다. 확대/축소와 평화 공원 핀의 실제 상세 진입도 확인했다. `artifacts/emulator/illustrated-map-region-final.png`, `illustrated-place-final.png`.
- **최신 APK**: `artifacts/android/app-emulator-debug.apk`, 221,395,333 bytes, SHA-256 `aac3f29b8348b339be2e496352693c8445c297f0b611a6c5e12b21a8755bc08c`. 일반 앱 진입점으로 debug 빌드 성공(233.2초), v2 서명·ZIP 무결성·현재 lib 67개 일치·3개 ABI MapLibre 라이브러리·투영 수정 코드 포함·비공개 설정 파일과 테스트 실행 코드 제외 확인. 별도 QA 패키지 `com.mungcation.mungcation.emulator` 설치·실행 성공. 원본 앱 자료 삭제와 원격 배포는 수행하지 않았다. `illustrated-map-final-apk.log`, `illustrated-map-final-signature.log`, `artifacts/verification/illustrated-map-android.json`.
- 최종 설치 앱에서 장소 카드 위의 드래그로 지도와 핀이 함께 이동하고 상세 화면은 열리지 않는 것도 확인했다. `artifacts/emulator/illustrated-map-drag-final.png`. 홈의 기존 픽셀 강아지 방을 유지하며, QA 프로필과 고정 에뮬레이터 좌표만 사용했다. 실제 GPS·카메라·iOS 실기기 검증과 앱스토어 배포는 수행하지 않았다.
- SDK URI 기반 `takeSnapshot`은 동적 자료가 없는 새 오프스크린 지도를 생성하므로 Android/Flutter 실제 화면 캡처를 사용한다. 고정 QA 좌표와 가상 이름만 사용하고 실제 산책·보상·공식 장소로 저장하지 않는다. 캡처 반환형 변환 빌드 실패도 수정했으며 통과로 계산하지 않았다.

- 모바일 지도에 MapLibre 0.27.1/OpenFreeMap을 연결하고 밝은 테두리의 회녹색 도로·연두 공원·크림/세이지/옅은 블루 건물의 45도 입체 스타일을 적용했다. 건물 색은 제공 높이에 따른 장식이며 용도·안전 등급이 아니다. 제공된 건물 footprint/높이만 쓰며 없는 높이·나무·횡단보도를 만들어 표시하지 않는다.
- 기존 GPS 추적은 유지하며 네이티브 위치 추적을 중복 활성화하지 않는다. 실제 경로·일시정지 단절·현재 위치는 GeoJSON, 발자국·확인된 장소·개인 추억 핀은 SDK 투영과 Flutter 표시를 연결한다. 기존 지도·브이월드 키·길찾기·검색·사용자 데이터는 보존한다.
- 지도 설정의 입체 선택 저장, 입체/평면 전환과 연결 지연 시 기본 지도 버튼을 추가했다. 웹·PC 렌더러는 유지한다. 공개 소스 근거/한계와 개인정보 고지를 갱신했다.
- 테스트를 먼저 추가해 실패를 확인했다(`illustrated-map-red.log`). 위젯 검사에서 스타일 Map/List 제네릭 추론에 의한 런타임 오류를 재현했다. 원인은 raw Map/List로 조립하면서 타입이 좁아진 것이며 해당 조립부 타입만 명시해 수정한다(`illustrated-map-widget-red.log`). 정적 분석만으로 검증을 대체하지 않는다.
- 수정: `pubspec.yaml/lock`, `android_map_configuration.dart`, `android_map_settings_page.dart`, `walk_map.dart`, 추가 `illustrated_walk_map.dart`, `illustrated_map_style.dart`, 지도 단위·위젯·네이티브 통합 테스트, 개인정보·개발 문서.
- 경로 선택 후 선 색상이 남는 문제와 지도 준비 전에 도착한 GPS가 중심 이동에서 누락되는 문제를 실패 테스트로 재현해 수정했다(`illustrated-map-route-color-red.log`, `illustrated-map-gps-red-final.log`). Fake의 SDK Map 인자 계약 오류도 수정했으며 Flutter 가상 시계와 실제 이미지 Future를 함께 진행시켜 검증한다. 디버그 실패 로그는 값·키 없이 예외 종류와 스택만 남긴다.
- 최종 의존성 복원·134개 Dart 포맷·정적 분석 통과. 색상 마무리 후 **전체 Flutter 236개 재통과(5분 21초)**, 새 지도 집중 위젯 3개 통과. 로그: `illustrated-map-pub-get.log`, `illustrated-map-format-final.log`, `illustrated-map-analyze-final.log`, `illustrated-map-widget-final.log`, `illustrated-map-full-palette.log`. 첫 전체 검사에서 Fake 계약 오류 1건이 있었으며 수정 후 전체 재검사했다. 한글 TEMP에 따른 VM 실행 오류는 기존 ASCII 격리 사본과 TEMP/TMP 지정으로 우회했다.
- 이전 색상 갱신 APK 빌드 기록(최초 네이티브 의존성 1668.6초, 색상 갱신 232.0초): 221,391,395 bytes, SHA-256 `15659dd9d0496d52ec303d7bad8f3ddfa7039a42d8cbccfe27990aab79b04ae2`. 현재 다운로드 파일과 검증 JSON은 위 최신 투영·터치 수정 빌드로 교체했다. 당시 67개 lib 소스·ZIP·v2 서명·3개 ABI·설정 JSON 제외를 확인했다. 증거: `illustrated-map-apk-palette-retry.log`, `illustrated-map-apk-palette-signature.log`.
- 테스트/제품 진입점을 바꾼 뒤 `mergeDebugJavaResource`가 디렉터리를 파일로 처리하는 생성 캐시 오류가 났다. 격리 빌드 루트 안의 `app/intermediates/incremental/debug-mergeJavaRes`와 `merged_java_res`만 경로 검증 후 재생성해 같은 소스 빌드를 통과했다. 소스·분석 기준·사용자 자료는 변경하지 않았다. SDK XML 버전 경고는 비치명적이며 숨기지 않았다.
- Pixel_4a Android 에뮬레이터에서 최종 팔레트의 실제 벡터 타일을 받고 스타일 해석·도로 데이터 존재·공원/건물/한국어 도로명 레이어 존재를 검사한 통합 테스트 **1개 통과(24초), CLI 종료 코드 0**. `illustrated-map-native-final.log`, `verification/illustrated-map-native-final.json`. Windows 셸의 stderr 경고와 실제 종료 코드를 분리해 기록했으며 보조 `flutter drive` 재사용 시도는 통과 건수에 포함하지 않는다. 테스트 앱을 제품 확인용 APK와 구분하고 제품 APK에 테스트 진입점이 포함되지 않은 것도 확인했다.
- 실제 야외 GPS·iOS 실기기 검증은 미완료다. 에뮬레이터는 고정 QA 카메라·위치로 검사했으며 실기기 검증을 대신하지 않는다. 별도 확인용 패키지의 QA 프로필만 사용하고 산책·보상을 생성하지 않았다. 원격 반영·배포 없음. 사용 스킬: `source-driven-development`, `test-driven-development`, `incremental-implementation`, `frontend-ui-engineering`, `git-workflow-and-versioning`, `debugging-and-error-recovery`.

## 사진 썸네일 지도 인터페이스 — 2026-11-23

메인 페이지에 [산책 추억 v2 · 클릭 프로토타입](https://www.figma.com/design/zWGwSJvqdSuwKS0DclVKWb?node-id=12-1363) 섹션을 만들고 촬영 제안·촬영·확인과 저장·추억 지도·상세의 5개 프레임을 한 줄로 정렬했다. 참고 오버뷰는 그 아래에 배치했고, [오버뷰 페이지](https://www.figma.com/design/zWGwSJvqdSuwKS0DclVKWb?node-id=11-479)에도 있다. Figma Present에서 13개 버튼·영역의 이동과 기록 중·일시정지 상태에서 종료 후 진입하는 두 경로를 직접 검증했다. 사진 없이 마치기는 기존 결과로 이동한다.

독립적으로 `artifacts/design/walk-memories-v2/`에 촬영 제안→촬영→사진 확인/저장→사진 썸네일 지도→추억 상세 5개 SVG와 전체 보기·13개 연결 명세·ZIP을 작성했다. 사진은 기존 픽셀 강아지의 명시적 예시이며 지도·날짜·개수도 설계용이다. 현재 앱의 카메라 핀과 새 썸네일 지도 디자인을 구분한다. 이번 작업에서 앱 코드는 변경하지 않았으며 Flutter 검사를 새로 실행하지 않았다.

로컬 원본 검증에서 텍스트 85개 가로 범위, SVG/클립 참조, 13개 선택 영역의 프레임 범위·전환 대상, ZIP 무결성·원본 일치를 확인했다. 촬영 중에는 하단 앱 메뉴를 숨겼다. 근거: `artifacts/design/walk-memories-v2/verification.json`, `overview.png`. 실제 카메라·사진 저장과 외부 자료 연동은 이번 Figma 검증 범위에 포함되지 않는다.

## 산책 사진 추억 — 2026-11-23

- 기존 산책·보상을 먼저 저장한 뒤 결과 화면에서 촬영/사진 없이 완료를 선택하도록 구현. 당시 반려견 이름·선택 사진·복구 대기 상태를 `WalkRecord`에 저장하며 이전 JSON은 기본값으로 읽는다.
- 주변 8km의 개인 추억 핀 → 날짜/이름/사진 기록. 공개 장소 상세는 저장된 방문 인증 식별자와 연결된 사진만 표시. 핀은 마지막 산책 기록 지점이며 촬영 위치 인증·동반 허용 근거가 아니다.
- 사진 저장 실패 재시도·촬영 취소·권한 오류·중단 사진 복구·백업 포함/파일명 변경·사진/기록 삭제 및 참조 보호 구현. 사진 추가로 보상을 재지급하지 않는다.
- 촬영 대기를 여러 기록에 남기면 재실행 시 다른 사진을 연결할 수 있는 문제를 실패 테스트로 재현했다. 대기를 마지막 촬영 대상 한 개로 제한하고 프로필 사진 복구가 이를 가져가지 않도록 수정했다.
- 수정: `walk_data.dart`, `app_data.dart`, `app_controller.dart`, `backup_service.dart`, `main.dart`, `history_page.dart`, `walking_page.dart`, `place_details.dart`, `pet_editor.dart`, `ui.dart`, `android_walk_map.dart`, `ios/Runner/Info.plist`; 추가 `walk_memory_panel.dart`, 신규 테스트 3개·실제 카메라 통합 테스트·`WALK_MEMORIES.md`; 개인정보 안내 갱신.
- 최종 검증: 의존성 복원·129개 Dart 포맷·정적 분석 통과. 신규 18개와 기존 탐험 8개를 포함한 집중 26개 통과, **전체 Flutter 230개 통과(3분 5초)**. 로그: `artifacts/walk-memory-focused-final.log`, `artifacts/walk-memory-full-verified.log`, `artifacts/walk-memory-analyze-final.log`. 실제 기기 연결 없음. 카메라·GPS·프로세스 종료 복구·iOS 실기기는 미검증이며 실제 카메라 통합 테스트를 실행하지 않았다.
- 회귀 중 추억 카드로 배지 항목이 화면 아래로 이동한 것을 확인해, 기존 배지 단언을 보존한 채 `test/exploration_flow_test.dart`에 실제 스크롤 도달 검사를 추가했다. 280dp·2배 글자에서 촬영 제안 창이 넘치는 문제도 실패로 재현하고 스크롤 가능한 창으로 수정했다. 촬영 복구 단일 대상 실패 로그는 `walk-memory-recovery-red.log`, 창 실패 로그는 `walk-memory-prompt-red.log`에 보존한다.
- 최종 확인용 debug APK: `artifacts/android/app-emulator-debug.apk`, 163,808,258 bytes, SHA-256 `3c039e9ef02b49fdd1942c5c5b6cf6c8cb214d4ae6b20d6bdec6ed67684fc1b8`. v2 서명·ZIP 무결성·65개 lib 소스 일치·복구 코드 포함·비공개 수집 키 제외 확인. `com.mungcation.mungcation.emulator` 별도 패키지이며 일반 APK와 기존 기기 자료는 변경하지 않았다. 이번에는 설치·실행하지 않았다. 최종 창 수정은 기존 격리 사본의 변경 소스 1개만 동기화해 재빌드했다(146.4초). 증거: `walk-memory-apk-final.log`, `walk-memory-apk-signature.log`, `artifacts/verification/walk-memory-android.json`.
- 별도 Figma 추가 작업: 새 빈 파일 `nv3A4sz2Dp0f3Cf4CxJYfW` 생성 및 세션 `527ecccb-caa7-4989-a087-0b0b1f74e48e` 시작 후 Starter 플랜 MCP 호출 한도 응답으로 중단했다. 이 파일에는 이번 사진 추억 화면·클릭 연결을 아직 작성하지 않았다. 아래 기존 완성 파일 `zWGwSJvqdSuwKS0DclVKWb`와 구분하며 기존 Figma 작업 기록을 보존한다. 유료 전환·기존 파일 삭제 없음.

## 최신 디자인 작업 — 2026-11-23

새 [멍케이션 · 모바일 UI v1](https://www.figma.com/design/zWGwSJvqdSuwKS0DclVKWb) Design 파일에 원본 8개 화면, 상태 프레임 33개, 5개 사용자 여정의 워크플로우를 배치했다. 홈, 처음 사용, 워크플로우를 프로토타입 시작점으로 등록했다. 산책 종료 취소는 요청 전 상태로 돌아가며, 장착 후 홈에서 리본과 목걸이의 픽셀 레이어를 확인할 수 있다.

사용자가 Figma 새 파일 구성을 선택했다. 기존 아이보리·베이지·딥그린, 실제 방 이미지와 하단 홈/지도/상점/마이를 유지한 **8개 화면의 로컬 SVG 원본·전체 보기·디자인 토큰·전환 설계·ZIP**을 `artifacts/design/figma-v1/`에 작성했다. 홈, 지도, 산책 중, 결과, 장소 상세, 꾸미기, 탐험 도감, 마이를 포함한다. 지도·거리·보상·획득 상태는 명시적 설계 예시이며 실제 기능·위치 확인으로 표시하지 않는다.

Figma 저장값에서 클릭 연결 177개와 대표 경로 9개를 검사했다. 대상 누락이나 도달 불가 프레임은 없었다. 핵심 화면 8개와 워크플로우의 렌더링, Noto Sans KR 텍스트와 원본 픽셀 방 이미지, 장착 예시 두 가지를 확인했다. 앱 소스 변경이 없어 이번에는 Flutter 검사를 재실행하지 않았다. 실제 GPS·지도 SDK·카메라 실기기 및 외부 데이터는 이번 Figma 작업에서 검증하지 않았다.

디자인 검사: 개별 SVG 8개·텍스트 178개 범위·클립 참조·화면 연결 대상·ZIP 무결성 통과. 전체 보기를 Edge로 렌더링하고 직접 확인했다. 근거: `artifacts/design/figma-v1/verification.json`, `overview.png`. 앱 소스 변경이 없어 Flutter 테스트는 이번 작업에서 재실행하지 않았다. 적용 스킬: `frontend-ui-engineering`, `plugin-management`.

워크플로우 원본은 `09-user-workflow.svg`, `workflow.png`, `workflow.json`, `WORKFLOW.md`에 있다. `prototype-flow.json`의 화면 간 이동 요약과 상세 예외 조건을 Figma 프레임에 반영했다.

워크플로우 검증: 27개 상태·52개 전환의 대상/화면 참조·시작점 도달·홈 복귀 경로·일시정지 복귀 조건, SVG XML, ZIP 원본 일치를 검사했다. 로컬 렌더링을 직접 확인했으며 결과는 `artifacts/design/figma-v1/workflow-verification.json`에 기록했다. 앱 코드가 바뀌지 않아 Flutter 검사는 새로 실행하지 않았다.

갱신: 2026-11-21. 이번 작업은 로컬 Android/iOS 개발·검증이며 원격 반영과 실제 배포를 수행하지 않는다.

최신 자동 검증: **Flutter 전체 212개 통과**, 지도 간소화 검사 3개와 휴대폰 화면 검사 12개 포함. 의존성 복원·124개 파일 포맷·`flutter analyze` 오류 없음. 이전 화면 대응 빌드의 Pixel_4a Android 15 네이티브 기능 통합 검사 1건 통과. 지도 간소화의 APK 반영 상태는 해당 기록을 따른다. **야외 실기기·실제 안전 경로·iOS 빌드는 미완료**다. 아래 과거 검사·APK 수치는 각 작업 시점의 기록이다.

## 시작 상태

- 프로젝트 구조·기존 소스·153개 Flutter 검사·플랫폼 코드를 확인했다.
- 기존 문서 수정과 미추적 산출물을 보존한다. 루트 `AGENTS.md`와 개발 계획을 새로 작성했다.
- Flutter 3.41.9 / Dart 3.11.5 / Android SDK 36 / Java 23 확인. Android 도구와 라이선스 정상.
- 연결된 Android/iOS 기기 없음. Windows에서 Xcode 실행 불가.
- 기존 기능을 새 기능으로 중복 작성하지 않고 누락·회귀를 보완한다.

| 단계 | 기능 | 상태 |
| --- | --- | --- |
| 1 | 실행·개발 환경 | 의존성·포맷·정적 분석·156개 Flutter 검사 통과 |
| 2 | 기존 디자인·픽셀 방 홈 | 디자인 보존, 홈·상점·마이 이동 및 작은 화면 자동 검사 통과 |
| 3 | 프로필·로컬 저장 | 실제 JSON 저장소를 새 컨트롤러로 다시 읽는 검사 추가·통과 |
| 4 | 캐릭터·상호작용 | 쓰다듬기 하트와 기존 딥그린 테마 검사 통과 |
| 5 | 지갑·구매 | 구매·잔액·저장 실패 등 기존 회귀 검사 통과 |
| 6 | 아이템 실제 장착 | 재실행 후 모자·리본 painter와 장착 설정 검사 통과 |
| 7 | GPS 산책 | 초기·재개 위치의 모의·오래된·미래·잘못된 값 거부 보완 및 검사 통과. 실기기 미검증 |
| 8 | 지도 발자국 | 발자국·중단 구간 자동 검사 통과. 실제 지도 미검증 |
| 9 | 결과·보상 | 재실행 후 동일 산책 재완료 시 중복 지급 방지 검사 통과 |
| 10 | 공원 방문 포인트 | 기존 구현. GPS·체류 현장 검증 미완료 |
| 11 | 동반 매장 검색·조건 | 실제 자료 연동 기존 구현, 검색·조건·규정·즐겨찾기 회귀 검사 통과. 현장 정보 재확인 대기 |
| 12 | 인도 우선 경로 엔진 | 미완료. 실제 보행자 경로만 연결, 인도 구조화 데이터 없음 |
| 13 | 전체 통합 테스트 | 자동 파일·화면 흐름 통과. 모바일 통합 테스트 2개 파일 작성, 기기 실행 대기 |
| 14 | Android APK | 최신 debug APK 빌드·복사 성공. v2 서명·ZIP 무결성·브이월드 기본 키 포함·수집용 설정 제외 확인 |

## 발견한 보완점

1. `tool/build_android.ps1`의 공용 지도 키 누락을 수정했다. ASCII 격리 사본에 `--project-dir`로 빌드를 연결하고 임시 define에는 브이월드 키만 전달한다. 관광공사 키는 포함하지 않는다. Python 검사에서 경로·키 분리·실패 코드 전달·임시 파일 삭제를 확인했다.
2. `WalkSession.start/resume`이 모의·오래된 위치로 기록 상태에 진입하는 문제를 실패 테스트로 재현한 뒤 수정했다. 잘못된 첫 위치에는 기록이나 초안을 만들지 않으며 재개 실패 시 기존 일시정지 상태와 경로를 보존한다.
3. 인도 우선 경로는 자료가 없어 실제 구현 완료로 주장할 수 없다. 도로명 경고를 실제 인도 안전 정보로 취급하지 않는다.

## 이번 자동 검증 결과

- `flutter pub get`: 통과. 기존 버전 제약을 유지했고 SDK `integration_test`와 필수 전이 의존성만 추가했다.
- `dart format .` 후 포맷 검사: 98개 파일, 추가 변경 0개. 기존 테스트 2개 파일의 포맷도 정리되었으며 동작 변경은 없다.
- `flutter analyze`: 오류·경고 없음.
- `tool/test_windows.ps1`: **156개 Flutter 검사 통과**. 한글 경로 문제에 대응하는 기존 ASCII 임시 사본에서 전체 실행했다. 로그: `artifacts/mobile-full-tests.log`.
- `python -m unittest discover -s tool -p 'test_*.py'`: **33개 통과**. 이 중 빌드 키·명령·네이티브 경고 검사 5개 통과.
- CI YAML 구조·main PR/push 트리거·SDK 고정·진단 업로드·읽기 전용 권한 검사 통과. `git diff --check` 통과.
- 이전 중단 시 자동 승인 검토가 사용량 제한으로 실행을 거부했다. 제한 안내 시각 이후 사용자 재개 요청에 따라 정상 승인 절차로 의존성·전체 테스트·빌드를 재시도했다. 보호된 실행을 우회하지 않았다.
- 첫 Android 빌드는 APK를 생성했지만 SDK XML 경고가 Windows PowerShell의 `ErrorActionPreference=Stop`에서 `NativeCommandError`가 되어 복사가 중단됐다. 빌드 자식 프로세스의 진단 출력을 stdout으로 합치고 실제 종료 코드를 보존하도록 수정했다. 실제 자식 프로세스가 경고를 출력하면서 0/7로 종료하는 회귀 검사를 실패→통과로 확인했다. 로그는 `artifacts/mobile-build-stderr-red.log`, 최초 빌드는 `artifacts/mobile-android-build.log`에 보존했다. 기존 격리 사본 재빌드가 종료 코드 0으로 성공했고 APK 복사까지 완료했다.
- PC에서 상속된 `DEBUG`가 Windows Gradle wrapper의 인자 출력을 켜는 문제도 확인했다. 빌드 하위 프로세스에서 이 변수만 제거해 인코딩된 define 값이 로그에 노출되지 않도록 보완했고, 실제 자식 프로세스 검사에서 실패→통과를 확인했다. 브이월드 앱용 키와 별개로 관광공사 수집용 키는 빌드 인자로 전달하지 않는다.

## 생성한 Android APK

- 파일: `artifacts/android/app-debug.apk` (163,729,822 bytes, 약 156 MiB).
- SHA-256: `50ce6df752217e428f06087493d3484d624ef5aa0f9543dda0307ed21b29f5af`.
- `apksigner verify --verbose`: 통과, APK Signature Scheme v2 확인. ZIP 내부 CRC 검사 통과.
- debug kernel에 브이월드 기본 키가 포함되고 관광공사 수집 키와 `app_keys.json` 파일이 포함되지 않음을 값 출력 없이 확인했다.
- 재빌드 로그: `artifacts/mobile-android-rebuild.log`. 상속 DEBUG로 출력됐던 빌드 define 인자는 로그에서 마스킹했다. 이후 도구는 DEBUG 상속을 차단한다.
- SDK XML 버전·외부 플러그인 Java 8/deprecated API 경고는 남아 있다. 빌드는 성공했으며 경고를 오류로 위장하거나 검사 규칙을 약화하지 않았다. SDK 도구 갱신은 별도 환경 관리 작업으로 남긴다.
- 실제 설치·실행·스토어 배포는 하지 않았다. 기존 디자인과 앱 기능은 보존했다.

## CI

`ci.yml`에 고정 Flutter 설치, 의존성 복원, 포맷, 분석, 테스트, debug APK와 실패 로그 artifact를 구성했다. PR에는 키를 전달하지 않고, 신뢰된 main 빌드에서 GitHub Secrets를 사용한다. 기존 Android 중복 자동 실행과 웹 자동 배포를 수동 실행으로 전환했다. 원격 push·Actions 실제 실행·스토어 배포·병합은 수행하지 않았다. 세부 사항은 `CI.md`에 기록했다.

CI 재확인 요청에 따라 실패 시에도 실행되는 Summary를 추가했다. 결과 상태와 상세 오류·진단 artifact·APK 위치를 안내한다. 앱 소스와 기존 작업 변경은 그대로 보존했다.

사용자의 후속 웹 확인 링크 게시 요청으로 이번 1회 웹 게시를 진행한다. main 직접 병합 없이 최신 소스 스냅샷을 별도 브랜치에서 게시하고 기존 자동 배포 비활성화는 유지한다. 공공 장소 자료 갱신은 수동 입력으로 선택할 때만 실행하도록 분리하여 검증된 스냅샷을 그대로 게시할 수 있게 했다. 게시 파일의 `build-info.json`으로 배포 커밋을 확인한다. 이는 스토어 배포 승인이 아니다.

최신 웹 release 빌드는 성공했다. 4종 장소 자료가 원본과 일치하고 최신 산책 소스가 빌드 사본에 포함됨을 확인했다. 검증 기록은 `artifacts/verification/web-latest-build.json`에 있다. 자동 승인 검토가 이전 원격 반영·배포 금지 지시를 이유로 새 preview 브랜치의 공개 push를 거부하여 실제 게시를 중단했다. main과 원격 브랜치, Pages 허용 브랜치 설정은 변경하지 않았다. 명시적인 공개 게시 승인 대기 상태이며 기존 웹 주소가 최신이라고 표시하지 않는다.

후속 확인에서 사용자가 확인용 웹에 적합한 방식을 판단해 진행하도록 위임했다. 앞서 제시한 범위대로 별도 preview 브랜치와 해당 브랜치의 임시 Pages 허용 규칙을 사용해 1회 게시한다. main 직접 반영·병합과 앱스토어 배포는 하지 않으며 임시 허용 규칙은 배포 후 삭제한다.

자동 승인 검토는 위임 답변을 공개 push의 명시적 승인으로 인정하지 않아 재시도를 거부했다. 원격 소스와 Pages 설정은 변경되지 않았다. 공개 게시 대신 검증된 최신 빌드를 `127.0.0.1`에만 바인딩한 로컬 확인 웹으로 실행한다. 공개된 기존 주소가 최신이라고 주장하지 않는다.

로컬 확인 주소: `http://127.0.0.1:56964/mungcation/`. HTTP 200, 컴파일된 JavaScript SHA-256 일치, 공원·문화 장소·음식점·관광공사 자료 4종 원본 일치를 확인했다. 이 주소는 현재 PC에서 서버가 실행 중일 때만 사용할 수 있으며 휴대폰·외부 공유용 공개 링크가 아니다.

## 웹 내 주변 조회 연결 수정

웹 실제 시작점 `lib/main_web.dart`에서 일반 `AndroidMapService`를 직접 주입해 공통 `PetFriendlyMapService`/`NationalParkMapService` 조합을 우회하고 있었다. 이 때문에 `내 주변`의 동반 장소 조회가 일반 검색기로 전달돼 실패하고, 공원·관광공사 장소 자료가 사용되지 않았다. 앞선 빌드·자료 파일 검증만으로는 이 시작점 연결 누락을 발견하지 못했다.

직접 주입을 제거해 모바일과 같은 공통 서비스 구성을 사용하도록 수정했다. `test/web_nearby_startup_test.dart`에서 실제 웹 main을 실행하는 실패 테스트로 재현한 뒤, 삼척 좌표 주변 실제 공원과 동반 확인 장소 반환·8km 반경·미확인 가게 제외 검사를 통과했다. 정적 분석과 포맷 검사는 통과했으며 전체 Flutter·Chrome 회귀 및 로컬 웹 재빌드를 진행한다. 지도 키나 기존 사용자 저장 정보는 변경하지 않았다.

수정 후 전체 Flutter 검사 **157개 통과**, `flutter analyze` 오류 없음, 99개 Dart 파일 포맷 검사 통과. 수정된 웹 재빌드 성공 후 같은 로컬 포트에 반영했고 실제 HTTP 응답과 `build-info.json`이 새 JavaScript SHA-256 `3ef1baa4ad29fc6a49b0c773f88d1f925920dcda78894462bae83036463caaf1`과 일치함을 확인했다. 확인 링크는 `http://127.0.0.1:56964/mungcation/?v=3ef1baa4`이다.

첫 브라우저 자동 검사는 Edge 자체 동기화 확인 창 때문에 시작 단계에서 지연됐다. 해당 검사 세션만 중단하고 설치된 Chrome을 명시해 같은 자료·공원·관광공사 회귀 검사를 다시 실행한다. 이는 앱 데이터나 동반 필터 오류와 구분한다.

추가 진단에서 Windows Flutter 테스트 서버가 CanvasKit URI를 네이티브 경로로 바꾼 뒤 슬래시 문자열과 비교해 JS/WASM을 404로 응답하는 것도 확인했다. 실제 앱 빌드에는 이 자산이 정상 포함돼 있다. `tool/test_windows.ps1`이 설치된 Chrome을 우선 선택하고, SDK 원본 CanvasKit을 격리 테스트 정적 경로에 복사하도록 보완했다. 현재 테스트에서도 해당 JS/WASM HTTP 200을 확인한 후 격리 테스트 iframe만 다시 로드해 **Chrome 검사 10개 모두 통과**했다. 테스트 단언·필터·SDK 코드를 약화하거나 수정하지 않았다. 최종 결과: Flutter 157개, Chrome 10개 통과, 정적 분석 오류 없음, 수정된 로컬 웹 제공 확인. 공개 배포와 원격 반영은 하지 않았다.

## v0.3~v1.0 후속 자율 개발

- 브랜치: `codex/stabilize-walking-and-platforms`. 기존 수정·미추적 파일 보존. 원격 push·배포 없음.
- Phase A/B: 기존 프로필·장착·지갑·GPS·기록 구현 유지. 이번 `flutter devices`에도 Android/iPhone은 연결되지 않아 실기기 완료는 미확정.
- Phase C 단위 1: 동반 불가 공개 규정이 있는 공원의 보상 자격 제외. `visit_eligibility_test.dart` 실패→수정→기존 산책 검사를 포함한 13개 통과.
- Phase C 단위 2: 상세 화면의 오늘 보상 가능액·이미 지급·잔여 한도 안내. 기본 산책 보상을 먼저 반영하며 조회만으로 포인트를 변경하지 않는다. 위젯 4개와 보상 자격 검사까지 5개 통과.
- 수정 파일: `models/walk_data.dart`, `services/app_controller.dart`, `features/place_details.dart`, 위 두 신규 테스트.
- Phase E 왕복 경고: 귀환 경로도 같은 코스 구성 함수로 평가하도록 수정. 왕복 위험 표시·귀환 전용 상태·기존 재탐색 검사 10개 통과. `features/walking_page.dart`와 신규 `round_trip_safety_display_test.dart` 수정.
- Phase D 전용 메뉴: 선택 필드를 추가하고 원문 표시·미확인 안내·즐겨찾기 저장 호환을 구현했다. 메뉴·기존 입장 규정 검사 9개 통과. 실제 자료가 없는 장소의 메뉴는 확인 필요로 유지한다.
- 공개 CI 읽기 확인: 기존 `d8ea751`의 [Android](https://github.com/kangtaehan/mungcation/actions/runs/44691687054), [iOS](https://github.com/kangtaehan/mungcation/actions/runs/44691686956) 작업은 성공. 로컬 새 CI 및 이번 변경의 원격 실행 결과가 아니다.
- 이번 포맷 검사: 103개 Dart 파일 변경 0개. `flutter analyze` 오류 없음. Python 33개, 전체 Flutter 167개 통과. 최신 APK 빌드 성공(443.2초). 로그: `artifacts/autonomous-full-tests.log`, `artifacts/autonomous-analyze.log`, `artifacts/autonomous-apk-build.log`.
- 최신 APK: `artifacts/android/app-debug.apk`, 163,732,938 bytes. SHA-256: `42166394001ac641bec7d10a44d7ff34cb2f1b631753498664132cab52b52508`. v2 서명·ZIP 무결성 통과. 변경한 모바일 소스 6개가 빌드 사본과 동일하고 새 메뉴·보상 계산 코드가 APK에 포함됨을 확인했다. 관광공사 수집 키와 로컬 키 설정 파일은 포함되지 않았다. 요약 기록: `artifacts/verification/autonomous-android-result.json`.
- 해결하지 못한 환경 경고: 기존 Android SDK XML 버전과 외부 위치 플러그인의 Java 8/deprecated API 경고. debug 빌드는 성공했으며 경고를 숨기거나 검사 조건을 완화하지 않았다.
- 다음 순위: Android USB 연결 후 기존 `integration_test`와 야외 권한·산책·방문·잠금 화면 검증 → 확인된 기기 오류 수정 → 인도·횡단보도 데이터 공급 검토 및 승인 → 실제 안전 경로 검증. 실제 메뉴 자료 없는 곳과 일반 매장 방문 보상 확대는 구현 완료로 간주하지 않는다. 개인정보 전체 삭제 후의 장소 중복 확인이나 위치 조작의 완전한 방어는 로컬 저장만으로 보장하지 않는다.

| Phase | 자동 검사·구현 상태 | 남은 실제 검증·외부 조건 |
| --- | --- | --- |
| A | 프로필·지갑·장착·픽셀 반응 기존 구현, 파일·화면 회귀 있음 | Android 실제 설치와 재실행 확인 |
| B | 권한 오류·GPS 필터·저장·완료 보상 기존 구현 | 야외 GPS·잠금 화면·기기 절전 정책 |
| C | 체류 인증·일일 한도·중복 방지 기존 구현, 동반 불가 제외와 상세 보상 안내 보완 | 실제 방문 시험, 서버 인증 없는 로컬 방어 한계 |
| D | 자료 공급·카테고리·규정·출처·메뉴 미확인 처리 구현 | 실제 전용 메뉴 자료는 없는 항목을 확인 필요로 유지 |
| E | 실제 도보 경로·안내 경고·왕복 평가·미확인 안내 | 인도·횡단보도 데이터 미연결, 검증된 안전 경로는 제공 제한 |

## 안전 우선 경로 후속 구현

- 신규 코드: `models/route_safety_evidence.dart`, `models/pedestrian_route_options.dart`, `services/pedestrian_router.dart`, `services/osm_pedestrian_service.dart`.
- 연결: `map_service.dart` 선택형 인터페이스, `pet_friendly_map_service.dart` 실제 공급자, `walking_page.dart` 조회·비교·재탐색, `walk_navigation.dart` 왕복 근거 결합, `route_safety.dart` 자료 기반 평가.
- 기존 브이월드 배경과 일반 도보 경로 유지. 추가 키·가입·유료 API·원격 반영·배포 없음.
- 직접 연결된 OSM 노드 그래프에서 Dijkstra 탐색. 분리 보행로·횡단 근거가 모두 있는 코스만 우선 후보로 표시. 보행 금지·출입 허가·조건부 제한·불명확한 방향·미확인 문·차도 중복선·누락 좌표는 보수적으로 제한.
- 직선 2km, GPS 오차 35m 이하, 지도 진입 공백 8m 이하, 조회 범위 내부, 최대 6km 및 빠른 경로 대비 2.5배 이하 조건. 시간은 추정값, 후보는 현장 안전 인증이 아님.
- 범위별 메모리 캐시 10분·3개. HTTP 시간·응답 크기·노드 수·교차 계산량 제한, 간격을 둔 최대 2개 조회 대기열. 실패 시 데모를 만들지 않으며 일반 경로를 유지한다. 자동 안전 재탐색 실패 시 오래된 안전 안내는 해제한다.
- 왕복은 양쪽 근거를 요구하고, 가는 길이 같아도 돌아오는 길이 다르면 비교한다. 출처 링크와 좌표 주변 범위 전송 안내를 UI와 개인정보 문서에 추가했다.
- 테스트: 관련 19개 및 최종 기능 단위 15개 통과. 자동차전용 표식의 보행 금지 처리까지 포함한 당시 최종 전체 182개 검사·분석·APK 빌드가 통과했다. 이후 MVP 보완의 최신 검사·APK는 아래 후속 기록을 따른다. 테스트 fixture는 앱에 연결하지 않는다.
- 실제 서버 조회: 삼척의 고정 공개 영역으로 Overpass 주 서버와 공개 대체 인스턴스를 확인했으나 모두 이 실행 환경에서 시간 초과. 실제 연결 성공·전국 이용 가능·현장 안전 확인을 완료로 기록하지 않는다. 공급자 장애 원인은 확정하지 않았다.
- 실제 GPS·실시간 서버용 `integration_test/safety_route_test.dart` 작성, 기기 없음으로 미실행. 상세 조건·공식 자료 근거는 `SAFE_WALKING_ROUTES.md` 참조.
- 안전 경로 최종 소스의 APK 빌드는 통과했고 이후 생년월일·탐험 등 MVP 보완 APK로 갱신했다. 최신 해시는 아래 후속 기록을 따른다.

## MVP 후속 보완 (2026-11-21)

- 분석 분류와 8단계 계획: `MVP_IMPLEMENTATION.md`. 기존 홈·내비게이션·저장소·사용자 데이터 보존.
- 프로필: 선택 생년월일, 만 나이 자동 계산, 날짜 선택 UI, 기존 수동 나이·사진 변경 호환. 잘못된 달력 날짜와 미래 날짜 백업을 거부.
- 산책: `core/walk_rules.dart`에 기존 GPS·체류·보상 초기 설정을 모았다. 수치를 확정된 운영 정책으로 간주하지 않으며 기존 필터 동작을 유지.
- 꾸미기: 산책 조끼 실제 픽셀 레이어, 산책 발자국 벽 액자, 구매·장착 해제·배치 저장. 새 라이브러리 없음.
- 탐험: 사용자 지정 지역인 몽촌토성역 주변(올림픽공원)과 삼척시(삼척장미공원)만 초기 배지 대상으로 연결. 기존 관광공사 좌표·동반 상세를 재사용하고 공식 시설 규정을 보충. 전국 임의 대상 생성 없음.
- GPS 체류→조건 충족 산책 종료→배지 저장. 일일 포인트 한도에 도달해도 배지는 기록하며 추가 포인트 이중 지급 없음. 저장 실패·중복 완료·미달 산책을 검사.
- 도감: 마이→탐험 도감, 잠금 조건·원문 출처·지도 경로·획득 산책 기록으로 이동. 지도에 주변 배지 대상의 획득 상태 표시. 개별/전체 산책 삭제에 따른 배지 삭제 연결.
- 실제 JSON 파일 재시작 및 사진 없는 백업 왕복에서 생년월일·의상·장식·배지 유지 확인. 고아 배지는 백업 복원 시 거부.
- 새 검사 15개 통과: 초기 14개는 `artifacts/mvp-slices.log`, 추가 정산 경계는 `artifacts/mvp-final-startup-tests.log`의 최종 16개 회귀에 포함한다. 전체 회귀 중 시작점 검사의 실제 자산 읽기와 가상 시간을 분리했다. 중단 산책 복구를 자료 읽기보다 먼저 수행하도록 수정했고, 일반 산책 종료까지 선택적 탐험 자료를 기다리던 불필요한 의존성도 제거했다. 지정 장소 방문을 포함한 종료만 진행 중 자료 로드를 기다린다. 자료 불가·초기화 중에도 시범 장소 추가 포인트는 지급하지 않는다. 기존 SDK·자료·필터·테스트 제한 시간·검증 조건은 약화하지 않았다.
- 추가 정산 경계까지 포함한 **최종 전체 Flutter 197개 통과(4분 13초)**. 시작·종료·화면 16개 회귀, 생년월일·꾸미기·저장·백업, 기존 GPS·보상·주변 조회·기본 UI 모두 통과. 의존성 복원·120개 Dart 파일 포맷·Flutter 분석 오류 없음. 로그: `artifacts/mvp-full-tests.log`, `artifacts/mvp-final-startup-tests.log`, `artifacts/mvp-analyze.log`, `artifacts/mvp-pub-get.log`.
- **최종 Android debug APK 빌드 성공(191.2초)**, v2 서명·ZIP 무결성 통과. `lib/` 63개 소스가 빌드 사본과 동일하며 VWorld 설정 포함·비공개 수집 키와 설정 파일 제외 확인. APK: `artifacts/android/app-debug.apk`, 189,500,574 bytes. SHA-256: `12cb65bed7fb884089ca6653da1d89fb81117fbac536de6c725a74953ecff0f8`. 증거: `artifacts/mvp-apk-build.log`, `artifacts/mvp-apk-signature.log`, `artifacts/verification/mvp-android-result.json`.
- `flutter devices --machine` 재확인 결과 Android/iOS 연결 없음 (`artifacts/mvp-devices.json`). 야외·카메라·잠금 화면·시설 허용 구역·실제 안전 경로 및 macOS/Xcode iOS 검증을 자동 검사 통과와 구분한다. 기존 SDK XML 경고는 남아 있으나 debug 빌드는 성공했다. 원격 push·main 병합·자동 배포 없음.
- 야외 탐험 통합 검사 `integration_test/exploration_visit_test.dart` 작성, 기기 없음으로 미실행. 실제 사진·위치·허용 산책로·잠금 화면·iOS 빌드는 아직 검증 필요.
- 세부 정보와 자료 링크: `EXPLORATION.md`. 배지 자동화는 기기 내 판정이며 회원 서버·서버 부정행위 방어·AI 생성은 미연결 유지.

## 실기기 검증 대기

GPS 허용·거부·영구 거부·서비스 꺼짐, 실제 거리·체류, 잠금 화면 기록·알림·배터리 정책, 지도 핀·발자국, 카메라·사진, 앱 종료·재실행을 Android/iPhone에서 확인해야 한다. 자동 테스트와 APK 빌드만으로 이 항목을 완료 처리하지 않는다.

`integration_test/mobile_flow_test.dart`와 `integration_test/device_location_test.dart`를 작성했다. 실행 명령과 실제 위치 허용·거부·지도·사진 확인표는 `MOBILE_VERIFICATION.md`에 있다. 다음 순서는 Android 실제 기기 검사 → 발견한 문제 보완 → macOS/Xcode의 iOS 빌드·검사 → 인도 구조화 데이터 확보 후 경로 엔진 설계다.

## 휴대폰 화면 대응·에뮬레이터 (2026-11-21)

- `adaptive_layout.dart`: 실제 본문 폭과 글자 배율 기반 카드 재배치, 본문 최대 720dp. 홈 액션·통계, 상점, 마이·검색·등록에 적용. 글자 강제 축소 제거, 기존 방 이미지 비율 유지.
- `map_explorer_layout.dart`: 남은 높이 360dp 미만이면 지도·검색·정보를 한 스크롤로 표시. `main.dart`: 키보드가 열리면 하단 메뉴를 숨겨 편집 공간 확보.
- 실패 재현 후 반응형 12개 포함 관련 23개, 전체 209개 검사 통과. 펼친 지도 시트의 화면 전환 후 높이 유지도 검증했다. 범위는 `RESPONSIVE_MOBILE.md`를 따른다. 로그: `artifacts/responsive-red.log`, `artifacts/responsive-focused.log`, `artifacts/responsive-full-tests.log`, `artifacts/responsive-analyze.log`.
- Pixel_4a AVD와 WHPX 가속 정상, emulator-5554 부팅 완료. 원래 화면 1080×2340/360dpi, 글자 1.0 기록.
- 기존 앱 debug 서명 불일치로 덮어쓰기 설치 거절. 기존 앱 삭제·데이터 초기화 없음. `.emulator` 접미사를 사용하는 선택적 debug 분리 및 `tool/build_android.ps1 -Emulator`를 추가.
- 초기 환경 변수 선택 값이 APK에 반영되지 않아 격리 `gradle.properties` 명시 방식으로 좁혀 수정. 최종 일반/확인용 APK의 패키지 식별자·ZIP 무결성·v2 서명 검증 통과. 최신 확인용 APK를 설치하고 정상 등록 화면으로 실행했다. 기존 앱은 보존했다.
- Android 실제 저장소 재실행·장착·중복 정산·화면 이동 통합 검사 1건 통과. 테스트 프로필·FakeLocation은 일반 앱과 분리했다. 네이티브 2배 글자 등록 화면 확인. 연속 가상 해상도 변경의 System UI ANR 캡처는 성공으로 계산하지 않으며 원래 크기·밀도·글자 배율로 복원했다. 상세 원인과 한계: `RESPONSIVE_MOBILE.md`.
- 최종 일반 APK: 163,795,014 bytes, SHA-256 `c94e52f2e78cb5ff8dd6baa8aeb2477535ee617d08a60987bb97eabf793a45b1`. 확인용 APK: 163,791,574 bytes, SHA-256 `7234d953371644cec9475a6ea8b46e4f3577f3e57e40e2aba13cf937f99a8ab1`. 64개 lib 소스 일치·설정 파일 및 비공개 수집 키 제외 확인. 증거: `artifacts/verification/responsive-android-result.json`, `artifacts/responsive-standard-final-build.log`, `artifacts/responsive-emulator-final-build.log`, `artifacts/emulator/native-flow-driver.log`.
- 수정 파일: `lib/widgets/adaptive_layout.dart`, `home_dashboard.dart`, `map_explorer_layout.dart`, `lib/main.dart`, `lib/features/shop_page.dart`, `pet_editor.dart`, `android/app/build.gradle.kts`, `tool/build_android.ps1`, `test/responsive_phone_test.dart` 및 개발·진행 문서.

## 지도 정보 간소화 (2026-11-21)

- 수정: `lib/features/walking_page.dart`, `test/map_quick_actions_test.dart`, 개발 계획·진행 문서.
- 마지막 위치 정확도·시각, 중복 현재 위치 텍스트 버튼, 전체 폭 로딩 막대와 상시 권한 설명을 제거. 지도 위 현재 위치 컨트롤은 유지한다.
- 같은 공간에 `주변 다시 찾기`와 `산책 기록` 바로가기 추가. 전자는 실제 위치를 새로 조회하고 기존 주변 검색을 호출하며 요청 중에는 비활성화한다. 후자는 기존 통계·달력 화면을 재사용한다. 서버 응답 시간을 단축했다고 주장하지 않는다.
- 요청 중에는 제목 옆에 작은 진행 표시 하나를 제공한다. 위치 권한·실패 안내와 기기 설정 버튼은 유지한다. 검색 데이터·산책 보상·위치 필터·디자인 테마 변경 없음.
- 새 검사 3개를 구현 전에 실패로 재현한 뒤 모두 통과: 실제 기록 화면 이동, 주변 재조회·중복 요청 방지·빈 결과 안내, 위치 거부와 설정 진입점 유지. 로그: `artifacts/map-quick-actions-red.log`, `artifacts/map-quick-actions-green.log`.
- 의존성 복원·124개 Dart 포맷·정적 분석·전체 Flutter 212개 회귀 검사 통과(6분). 로그: `artifacts/map-ui-pub-get.log`, `artifacts/map-ui-format.log`, `artifacts/map-ui-analyze.log`, `artifacts/map-ui-full-tests.log`.
- 최신 확인용 APK 빌드 성공(Gradle 652.2초), v2 서명·ZIP 무결성·64개 lib 소스 일치·비공개 수집 키 제외 확인. `artifacts/android/app-emulator-debug.apk`, 163,795,970 bytes, SHA-256 `cd0edc910a172b4ce35586e7799d80a04210a59179b063d06dd4e29853c13e5f`. Pixel_4a의 별도 `.emulator` 앱에 업데이트 설치·실행 성공. 원본 앱 삭제·데이터 초기화 없음. 이 작업은 확인용 APK만 갱신하며 일반 APK는 앞선 화면 대응 빌드다.
- 증거: `artifacts/map-ui-emulator-build.log`, `artifacts/map-ui-apk-signature.log`, `artifacts/verification/map-ui-result.json`. 이번 변경의 지도 화면은 위젯 검사로 검증했으며, Android 지도 화면 직접 조작·야외 GPS 검증을 새로 수행한 것으로 간주하지 않는다. 이전 네이티브 통합 검사 1건과 구분한다. 원격 반영·배포 없음.

## 앞선 확인용 웹 미리보기

사용자의 확인 링크 요청에 따라 기존 웹 진입점만 최신 공통 소스로 재빌드했다. 제품 소스·모바일 디자인·기존 저장 데이터 변경과 외부 게시·Git push는 없다. 빌드 성공(218.7초), 전체 Dart 소스 일치·공공자료 4개 일치·비공개 수집 키/설정 파일 제외 확인. 새 로컬 서버의 HTML·JavaScript HTTP 200 및 실제 응답 SHA-256 일치 확인.

- 현재 PC 전용 URL: `http://127.0.0.1:61319/mungcation/?v=447375c9`
- JavaScript SHA-256: `447375c9f8bbf5fe5583284ab487aa2dd95a7f48b4b52a51992881e8767627f2`
- 근거: `artifacts/web-latest-build.log`, `artifacts/verification/web-latest-build.json`, `artifacts/verification/local-web-preview.json`.
- Chrome 시작점 자동 검사는 실행 도구의 변수 충돌을 Chrome 경로 명시로 우회했으나 테스트 본문에서 완료되지 않아 중단했다. 브라우저 자동 검사 통과로 기록하지 않는다. 최신 미리보기 빌드·실제 HTTP 자산 응답 확인과 구분한다 (`artifacts/web-preview-smoke.log`).
- APK·전체 197개 모바일 회귀 결과는 위 기록을 유지한다. 웹 미리보기의 실제 GPS·사진·잠금 화면 지원을 모바일 검증 완료로 간주하지 않는다.

## 이전 작업에 적용한 Agent Skills

- `using-agent-skills`: 작업에 맞는 지침 선택.
- `planning-and-task-breakdown`, `incremental-implementation`: 기존 구현을 기준으로 계획·진행표 작성과 작은 변경.
- `test-driven-development`: GPS 초기 위치 및 빌드 전달 실패 재현 후 수정·회귀 검사.
- `git-workflow-and-versioning`: 기존 사용자 변경 보존, 원격 반영 금지 준수.
- `source-driven-development`, `security-and-hardening`: 공식 CI 문서 확인, 비밀값·앱용 지도 키와 수집용 키 분리.
- `ci-cd-and-automation`: main PR/push 검사·APK·진단 로그 자동화.
- `code-review-and-quality`: 수정 코드·종료 코드·권한·실패 경로 검토.
- `debugging-and-error-recovery`: Android SDK 경고와 PowerShell 실패의 원인 분리 및 회귀 방지.

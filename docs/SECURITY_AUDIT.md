# 멍케이션 보안 점검 — 2026-12-01

## 결론과 범위

현재 소스·접근 가능한 Git 이력·키 없는 웹 산출물·CI 설정·기기 저장/백업/외부 링크 경계를 확인했다. 확인된 CI 비밀값 범위와 웹 스크립트 정책의 방어 미흡을 수정했다. **검사 범위에서 알려진 키 유출이나 조회된 패키지 취약점은 발견하지 못했다. 전체 보안 인증·침투 테스트·스토어 출시 승인이라는 의미는 아니다.** 실제 게시 상태는 PROGRESS.md의 이 점검 항목을 따른다.

검사 대상 자산은 API 키, 사진·GPS·프로필, 로컬 지갑/기록, GitHub 자격증명, 웹 실행 코드다. 신뢰 경계는 외부 백업/이미지→파서, 사용자 설정→HTTPS 서비스, 공개 자료→동반/경로 표시, PR 코드→CI 비밀값, 정적 웹 파일→브라우저 로컬 저장소로 구분했다.

## 확인한 문제와 수정

| 항목 | 발견 내용 | 조치·검증 |
| --- | --- | --- |
| CI 비밀값 범위 | iOS PR 작업 전체에 지도 키 환경 변수가 있었고 일부 수동 작업도 job 전체에 키가 전달됨 | iOS도 PR은 keyless, main 빌드 단계만 지도 키 사용. 분석/테스트와 키 사용 단계를 분리. 자료 수집 키는 main의 명시적 갱신 단계에만 제공 |
| Git 체크아웃 | 일부 워크플로가 기본 자격증명 보관 설정 사용 | 모두 `persist-credentials: false` |
| 공급망 방어 | 외부 Actions가 이동 가능한 버전 태그를 참조 | 동일 버전 태그의 공식 저장소 커밋을 조회해 7종 Actions를 SHA에 고정. 버전을 임의로 올리지 않음 |
| 웹 CSP | 기존 정책은 object/frame 방어만 있고 스크립트 출처 제한이 없었음 | self 스크립트만 허용하고 WebAssembly 실행만 별도로 허용. 인라인/외부 삽입 스크립트 2종이 실제 Chrome에서 차단됨 |
| CI 실행 환경 | 고정 MapLibre 플러그인은 Java 21을 요구하지만 Android CI는 17로 설정돼 있었음 | JDK 21로 맞춤. Gradle 8.14의 지원 범위 내. 실제 원격 Android CI 빌드를 실행한 결과로 표시하지 않음 |
| 개인정보 설명 | 테스트 호스팅 플랫폼의 접속 정보 처리 설명이 빠져 있었음 | Vercel 호스팅/인증과 앱 회원 인증의 차이를 PRIVACY.md에 추가 |

CI 비밀값의 조건문은 정상 워크플로에서 PR에 키를 전달하지 않도록 하는 방어다. 저장소 쓰기 권한으로 워크플로 자체를 수정할 수 있는 사람까지 절대적으로 차단한다는 의미가 아니다. 운영용 서버 비밀값은 GitHub Environment 승인·신뢰된 브랜치 제한 등 관리 설정도 별도로 확인해야 한다. 이 설정은 임의 변경하지 않았다.

## 키·Git·배포

- 접근 가능한 Git의 서로 다른 blob **598개**를 알려진 로컬 키의 원문/URL 인코딩/base64 형태와 대조해 일치 0건. 이력 재작성·키 폐기/생성 없음. 알 수 없는 키나 모든 원격 숨김 참조까지 없음을 보장하지 않는다.
- `config/app_keys.json`, 환경·서명 파일, APK·개인 사진·GPS 내보내기·로컬 QA 자료는 Git/Vercel에서 제외한다. 공개 소스와 출력은 별도 검사한다.
- 기존 웹 release **39개 파일**, 알려진 인증값/비공개 파일 0건. Vercel은 키 없는 빌드를 사용한다. 서버용 TourAPI 키를 앱/Web define에 넣지 않는 기존 빌드 테스트도 통과했다.
- VWorld 키는 모바일 클라이언트가 지도 요청에 사용하는 키이므로 바이너리/네트워크에서 추출 불가능한 서버 비밀값으로 취급할 수 없다. 발급 포털의 사용 도메인/앱·쿼터 제한은 이번에 확인하지 못했다.
- 기존 Vercel 인증 보호와 main 자동 병합 금지를 유지한다. 수정된 CI의 default main 적용은 검토/병합 전까지 미완료다. GitHub 연결 도구의 PR 생성은 직전 작업에서 403이었으며 원격 CI 성공을 주장하지 않는다.

## 의존성 검사

- `flutter pub get --enforce-lockfile` 성공, lockfile 변경 없음. Pub 보안 권고의 무시 설정을 추가하지 않았다.
- 설치된 정확한 버전의 **Pub 108개**를 OSV 공식 querybatch로 조회: 보고된 항목 0건.
- 설치된 플러그인에 고정 선언된 **Maven 좌표 15개**도 조회: 보고된 항목 0건. 분기별 선언을 포함한 정적 목록이며 전체 Android resolved graph/SBOM은 아니다.
- iOS Pods·전체 전이 Maven·Flutter 엔진/OS·Vercel CLI 전체 공급망은 완전 검사 범위 밖이다. 최신 버전이 아니라는 사실만으로 취약하다고 판단하거나 강제 업그레이드하지 않았다.

## 데이터·입력·권한

- 백업 크기 32MB, 사진 15MB·최대 해상도 4096 제한, 사진 실제 디코딩 검증, 참조된 미디어 목록 일치 및 안전한 파일명 검사가 있다. 새 파일명으로 복원하며 실패 시 저장 데이터 일관성을 유지한다. 백업/사진/잘못된 경로·지도 설정 관련 회귀 **25개 통과**.
- 공유 브리지는 앱의 내보내기 디렉터리로 범위를 제한한다. Android는 canonical 경로, iOS는 표준화·symlink 해석 후 경계 접두어를 검사한다. 실제 iOS 네이티브 실행·손상 기기/root 공격은 이번에 검증하지 않았다.
- 외부 링크는 HTTPS·호스트·userinfo/fragment를 검사한다. 웹은 `noopener,noreferrer`로 연다. 설정형 지도 서버는 사용자가 선택한 외부 서비스이므로 위치·검색어 전달 범위를 개인정보 문서에 명시한다. 앱 서버가 임의 URL을 fetch하는 SSRF 구조는 현재 없다.
- Android는 cleartext 통신과 자동 백업을 끄고, 연락처/광고 추적/전체 저장소 접근을 요청하지 않는다. GPS는 산책/주변 조회에 사용하고 종료 시 구독을 해제하는 구조다. 실제 OS 권한·백그라운드 검증은 실기기 미완료다.
- 사진·GPS·프로필은 기기/브라우저에 저장한다. JSON 백업과 브라우저 저장은 암호화 저장소가 아니다. 백업에는 민감한 위치·사진이 포함될 수 있다는 기존 안내를 유지한다. 사진 EXIF 자동 제거를 검증한 것은 아니다.
- 앱 회원·인증 서버는 없다. Vercel 인증은 Preview 접근 보호이며 앱 사용자별 인증/인가가 아니다. 로컬 포인트/백업은 사용자가 변경할 수 있으므로 온라인 보상·현금 가치의 신뢰 경계로 사용하면 안 된다. 현재 현금 교환은 구현하지 않는다.

## 실제 실행한 검사

- 보안 설정 계약 **5개**, 기존 Vercel 설정 **8개**, 빌드 비밀값 분리 **5개** 통과.
- 4개 YAML 파싱·iOS Bash 구문 검사 성공. macOS/Xcode 실행 성공과 다름.
- 전체 Dart 포맷 **143개 변경0**, `flutter analyze` 오류 없음. 이번 변경은 워크플로·스크립트·헤더·문서이며 앱 Dart 소스는 변경하지 않았다. 직전 전체 269개 결과와 이번 관련 회귀 25개를 구분한다.
- 강화 CSP에서 기존 release를 실제 Chrome으로 실행해 **18개 화면/상태·JS 예외0** 확인. 등록·저장·지도·주변 리스트·가구/기록 포함. 삽입된 인라인/외부 스크립트는 실행되지 않고 `securitypolicyviolation` 이벤트가 발생했다. 스타일 인라인과 HTTPS 지도 연결은 Flutter/지도 호환성을 위해 제한적으로 유지한다.
- 로컬 상세 근거: `artifacts/security-{git-history,osv,maven-osv,yaml,csp-negative}.json`, `security-ui/after/verification.json`, `security-{config-verified,vercel-tests,build-tests,flutter-tests,analyze,pub-get}.log`.

## 게시 확인

보안 소스 커밋 `e6f3287dff27f770d035d96879466b6a934fc5b0`을 기존 `codex/mvp-review-20261201` 브랜치에 정상 push했다. [보안 정책이 반영된 Preview](https://mungcation-test-oytfjshco-kangtaehans-projects.vercel.app)는 Ready 확인을 마쳤다. 기존 Vercel 인증 보호·Git 자동 게시 제한은 유지했다.

인증된 CLI로 메인·`/shop`의 200 응답과 없는 JS 자산의 404 응답을 확인했다. 세 응답 모두 저장소의 강화 CSP/Permissions-Policy와 일치하고, X-Frame-Options DENY·nosniff·HSTS가 적용돼 있다. 응답 Cookie/인증 헤더는 기록하지 않았다. `artifacts/security-remote-headers.json`에 비밀값 없는 결과만 보관한다. **CI 수정은 검토 브랜치에 있으며 main에는 아직 병합하지 않았다.** 실제 원격 CI/macOS 실행 성공과 구별한다.

## 남은 검증

실제 Android/iPhone의 잠금·권한·사진·데이터 추출 방어, iOS/Android 전체 네이티브 의존성, Safari의 CSP 호환성, 공급자 키 제한, GitHub 브랜치/Environment 보호, 운영자 연락처와 서버 인증/인가·보상 검증은 추가 확인이 필요하다. 임의의 계정 생성·키 교체·보호 설정 변경·main 병합은 하지 않는다.

공식 기준: [Pub 보안 권고](https://dart.dev/tools/pub/security-advisories), [OSV API](https://google.github.io/osv.dev/api/), [MDN script-src](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Content-Security-Policy/script-src), [Gradle Java 호환성](https://docs.gradle.org/current/userguide/compatibility.html).

# Vercel 테스트용 Flutter Web

2026-11-30. 기존 모바일 앱과 아이보리·베이지·딥그린/픽셀 강아지 방을 유지한다. **실제 배포·계정/프로젝트 연결·공개 URL 생성·외부 설정 변경은 수행하지 않았으며, 아래 외부 작업은 사용자 승인 후에만 진행한다.**

## 현재 기능과 제한

| 기능 | Web 지원 | 제한/검사 |
| --- | --- | --- |
| 메인 홈·픽셀 방 | 기존 공통 위젯/디자인 | 작은 화면 및 브라우저 렌더링 검사 |
| 반려견 등록 | 이름·견종·선택 생일·기본 캐릭터, 브라우저 저장 | 새 사용자에게 예시 반려견을 자동 등록하지 않음. 기존 저장값 유지 |
| 꾸미기·상점·포인트 | 구매/차감·장착·잔액·재실행 보존 | 앱 내부 테스트 포인트. 서버 인증 잔액/현금 교환 아님 |
| 산책 기록·성장 | 기존 기록/거리/시간/XP·조회·중복 보상 방지 | 로직은 테스트용 좌표로 검사, 실제 센서 검증과 구분 |
| GPS | HTTPS·허용된 위치 권한·보이는 탭에서 사용 | 숨김 탭 일시정지. Safari 실기기·백그라운드 기록은 검증 완료 아님 |
| 지도·장소 | 기존 OpenStreetMap 평면 지도와 공원/동반 장소 자료 | 외부 API의 CORS·가용성 영향. 안전/동반 정보 미확인 상태를 보존 |
| 입체 지도·MapKit | 모바일 구현 유지 | Web의 새 입체 지도는 제공하지 않음 |
| 사진·픽셀 사진·촬영 복구 | 모바일 안내 | 네이티브 사진 저장/복구/파일 I/O를 호출하지 않음 |
| 잠금 화면·백업·GPX·네이티브 공유 | 모바일 안내 | 네이티브 MethodChannel을 Web에서 호출하지 않음 |
| 로그인·기기 간 동기화 | 공용 서버 없음 | 데이터는 브라우저/origin에만 저장. 다른 Preview URL은 별도 저장 공간일 수 있음 |

`shared_preferences`, `geolocator`, `flutter_map`의 Web 구현을 사용한다. `maplibre_gl`의 입체 위젯은 모바일 분기다. `path_provider`/`dart:io` 파일 저장소는 Web 기본 저장소로 선택하지 않으며 사진/파일 UI도 플랫폼별로 차단한다. `PetPhoto`는 기존 조건부 export를 유지했다. 새 앱 프레임워크나 라이브러리는 추가하지 않았다.

## 수정 요점

- 기본 `lib/main.dart`도 Web에서 `WebRepository`를 선택한다. 기존 `main_web.dart`는 유지한다.
- 신규 Web 저장 상태만 비어 있는 등록 상태로 시작한다. `mungcation.web.app.v1`의 기존 반려견·포인트·구매 내역은 초기화하지 않는다.
- 산책 결과의 네이티브 사진 복구 호출을 Web에서 분리했다. 날짜·추억 문구는 표시한다.
- 산책 ID의 `1 << 32`는 Web 비트 연산 차이로 시작을 막아 동일 범위의 `0x100000000`으로 변경했다. 숨김 탭에서 Web 산책을 일시정지하며 모바일 백그라운드 처리는 유지한다.
- 로더는 다른 앱의 service worker·캐시와 사용자 localStorage를 지우지 않는다. 이 프로젝트의 이전 Flutter 정적 항목만 정리한다. 내부 오류 값도 사용자 화면에 그대로 출력하지 않는다.

## 실행·검증

Flutter **3.41.9 / Dart 3.11.5** 고정. 기존 의존성·CI와 맞췄다.

```sh
flutter pub get
dart format .
flutter analyze
flutter test
flutter test --platform chrome test/web_readiness_test.dart test/platform_support_test.dart
flutter build web --release --base-href=/ --no-web-resources-cdn
python tool/audit_web_bundle.py build/web
python tool/test_vercel.py
node --test tool/test_web_loader.cjs
```

한글 Windows 경로의 VM 검사는 기존 `tool/test_windows.ps1`을 사용한다. 브라우저 검사는 같은 스크립트의 `-Browser` 옵션을 사용하며, `$Browser` 옵션과 경로 변수의 이름 충돌을 수정했다.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tool/test_windows.ps1
powershell -NoProfile -ExecutionPolicy Bypass -Command "& ./tool/test_windows.ps1 -Browser -TestFiles @('test/web_readiness_test.dart','test/platform_support_test.dart')"
python tool/build_vercel.py
```

최종 실행 결과·수정 파일과 증거는 [PROGRESS.md](PROGRESS.md)를 따른다. 실제 GPS·Safari 센서·Vercel 환경 검증은 실행한 로컬 검사와 구분한다.

2026-11-30 로컬 최종 결과: 포맷 135개 변경 없음, analyze 오류 없음, Flutter 전체 242개·Chrome 9개·Python 7개·Node 2개 통과. 기본 진입점 release 웹 빌드 성공(163.8초), 출력 39개에서 알려진 비밀값/비공개 파일 0건. Chrome release 실행·두 화면 크기·중첩 경로 새로고침·브라우저 저장 유지 확인. 실제 Vercel 배포와 Safari 실기기 검증은 미실행이다.

### 이번 작업에서 수정·추가한 파일

기존에 변경 중이던 다른 파일은 이번 작업의 결과로 분류하지 않는다.

| 파일 | 변경 |
| --- | --- |
| `lib/main.dart` | Web/모바일 기본 저장소 선택 |
| `lib/services/web_repository.dart` | 새 브라우저의 실제 반려견 등록, 기존 저장값 유지 |
| `lib/services/walk_session.dart` | Web 산책 ID 생성 오류 수정, 숨김 탭 일시정지 |
| `lib/widgets/walk_memory_panel.dart` | Web에서 네이티브 촬영·복구 차단 |
| `test/web_readiness_test.dart` | 등록·저장·장착·보상·산책 수명주기 검사 |
| `test/platform_support_test.dart` | Web 네이티브 사진 복구 회귀 검사 |
| `web/index.html`, `web/mungcation_loader.js` | 부트스트랩 분리, 확대 허용, 캐시·오류 처리 |
| `vercel.json`, `.vercelignore`, `.gitignore` | 정적 빌드/라우팅/헤더·자동 배포 차단·업로드 범위 |
| `tool/build_vercel.py`, `tool/audit_web_bundle.py` | 고정 SDK 빌드와 비밀값/개인 파일 출력 검사 |
| `tool/test_vercel.py`, `tool/test_web_loader.cjs` | 빌드·보안·설정·로더 검사 |
| `tool/test_windows.ps1` | 브라우저 경로 변수 충돌 수정과 기존 Windows 테스트 실행 보완 |
| `AGENTS.md`, `README.md`, `docs/DEVELOPMENT_PLAN.md`, `docs/PROGRESS.md`, 이 문서 | 현재 요청 범위·배포 절차·검증 기록 |

`artifacts/verify_vercel_release.py`와 `artifacts/verification/vercel-*`는 로컬 QA 도구·증거다. Vercel 업로드 대상에 포함하지 않는다.

## Vercel 빌드와 라우팅

- `vercel.json`: Framework Other(`null`), Build Command `python3 tool/build_vercel.py`, Output Directory `build/web`.
- 빌드 도구는 정확한 SDK를 확인하거나 Linux x64에서 공식 SDK를 다운로드하고 고정 SHA-256을 검증한다. `pub get → analyze → release 웹 빌드 → 비밀값/개인 파일 검사` 순서다. API 키와 `dart-define`을 전달하지 않는다.
- Linux SDK 설치에는 안전한 tar 추출 필터가 있는 Python(권장 3.12 이상), git과 표준 Flutter Linux 빌드 도구가 필요하다. 이번 Windows에서는 설치된 SDK를 쓰는 동일 스크립트 경로를 검사하며 실제 Vercel Linux 설치는 미실행이다.
- `git.deploymentEnabled: false`로 커밋/푸시만으로 자동 배포하지 않도록 준비했다. 외부 프로젝트 설정을 변경한 것은 아니다.
- `.vercelignore`는 공통 소스·공개 asset/Web 파일·필요한 빌드 스크립트만 허용한다. 키·서명·사용자 사진·GPX·스프레드시트·테스트 산출물은 제외한다.
- 정적 파일을 SPA fallback보다 먼저 처리한다. 없는 JS/Wasm/asset은 HTML 대신 404이고, 다른 앱 경로는 `/index.html`로 보낸다. `<base href="/">`로 중첩 경로 새로고침의 자산 경로를 유지한다.
- 기존 Navigator와 기본 hash 전략을 유지한다. 임의 경로 새로고침은 앱 시작 화면에 진입하며 개별 내부 화면의 공유 딥링크는 새로 추가하지 않았다. 같은 origin의 등록·기록·구매 데이터는 복원한다.
- 캐시는 `no-cache`로 재검증한다. MIME 스니핑·프레임 삽입 방지와 위치 허용 범위 헤더를 설정했다. Web 카메라·마이크는 사용하지 않는다.

## 키와 개인정보

Vercel 환경 변수라도 `--dart-define`으로 넘기면 공개 JS에 들어갈 수 있다. 이 버전은 인증키 없는 기본 지도 설정을 사용한다. 서버용 API 키는 별도 서버가 준비되기 전 Web에 연결하지 않는다.

`tool/audit_web_bundle.py`는 알려진 로컬/환경 비밀값의 원문·URL 인코딩·Base64 변형과 개인 키 패턴, 비공개 설정/사용자 파일 경로를 검사한다. 값을 로그에 출력하지 않으며 실패하면 빌드를 중단한다. 임의의 모든 개인정보를 자동 식별한다고 보장하는 검사는 아니다.

배포물의 장소 자료는 기존 공개 asset이다. 사용자 반려견·사진·산책 기록과 로컬 키 파일은 빌드 입력으로 복사하지 않는다. 브라우저 데이터는 계정 동기화되지 않는다. 지도·검색 제공자에 전달되는 정보는 기존 [개인정보 안내](../PRIVACY.md)를 따른다.

## 승인 후 배포 절차 — 현재 미실행

2026-11-30 사용자의 첫 수동 배포는 업로드 제외 규칙 때문에 빌드 스크립트가 누락되어 실패했다. 디렉터리 예외의 마지막 `/`를 수정했으며 실제 CLI dry-run의 필수 소스 84개 포함과 비공개 경로 제외를 확인했다. 원격 빌드 재실행은 아직 하지 않았다. 수정된 로컬 소스를 올리려면 PC에서 CLI를 다시 실행해야 한다.

업로드 전 점검(배포 생성 없음):

```powershell
npx vercel deploy --dry --format=json > artifacts/vercel-upload.json
python tool/audit_vercel_upload.py artifacts/vercel-upload.json
```

두 번째 명령은 누락·예상 밖 파일이 있으면 실패한다. `artifacts/` 디렉터리가 없는 새 작업 사본에서는 먼저 생성한다. 이 검사 도구·manifest는 원격 업로드 대상이 아니다.

1. Preview 배포 계정·프로젝트·변경 범위를 사용자에게 승인받는다. 기존 Git 변경이 많으므로 포함할 변경부터 검토한다.
2. 승인 후 Vercel CLI 로그인/프로젝트 연결을 진행한다. 프로젝트 루트와 위 Build/Output 설정을 사용한다. 이 Web 버전에는 API 키 환경 변수를 등록하지 않는다.
3. `npx vercel`로 수동 배포한다. 공식 문서상 새 프로젝트의 첫 배포는 Production으로 분류되므로 테스트 전용 프로젝트를 사용하고 환경을 확인한다. 이후 Preview 배포와 구분하며 Git 자동 배포 활성화와 main 병합은 별도 승인 전 하지 않는다.
4. HTTPS Preview URL에서 PC와 iPhone Safari로 등록 → 꾸미기 → 재시작 → 기록/포인트 보존, 위치 거부와 화면 이동·새로고침을 확인한다. 접근 제한된 Preview는 승인된 계정으로 접속한다.
5. 실제 Vercel 빌드·라우팅·헤더와 Safari 센서 검증 결과를 진행 문서에 추가한 후 공개 범위를 결정한다.

## 공식 참고

- [Flutter release Web](https://docs.flutter.dev/deployment/web)
- [Flutter URL 전략](https://docs.flutter.dev/ui/navigation/url-strategies)
- [Flutter 공식 SDK 체크섬](https://storage.googleapis.com/flutter_infra_release/releases/releases_linux.json)
- [Dart Web 숫자/비트 연산 차이](https://dart.dev/resources/language/number-representation)
- [Vercel 구성](https://vercel.com/docs/project-configuration)
- [Vercel 자동 배포 비활성화](https://vercel.com/docs/project-configuration/git-configuration)

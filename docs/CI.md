# 모바일 CI

`.github/workflows/ci.yml`은 `main` 대상 Pull Request, `main` push, 수동 실행에 반응한다. Flutter **3.41.9**, Java **21**을 사용한다. 고정 MapLibre 플러그인의 Java 21 컴파일 설정과 일치시킨다. 의존성 복원 → 포맷 검사 → 정적 분석 → 단위·위젯 테스트와 커버리지 → 빌드/보안 설정 검사 → Android debug APK 순서다. 앞 단계가 실패하면 APK를 만들지 않는다.

2026-12-01 보안 보완: 모든 외부 Actions를 공식 태그에서 확인한 커밋 SHA에 고정하고 checkout 자격증명 보관을 껐다. iOS도 PR에는 키를 주지 않으며 분석·테스트와 키를 쓰는 빌드 단계를 분리한다. iOS/수동 Android는 키가 없으면 명시적인 keyless 검증 빌드를 사용한다. 기존 Pages 게시·자료 갱신 키는 main에서 필요한 단계에만 제공한다. 실제 macOS/원격 CI 성공과 로컬 설정 검증은 구별한다.

각 명령은 `pipefail`과 `tee`로 종료 코드를 보존하면서 로그를 저장한다. GitHub Actions 실행의 실패한 단계에서 원인을 확인하고, 실행 화면 하단 Artifacts에서 `mungcation-ci-diagnostics-실행번호`를 받으면 단계별 로그와 생성된 커버리지·Android 보고서를 볼 수 있다. 검사 초기 실패 시 이후 단계의 로그는 없을 수 있다. 성공한 APK는 `mungcation-debug-apk-실행번호`에 저장하며 보관 기간은 14일이다.

실행 Summary에도 성공·실패 상태, 고정 SDK 버전, 진단 로그·APK artifact 이름을 표시한다. 테스트가 실패해도 진단 업로드와 요약 단계를 실행한다. 테스트의 상세 오류·스택 추적은 실패한 테스트 단계 또는 `flutter-test.log`에서 확인한다.

## 인증키

GitHub 저장소의 Settings → Secrets and variables → Actions에 `VWORLD_API_KEY`를 설정한다. 키는 워크플로 소스에 넣지 않는다. `main`의 신뢰된 빌드 단계에서만 환경 변수로 전달하고, 임시 define 파일에는 지도 키 하나만 기록한 후 삭제한다. 관광공사 자료 수집용 `TOUR_API_KEY`는 모바일 빌드에 전달하지 않는다. 지도 키는 앱에서 지도 요청에 사용하므로 바이너리에서 추출 불가능한 서버 비밀값으로 취급하면 안 된다.

모든 PR은 같은 저장소의 PR도 포함해 키를 받지 않는다. 키가 없는 CI debug APK는 기존 공개 개발 지도 대체 설정으로 빌드하며, 브이월드 적용 확인용 APK로 간주하지 않는다. `main`에 키가 설정되면 브이월드 기본 지도를 포함한다. 실제 배포 전에는 별도로 지도 설정과 사용 조건을 검증한다.

GitHub의 [Secrets 안내](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets)와 [Artifact 안내](https://docs.github.com/en/actions/tutorials/store-and-share-data)를 기준으로 구성했다.

## 배포와 검증 경계

CI는 스토어 업로드·자동 병합을 수행하지 않는다. 기존 Android 워크플로는 중복 실행을 피하도록 수동 실행으로 남겼다. 기존 웹 미리보기 워크플로도 수동 실행만 가능하도록 바꿔 `main` 변경이나 일정에 따른 웹 배포를 중지했다. 웹 소스는 보존했다.

이번 작업에서는 원격 저장소에 반영하거나 Actions를 실제 실행하지 않았다. YAML 구조와 로컬 명령을 검증한 상태이며, 원격 실행 성공은 별도 확인 대상이다. 저장소의 필수 상태 검사 설정 변경도 수행하지 않았다. 실제 기기를 요구하는 `integration_test/`는 이 Ubuntu 작업에서 실행하지 않으며, 아래 모바일 검증 문서에 따라 별도로 수행한다.

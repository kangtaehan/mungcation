# 휴대폰 화면 대응과 Android 에뮬레이터 검증

갱신: 2026-11-21. 아이보리·베이지·딥그린과 기존 픽셀 강아지 방을 유지한다. 실제 지원 여부는 검증한 범위로 설명하며 모든 기기의 완전한 동작을 보장했다고 표시하지 않는다.

## 화면 배치 기준

- 기종명·물리 픽셀 대신 실제 부모 제약과 논리 픽셀 폭을 사용한다.
- `AdaptiveTiles`: 사용 가능한 폭과 사용자가 선택한 글자 크기로 카드 열 수를 계산한다. 고정 높이·전역 글자 축소를 적용하지 않는다. 기본 홈의 3개 카드와 상점의 열 수는 공간이 줄거나 글자가 커지면 줄바꿈한다.
- `PhoneContent`: 상점·마이·장소 검색·반려견 등록 본문은 최대 720dp로 제한해 펼친 폴더블에서 사진과 입력란이 과도하게 늘어나지 않게 한다. 지도 자체는 화면 공간을 활용한다.
- 홈 산책 통계는 글자를 강제 축소하지 않고 공간에 따라 세로로 재배치한다. 픽셀 방·아이템은 기존 869:515 좌표 비율을 유지한다.
- 지도에 남은 높이가 360dp보다 작으면 드래그 시트 대신 검색·필터·지도·산책 정보를 스크롤 목록으로 제공한다. 키보드가 열리면 하단 내비게이션을 숨겨 편집 공간을 확보하며 키보드가 닫히면 복원한다. 정보 시트를 펼친 뒤 화면이 바뀌어도 펼침 비율과 접기/펼치기 버튼 상태를 유지한다.
- 기존 `SafeArea`와 Android `adjustResize`를 유지한다. 세로 고정·전역 글자 배율 제한·사진의 가로세로 강제 변형은 추가하지 않는다.

## 자동 검사 범위

`test/responsive_phone_test.dart`: 280×653, 320×568, 360×800, 412×915, 568×320, 915×412, 600×960, 840×920 논리 픽셀. 글자 배율 1.3~2.0, 상·하단 안전 여백, 키보드 260/300dp 상황을 포함한다. 홈/상점/마이/지도 이동·상점 캐릭터 스크롤 도달·본문 폭·큰 글자 카드 재배치·짧은 지도 정보 도달을 검사한다.

초기 실패: 폴더블 본문 폭, 키보드 시 고정 하단 메뉴, 짧은 지도 시트. 추가 전환 검사에서 펼친 시트가 복귀 시 0.38로 초기화되는 문제를 재현해 마지막 비율을 초기값으로 복구하도록 수정했다. 새 검사 12개와 기존 화면·지도 검사 포함 23개 통과. 최종 전체 회귀와 실제 에뮬레이터 결과는 `PROGRESS.md` 최신 기록을 따른다.

## 데이터 보존과 확인용 앱

설치된 Pixel_4a AVD, WHPX 가속, Android 부팅을 확인했다. 기존 `com.mungcation.mungcation` 앱과 현재 debug APK의 서명이 달라 덮어쓰기 설치가 거절됐다. 기존 앱을 삭제하거나 데이터를 초기화하지 않는다.

`tool/build_android.ps1 -Emulator`를 지정한 **debug 빌드에만** `.emulator` 식별자 접미사를 적용한다. 격리 빌드 사본의 `gradle.properties`에 선택 값을 명시해 Windows 환경 변수 전달에 의존하지 않는다. 확인용 패키지는 `com.mungcation.mungcation.emulator`이며 일반 debug/release는 원래 식별자를 유지한다. 확인용 APK는 `artifacts/android/app-emulator-debug.apk`에 별도로 둔다. 실제 사용자 데이터와 테스트 프로필을 섞지 않는다.

에뮬레이터 화면 크기·밀도·글자 배율을 바꾸면 원래 설정을 기록하고 검사 후 복원한다. 가상 위치와 에뮬레이터 검사를 야외 GPS·배터리·실제 카메라·iOS 검증으로 간주하지 않는다.

## Android 실행 결과와 한계

- Pixel_4a, Android 15/API 35, emulator-5554에서 실제 APK 설치·등록 화면 실행을 확인했다. 기존 원본 앱은 별도 패키지로 남아 있다.
- `integration_test/mobile_flow_test.dart`의 실제 Android 저장소 재실행·장착 레이어·중복 정산·홈/상점/마이 이동 통합 검사 **1건 통과**. 임시 저장소와 명시적인 FakeLocation을 사용하는 테스트이며 실제 GPS 인증은 아니다. 로그의 teardown까지 포함한 표기 `+2`를 기능 2건으로 세지 않는다.
- 초기 설치 중 가상 기기 응답 지연이 발생해 데이터 초기화 없이 콜드 부팅·소프트웨어 그래픽으로 복구했다. `-no-snapshot -gpu software -cores 2 -memory 2048`으로 실행했다. 기존 AVD 설정 파일과 사용자 앱 데이터를 지우지 않았다.
- 네이티브 테스트 리스너로 만든 APK를 드라이버에서 재사용하면 테스트 진입점이 달라 드라이버 확장이 등록되지 않는다. SDK 진입점 확인 후 정식 `flutter drive` 타깃 빌드로 통과했다. 한글 경로의 오래된 aapt 오류는 ASCII 격리 사본에서 실행해 피했다.
- 실제 Android 글자 배율 2.0의 등록 화면을 확인했고 시스템 대화상자가 없음을 확인했다 (`artifacts/emulator/native-large-text-verified.png`). 글자 배율은 원래 1.0으로 복원했다.
- 연속적인 가상 해상도 변경 시 Android **System UI ANR**가 발생한 캡처는 정상 레이아웃 검증으로 계산하지 않는다. 원래 크기·밀도를 복원하고 대기 후 정상 앱 화면 복귀를 확인했다. 화면비 범위는 12개 위젯 검사로 검증했으며 모든 실제 기종의 검증을 대신하지 않는다.

재현할 때는 `tool/build_android.ps1 -Emulator` 출력의 ASCII 빌드 사본으로 이동한다. 이 사본에는 테스트와 드라이버도 복사된다.

```powershell
flutter drive --driver=test_driver/integration_test.dart --target=integration_test/mobile_flow_test.dart -d emulator-5554 --no-pub
```

기본/2배 글자 캡처, 실패한 System UI 캡처, 원래 화면 설정과 네이티브 로그는 `artifacts/emulator/`에 분리 보관한다. 실패 캡처를 성공으로 표시하지 않는다.

## 근거

- [Flutter 적응형 UI: MediaQuery·LayoutBuilder와 실제 창 크기](https://docs.flutter.dev/ui/adaptive-responsive/general)
- [Android 빌드 종류와 applicationIdSuffix](https://developer.android.com/build/build-variants)

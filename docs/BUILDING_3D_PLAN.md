# 브이월드 건물 3D·안내 전환

요구: 브이월드 배경을 유지하면서 실제 건물 레이어를 표시하고, 안내 시작 시 내 핀으로 이동한 뒤 강아지 뒤를 따라가는 시점으로 연결한다. 안내 중에도 건물 레이어를 유지한다. 임의의 건물·높이를 생성하지 않는다.

현재 MapLibre의 브이월드 래스터 기울임은 실제 건물 geometry가 없다. 공식 WebGL 3D API 3.0과 `facility_build` 레이어를 모바일 내장 WebView로 연결한다. 기존 키의 3D SDK 응답은 HTTP 200, 인증 상태 true로 확인했다. 이는 실제 기기의 건물 타일 렌더링 완료를 뜻하지는 않는다.

구현 순서:

1. 건물 유지·카메라 2단계 전환·동일 위치 중복 호출 방지의 JS 계약 테스트.
2. 모바일 WebView 엔진, 제한된 메시지 브리지, 출처·오류·재시도 처리.
3. 장소·사진 마커, 내 위치, 검색 중심·경로·GPS 추적 연결.
4. Flutter 회귀 검사, Android APK와 에뮬레이터 실제 건물·카메라 전환 확인.

외부 SDK 실행은 지도 전용 WebView에 한정한다. 앱 파일·프로필·지갑 접근 API는 노출하지 않는다. 메시지는 좌표·상태만 검증해 수용하고 키·URL·외부 오류 본문을 로그에 출력하지 않는다. SDK 실패 시 타 제공자로 바꾸지 않는다. 실제 기기의 GPU·GPS·iOS 검증은 별도로 남긴다.

공식 근거:

- https://github.com/V-world/V-world_API_sample/tree/master/브이월드_교육/2026년_브이월드_교육
- https://cesium.com/learn/cesiumjs/ref-doc/Camera.html
- https://cesium.com/learn/cesiumjs/ref-doc/SceneTransforms.html
- https://pub.dev/packages/webview_flutter

진행 상태는 PROGRESS.md에 기록한다. 외부 배포·서비스 설정 변경은 수행하지 않는다.

## 확인한 SDK 제약

실제 API 3.0에는 Cesium 1.99가 포함돼 있었다. 신규 Cesium의 worldToWindowCoordinates뿐 아니라 해당 버전의 wgs84ToWindowCoordinates도 지원한다. 브이월드 전용 모델의 비동기 로딩은 Cesium 명시적 렌더 모드에서 최종 프레임을 갱신하지 않아 연속 렌더를 유지한다(30fps 상한은 설정값이며 실제 측정 FPS가 아니다). Android Texture 합성은 내부 카메라가 이동해도 이전 프레임을 남기는 현상을 관찰해 공식 Hybrid Composition을 사용한다.

https://cesium.com/downloads/cesiumjs/releases/1.99/Build/Documentation/SceneTransforms.html
https://pub.dev/packages/webview_flutter_android

자동 검사는 Flutter 342개·JS 7개 통과, 실제 SDK 통합 검사 파일은 별도로 작성했다. 실제 건물은 Android 에뮬레이터에서 시각 확인했다. iOS·실제 휴대폰·GPU/FPS 및 새 통합 검사 실행은 완료로 간주하지 않는다.

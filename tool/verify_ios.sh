#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ "$(uname -s)" != "Darwin" ]]; then
  echo "iOS verification requires macOS and Xcode." >&2
  exit 1
fi
xcodebuild -version
mode="${1:-all}"
case "$mode" in
  all|--checks-only|--build-only) ;;
  *) echo 'Use --checks-only or --build-only.' >&2; exit 2 ;;
esac
if [[ "$mode" != "--build-only" ]]; then
flutter pub get
flutter analyze
flutter test --concurrency=1
plutil -lint ios/Runner/Info.plist
pod install --project-directory=ios
fi
if [[ "$mode" != "--checks-only" ]]; then
if [[ -n "${VWORLD_API_KEY:-}" ]]; then
python3 tool/build_release.py ios-simulator
else
  echo 'Keyless simulator validation; no repository credentials are used.'
  flutter build ios --simulator --debug --no-codesign
fi
xcodebuild build-for-testing \
  -workspace ios/Runner.xcworkspace \
  -scheme Runner \
  -configuration Debug \
  -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' \
  CODE_SIGNING_ALLOWED=NO
fi

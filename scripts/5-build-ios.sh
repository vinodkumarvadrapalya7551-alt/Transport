#!/usr/bin/env bash
set -euo pipefail

# Run this script on a Mac with Flutter, Xcode, and CocoaPods installed.
if [[ "$(uname)" != "Darwin" ]]; then
  echo "ERROR: Building for iOS requires macOS and Xcode."
  echo "Copy this project folder to a Mac and run: bash scripts/5-build-ios.sh https://your-api-domain.com/api"
  exit 1
fi

API_URL="${1:-http://localhost:5000/api}"
MODE="${2:-ipa}" # pass "run" to launch on connected iPhone/Simulator

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_DIR="$SCRIPT_DIR/../app"
cd "$APP_DIR"

if ! command -v flutter >/dev/null 2>&1; then
  echo "ERROR: Flutter SDK not found on PATH."
  exit 1
fi

if [[ ! -d "ios/Runner.xcodeproj" ]]; then
  echo "Generating missing Xcode project boilerplate (preserving Info.plist, AppDelegate.swift, Podfile)..."
  flutter create . --org com.localtransit --platforms=ios
fi

echo "Fetching Flutter packages..."
flutter pub get

echo "Installing CocoaPods dependencies..."
cd ios
pod install
cd ..

if [[ "$MODE" == "run" ]]; then
  echo "Running NammaTransit on iOS Simulator / connected iPhone with API_BASE_URL=$API_URL ..."
  flutter run --dart-define=API_BASE_URL="$API_URL"
else
  echo "Building iOS release archive/IPA with API_BASE_URL=$API_URL ..."
  echo "Note: Make sure your Apple Signing Team is selected in ios/Runner.xcworkspace."
  flutter build ipa --release --dart-define=API_BASE_URL="$API_URL"
  echo "iOS build complete! Check build/ios/ipa/"
fi

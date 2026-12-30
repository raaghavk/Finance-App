#!/usr/bin/env bash
# Build Zenith for the iOS Simulator (unsigned) and launch it.
# No Apple Developer team is required. See docs/native-builds.md.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

export LANG="${LANG:-en_US.UTF-8}"
export LC_ALL="${LC_ALL:-en_US.UTF-8}"

npm run cap:ios

(cd ios/App && pod install)

UDID="${IOS_SIM_UDID:-}"
if [[ -z "$UDID" ]]; then
  UDID="$(xcrun simctl list devices booted | sed -n 's/.*(\([A-F0-9-]\{36\}\)).*/\1/p' | head -1 || true)"
fi
if [[ -z "$UDID" ]]; then
  UDID="$(xcrun simctl list devices available | sed -n 's/.*iPhone.*(\([A-F0-9-]\{36\}\)).*/\1/p' | head -1 || true)"
  if [[ -n "$UDID" ]]; then
    xcrun simctl boot "$UDID" || true
  fi
fi
if [[ -z "$UDID" ]]; then
  echo "No iPhone Simulator found. Boot one in Xcode or set IOS_SIM_UDID." >&2
  exit 1
fi

DEST="platform=iOS Simulator,id=${UDID}"
echo "Building for $DEST"

xcodebuild \
  -workspace ios/App/App.xcworkspace \
  -scheme App \
  -configuration Debug \
  -destination "$DEST" \
  -derivedDataPath ios/DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  build

APP="$(find ios/DerivedData/Build/Products -name 'App.app' -path '*iphonesimulator*' | head -1)"
if [[ -z "$APP" ]]; then
  echo "Built .app not found under ios/DerivedData" >&2
  exit 1
fi

xcrun simctl install "$UDID" "$APP"
xcrun simctl terminate "$UDID" app.zenith.finance 2>/dev/null || true
xcrun simctl launch "$UDID" app.zenith.finance
echo "Launched Zenith (app.zenith.finance) on simulator $UDID"
